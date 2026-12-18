import { NextResponse } from "next/server";
import { publicRoute } from "@/lib/api";
import { REFRESH_COOKIE, readCookie, sha256 } from "@/lib/auth";
import { query } from "@/lib/db";
import { clearSessionCookies } from "@/lib/services/session";

// POST /api/auth/logout — revoke refresh token and clear cookies.
// Mobile apps have no cookie: they send { refresh_token } in the body instead (same as /api/auth/refresh).
export const POST = publicRoute(async ({ req }) => {
  let token = readCookie(req, REFRESH_COOKIE);
  if (!token) {
    const b = await req.json().catch(() => ({}));
    token = typeof b?.refresh_token === "string" ? b.refresh_token : null;
  }
  if (token) await query(`UPDATE refresh_tokens SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL`, [sha256(token)]);
  return clearSessionCookies(NextResponse.json({ ok: true }));
});
