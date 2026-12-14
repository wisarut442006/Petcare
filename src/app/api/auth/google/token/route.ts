import { ApiError, badRequest, body, publicRoute } from "@/lib/api";
import { signSignupTicket } from "@/lib/auth";
import { query } from "@/lib/db";
import { findGoogleUser, mobileClientIds, verifyIdToken } from "@/lib/services/google";
import { issueSession, loadAuthUser } from "@/lib/services/session";

/**
 * POST /api/auth/google/token { id_token } — mobile app: native Google Sign-In.
 * The app sends the Google ID token; audiences allowed: GOOGLE_CLIENT_ID + GOOGLE_MOBILE_CLIENT_IDS.
 *  - existing / same-e-mail account → 200 session (access_token + refresh_token, like /auth/login)
 *  - new person → 202 { signup_ticket, email, name }: the app asks for the phone number, then calls
 *    POST /api/auth/google/complete { signup_ticket, full_name, phone }
 */
export const POST = publicRoute(async ({ req }) => {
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
  const row = await findGoogleUser(profile);
  if (row === "other_account") throw new ApiError(409, "อีเมลนี้ผูกกับบัญชี Google อื่นอยู่แล้ว");
  if (!row) {
    return new Response(JSON.stringify({ signup_ticket: await signSignupTicket(profile), email: profile.email, name: profile.name }), {
      status: 202,
      headers: { "Content-Type": "application/json" },
    });
  }
  if (!row.is_active) throw new ApiError(403, "บัญชีนี้ถูกระงับการใช้งาน");
  await query(`UPDATE users SET last_login_at = now() WHERE user_id = $1`, [row.user_id]);
  return issueSession((await loadAuthUser(row.user_id))!);
});
