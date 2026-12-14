import bcrypt from "bcryptjs";
import { ApiError, body, reqPassword, route } from "@/lib/api";
import { queryOne, runOutsideClinic, withTransaction } from "@/lib/db";
import { issueSession, loadAuthUser } from "@/lib/services/session";

/**
 * POST /api/auth/change-password { current_password, new_password } — any signed-in account.
 * An account created with Google (no password yet) may set one without current_password.
 * Signs out every other device (all refresh tokens revoked) and returns a fresh session.
 */
export const POST = route(
  "any",
  async ({ req, user }) => {
    const b = await body(req);
    const next = reqPassword(b.new_password, "รหัสผ่านใหม่");
    const row = await runOutsideClinic(() => queryOne<{ password_hash: string | null }>(`SELECT password_hash FROM users WHERE user_id = $1`, [user.userId]));
    if (!row) throw new ApiError(404, "ไม่พบบัญชี");
    if (row.password_hash) {
      if (typeof b.current_password !== "string" || !(await bcrypt.compare(b.current_password, row.password_hash)))
        throw new ApiError(400, "รหัสผ่านปัจจุบันไม่ถูกต้อง");
      if (await bcrypt.compare(next, row.password_hash)) throw new ApiError(400, "รหัสผ่านใหม่ต้องไม่ซ้ำรหัสเดิม");
    }
    const hash = await bcrypt.hash(next, 10);
    await runOutsideClinic(() =>
      withTransaction(async (c) => {
        await c.query(`UPDATE users SET password_hash = $2 WHERE user_id = $1`, [user.userId, hash]);
        await c.query(`UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL`, [user.userId]);
      }),
    );
    return issueSession((await loadAuthUser(user.userId, user.clinicId))!);
  },
  { noClinic: true, inactiveClinic: true },
);
