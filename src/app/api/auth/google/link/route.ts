import { ApiError, badRequest, body, route } from "@/lib/api";
import { queryOne, runOutsideClinic } from "@/lib/db";
import { mobileClientIds, verifyIdToken } from "@/lib/services/google";

/**
 * POST /api/auth/google/link { id_token } — signed-in account: link a Google account to it (mobile app).
 * Only a Google account with the SAME verified e-mail as this account can be linked, and only one per account.
 * → { google_linked: true }
 */
export const POST = route(
  "any",
  async ({ req, user }) => {
    const audiences = mobileClientIds();
    if (!audiences.length) throw new ApiError(503, "ยังไม่ได้ตั้งค่าการเข้าสู่ระบบด้วย Google");
    const b = await body(req);
    if (typeof b.id_token !== "string" || !b.id_token) throw badRequest("กรุณาส่ง id_token");

    let profile;
    try {
      profile = await verifyIdToken(b.id_token, audiences);
    } catch {
      throw new ApiError(401, "Google token ไม่ถูกต้องหรือหมดอายุ");
    }

    return runOutsideClinic(async () => {
      const me = await queryOne<{ email: string; google_sub: string | null }>(`SELECT email, google_sub FROM users WHERE user_id = $1`, [user.userId]);
      if (!me) throw new ApiError(404, "ไม่พบบัญชี");
      if (me.google_sub === profile.sub) return { google_linked: true };
      if (me.google_sub) throw new ApiError(409, "บัญชีนี้เชื่อมกับบัญชี Google อื่นอยู่แล้ว");
      if (me.email.toLowerCase() !== profile.email)
        throw new ApiError(400, `ต้องใช้บัญชี Google ที่อีเมลตรงกับบัญชีนี้ (${me.email})`, { code: "EMAIL_MISMATCH" });
      const taken = await queryOne(`SELECT 1 FROM users WHERE google_sub = $1 AND user_id <> $2`, [profile.sub, user.userId]);
      if (taken) throw new ApiError(409, "บัญชี Google นี้เชื่อมกับบัญชีอื่นอยู่แล้ว");
      await queryOne(`UPDATE users SET google_sub = $2, email_verified_at = COALESCE(email_verified_at, now()) WHERE user_id = $1 RETURNING user_id`, [user.userId, profile.sub]);
      return { google_linked: true };
    });
  },
  { noClinic: true },
);
