import { body, isStaff, route } from "@/lib/api";
import { query, queryOne, runOutsideClinic } from "@/lib/db";
import { sendDueReminders } from "@/lib/services/ownerNotify";

const COLS = `notification_id, kind, title, body, link, ref_type, ref_id, created_at, read_at`;

/**
 * GET /api/notifications — staff: the clinic's notifications (shared by its staff);
 * pet owner: their own. Newest 50 + unread count.
 */
export const GET = route(
  "any",
  async ({ user }) => {
    if (isStaff(user)) {
      if (user.clinicId == null) return { unread: 0, items: [] };
      const [items, c] = await Promise.all([
        query(`SELECT ${COLS} FROM notifications WHERE clinic_id = $1 ORDER BY created_at DESC LIMIT 50`, [user.clinicId]),
        queryOne<{ n: number }>(`SELECT count(*)::int AS n FROM notifications WHERE clinic_id = $1 AND read_at IS NULL`, [user.clinicId]),
      ]);
      return { unread: c!.n, items };
    }
    // reminders are also swept every 5 minutes; checking here makes them appear the moment they are due
    await sendDueReminders(user.userId);
    return runOutsideClinic(async () => {
      const [items, c] = await Promise.all([
        query(`SELECT ${COLS} FROM notifications WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50`, [user.userId]),
        queryOne<{ n: number }>(`SELECT count(*)::int AS n FROM notifications WHERE user_id = $1 AND read_at IS NULL`, [user.userId]),
      ]);
      return { unread: c!.n, items };
    });
  },
  { noClinic: true },
);

/** POST /api/notifications { ids?: number[] } — mark as read (no ids = all) */
export const POST = route(
  "any",
  async ({ req, user }) => {
    const b = await body(req).catch(() => ({}) as Record<string, unknown>);
    const ids = Array.isArray(b.ids) ? b.ids.filter((x): x is number => Number.isInteger(x)) : null;
    if (isStaff(user)) {
      await query(`UPDATE notifications SET read_at = now() WHERE clinic_id = $1 AND read_at IS NULL AND ($2::int[] IS NULL OR notification_id = ANY($2))`, [
        user.clinicId,
        ids,
      ]);
    } else {
      await runOutsideClinic(() =>
        query(`UPDATE notifications SET read_at = now() WHERE user_id = $1 AND read_at IS NULL AND ($2::int[] IS NULL OR notification_id = ANY($2))`, [
          user.userId,
          ids,
        ]),
      );
    }
    return { ok: true };
  },
  { noClinic: true },
);
