import { body, isStaff, route } from "@/lib/api";
import { query, queryOne, runOutsideClinic } from "@/lib/db";
import { sendDueReminders } from "@/lib/services/ownerNotify";

const COLS = `notification_id, kind, title, body, link, ref_type, ref_id, created_at, read_at`;

// Owner list: which animal and clinic each notification is about, so the app can filter by pet.
// `pet_key` is as in /api/portal/pets ("p12"); an outside-clinic appointment may have only the
// pet's name. All null when the thing it was about is gone.
const OWNER_SQL = `
  SELECT ${COLS.split(", ").map((c) => `n.${c}`).join(", ")},
         COALESCE('p' || COALESCE(a.pet_id, va.pet_id, r.source_pet_id), x.pet_key) AS pet_key,
         COALESCE(p.name, r.pet_name, x.pet_name) AS pet_name,
         COALESCE(c.name, x.clinic_name) AS clinic_name
    FROM notifications n
    LEFT JOIN appointments a ON n.ref_type = 'appointment' AND a.appointment_id = n.ref_id
    LEFT JOIN vaccinations va ON n.ref_type = 'vaccination' AND va.vaccine_record_id = n.ref_id
    LEFT JOIN referrals r ON n.ref_type = 'referral' AND r.referral_id = n.ref_id AND r.owner_user_id = n.user_id
    LEFT JOIN external_appointments x ON n.ref_type = 'external_appointment' AND x.ext_appt_id = n.ref_id AND x.user_id = n.user_id
    LEFT JOIN pets p ON p.pet_id = COALESCE(a.pet_id, va.pet_id)
    LEFT JOIN clinics c ON c.clinic_id = COALESCE(a.clinic_id, va.clinic_id,
                             CASE WHEN n.kind = 'referral_received' THEN r.source_clinic_id ELSE r.claimed_clinic_id END)
   WHERE n.user_id = $1 ORDER BY n.created_at DESC LIMIT 50`;

/**
 * GET /api/notifications — staff: the clinic's notifications (shared by its staff);
 * pet owner: their own, each with pet_key / pet_name / clinic_name. Newest 50 + unread count.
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
        query(OWNER_SQL, [user.userId]),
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
