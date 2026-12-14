import { badRequest, body, oneOf, route } from "@/lib/api";
import { query, runOutsideClinic } from "@/lib/db";

const PLATFORMS = ["android", "ios", "web"] as const;

/**
 * POST /api/devices { token, platform } — mobile app: register this device's push token (FCM) for the
 * signed-in account. A token moves to the newest account that registers it (shared phone, re-login).
 */
export const POST = route(
  "any",
  async ({ req, user }) => {
    const b = await body(req);
    const token = typeof b.token === "string" ? b.token.trim() : "";
    if (token.length < 20 || token.length > 512) throw badRequest("device token ไม่ถูกต้อง");
    const platform = oneOf(b.platform, PLATFORMS, "platform");
    await runOutsideClinic(() =>
      query(
        `INSERT INTO device_tokens (token, user_id, platform) VALUES ($1,$2,$3)
         ON CONFLICT (token) DO UPDATE SET user_id = EXCLUDED.user_id, platform = EXCLUDED.platform, last_seen_at = now()`,
        [token, user.userId, platform],
      ),
    );
    return { ok: true };
  },
  { noClinic: true, inactiveClinic: true },
);

/** DELETE /api/devices { token } — on sign-out: stop pushing to this device */
export const DELETE = route(
  "any",
  async ({ req, user }) => {
    const b = await body(req).catch(() => ({}) as Record<string, unknown>);
    if (typeof b.token !== "string") throw badRequest("กรุณาระบุ token");
    await runOutsideClinic(() => query(`DELETE FROM device_tokens WHERE token = $1 AND user_id = $2`, [b.token, user.userId]));
    return { ok: true };
  },
  { noClinic: true, inactiveClinic: true },
);
