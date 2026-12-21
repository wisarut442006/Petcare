import { NextResponse } from "next/server";
import { publicRoute } from "@/lib/api";
import { REFRESH_COOKIE, REFRESH_GRACE_SEC, readCookie, sha256, verifyRefreshToken } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { clearSessionCookies, issueSession, loadAuthUser } from "@/lib/services/session";

// POST /api/auth/refresh — rotate refresh token and issue a new Access Token
export const POST = publicRoute(async ({ req }) => {
  let token = readCookie(req, REFRESH_COOKIE);
  if (!token) {
    const b = await req.json().catch(() => ({}));
    token = typeof b?.refresh_token === "string" ? b.refresh_token : null;
  }
  const fail = () => clearSessionCookies(NextResponse.json({ error: "Refresh token ไม่ถูกต้องหรือหมดอายุ" }, { status: 401 }));
  if (!token) return fail();

  const userId = await verifyRefreshToken(token);
  if (!userId) return fail();

  // Single-use, with a short grace: the new token replaces this one, which then lasts REFRESH_GRACE_SEC more.
  // A phone that lost the reply (network drop, app closed) can ask again instead of being signed out.
  // LEAST keeps the first deadline, so asking again never extends it. Sign-out and password changes set
  // revoked_at, which ends a token at once.
  const accepted = await queryOne(
    `UPDATE refresh_tokens SET expires_at = LEAST(expires_at, now() + make_interval(secs => $3))
      WHERE token_hash = $1 AND user_id = $2 AND revoked_at IS NULL AND expires_at > now()
      RETURNING token_id`,
    [sha256(token), userId, REFRESH_GRACE_SEC],
  );
  if (!accepted) return fail();

  const user = await loadAuthUser(userId);
  if (!user || !user.isActive) return fail();
  return issueSession(user); // roles re-read from DB, so permission changes apply on refresh
});
