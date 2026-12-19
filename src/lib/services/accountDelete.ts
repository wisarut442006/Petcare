import "server-only";
import { withTransaction } from "@/lib/db";

/**
 * Deletes a pet-owner app account for good (PDPA right to erasure, privacy notice: within 30 days —
 * done at once here). Runs outside any clinic context (RLS bypassed): every statement names the user.
 *
 * Gone with the account (ON DELETE CASCADE): sessions, roles, home pets + weights, outside-clinic
 * appointments / vaccines / slip photos, owner pet photos, pet links, notifications, push devices,
 * consent log. Referrals the owner issued that no clinic has used yet are expired first.
 * Kept: everything a clinic recorded (its owners row, pets, visits, vaccines, invoices). The clinic's
 * owners.user_id becomes NULL (ON DELETE SET NULL), so the clinic simply loses the app link.
 * Columns that only note "done by this account" in clinic records (appointments.created_by when the
 * owner booked, pet_weights.recorded_by …) are set to NULL so the delete is not blocked.
 */
export async function deleteOwnerAccount(userId: number): Promise<void> {
  await withTransaction(async (c) => {
    const u = await c.query<{ email: string }>(`SELECT email FROM users WHERE user_id = $1 FOR UPDATE`, [userId]);
    if (!u.rows[0]) return;
    const email = u.rows[0].email;

    await c.query(
      `UPDATE referrals SET status = 'expired' WHERE status = 'pending' AND owner_user_id = $1 AND issued_by = $1`,
      [userId],
    );

    // every nullable foreign key to users without its own ON DELETE action (confdeltype 'a' = NO ACTION, 'r' = RESTRICT)
    const refs = await c.query<{ tbl: string; col: string }>(
      `SELECT cl.relname AS tbl, a.attname AS col
         FROM pg_constraint con
         JOIN pg_class cl ON cl.oid = con.conrelid
         JOIN pg_namespace ns ON ns.oid = cl.relnamespace AND ns.nspname = 'public'
         JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = con.conkey[1]
        WHERE con.contype = 'f' AND con.confrelid = 'public.users'::regclass
          AND con.confdeltype IN ('a', 'r') AND NOT a.attnotnull`,
    );
    for (const { tbl, col } of refs.rows) {
      const t = `"${tbl.replace(/"/g, '""')}"`;
      const k = `"${col.replace(/"/g, '""')}"`;
      await c.query(`UPDATE ${t} SET ${k} = NULL WHERE ${k} = $1`, [userId]);
    }

    await c.query(`DELETE FROM otp_codes WHERE lower(email) = lower($1)`, [email]);
    await c.query(`DELETE FROM otp_rate WHERE lower(email) = lower($1)`, [email]);
    await c.query(`DELETE FROM users WHERE user_id = $1`, [userId]);
  });
}
