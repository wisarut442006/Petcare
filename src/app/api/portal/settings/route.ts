import { badRequest, body, reqPhone, reqStr, route } from "@/lib/api";
import { query, queryOne, runOutsideClinic } from "@/lib/db";
import { prefsOf, type NotifyPrefs } from "@/lib/services/ownerNotify";
import { ownerLinks } from "@/lib/services/session";

async function settings(userId: number) {
  const u = await runOutsideClinic(() =>
    queryOne<any>(
      `SELECT user_id, email, full_name, phone, (password_hash IS NOT NULL) AS has_password, (google_sub IS NOT NULL) AS google_linked,
              notify_prefs, created_at, privacy_accepted_at,
              (SELECT floor(extract(epoch FROM a.updated_at) * 1000)::bigint FROM user_avatars a WHERE a.user_id = users.user_id) AS avatar_version
         FROM users WHERE user_id = $1`,
      [userId],
    ),
  );
  const { notify_prefs, ...profile } = u;
  return { profile, prefs: prefsOf(notify_prefs), clinics: await ownerLinks(userId) };
}

/** GET /api/portal/settings — pet owner: profile, notification settings, linked clinics */
export const GET = route(["OWNER"], async ({ user }) => settings(user.userId), { noClinic: true });

/**
 * PATCH /api/portal/settings { full_name?, phone?, prefs? } — pet owner: edit profile and/or notification settings.
 * prefs keys: appointment_updates, appointment_reminder, reminder_hours (3 | 24), vaccine_reminder, push, email.
 * The e-mail is the sign-in identity and cannot be changed here.
 */
export const PATCH = route(
  ["OWNER"],
  async ({ req, user }) => {
    const b = await body(req);
    if (b.full_name !== undefined || b.phone !== undefined) {
      const name = b.full_name !== undefined ? reqStr(b.full_name, "ชื่อ-นามสกุล").slice(0, 150) : null;
      const phone = b.phone !== undefined ? reqPhone(b.phone) : null;
      await runOutsideClinic(() =>
        query(`UPDATE users SET full_name = COALESCE($2, full_name), phone = COALESCE($3, phone) WHERE user_id = $1`, [user.userId, name, phone]),
      );
    }
    if (b.prefs !== undefined) {
      if (!b.prefs || typeof b.prefs !== "object") throw badRequest("prefs ไม่ถูกต้อง");
      const p = b.prefs as Record<string, unknown>;
      const patch: Partial<NotifyPrefs> = {};
      for (const k of ["appointment_updates", "appointment_reminder", "vaccine_reminder", "push", "email"] as const) {
        if (p[k] === undefined) continue;
        if (typeof p[k] !== "boolean") throw badRequest(`${k} ต้องเป็น true/false`);
        patch[k] = p[k] as boolean;
      }
      if (p.reminder_hours !== undefined) {
        if (p.reminder_hours !== 3 && p.reminder_hours !== 24) throw badRequest("reminder_hours ต้องเป็น 3 หรือ 24");
        patch.reminder_hours = p.reminder_hours;
      }
      await runOutsideClinic(() =>
        query(`UPDATE users SET notify_prefs = notify_prefs || $2::jsonb WHERE user_id = $1`, [user.userId, JSON.stringify(patch)]),
      );
    }
    return settings(user.userId);
  },
  { noClinic: true },
);
