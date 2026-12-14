import "server-only";
import { createHash, randomBytes } from "node:crypto";
import { createRemoteJWKSet, jwtVerify, type JWTPayload } from "jose";
import { query, queryOne } from "../db";

const AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const JWKS = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));

export const OAUTH_COOKIE = "google_oauth";

export const googleConfigured = () => !!(process.env.GOOGLE_CLIENT_ID && process.env.GOOGLE_CLIENT_SECRET);

/** Must exactly match an "Authorized redirect URI" in Google Cloud Console. */
export function redirectUri(req: Request) {
  if (process.env.GOOGLE_REDIRECT_URI) return process.env.GOOGLE_REDIRECT_URI;
  const base = process.env.APP_URL || new URL(req.url).origin;
  return `${base.replace(/\/$/, "")}/api/auth/google/callback`;
}

const b64url = (b: Buffer) => b.toString("base64url");

/** state (CSRF) + PKCE verifier, kept in a short-lived httpOnly cookie until the callback. */
export function newAuthRequest(req: Request, next: string | null) {
  const state = b64url(randomBytes(16));
  const verifier = b64url(randomBytes(32));
  const challenge = b64url(createHash("sha256").update(verifier).digest());
  const url = new URL(AUTH_URL);
  url.search = new URLSearchParams({
    client_id: process.env.GOOGLE_CLIENT_ID!,
    redirect_uri: redirectUri(req),
    response_type: "code",
    scope: "openid email profile",
    state,
    code_challenge: challenge,
    code_challenge_method: "S256",
    prompt: "select_account",
  }).toString();
  return { url, cookie: JSON.stringify({ state, verifier, next }) };
}

export type GoogleProfile = { sub: string; email: string; name: string };

/** Exchanges the authorization code and verifies the ID token (signature, issuer, audience, verified e-mail). */
export async function exchangeCode(req: Request, code: string, verifier: string): Promise<GoogleProfile> {
  const res = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      code,
      client_id: process.env.GOOGLE_CLIENT_ID!,
      client_secret: process.env.GOOGLE_CLIENT_SECRET!,
      redirect_uri: redirectUri(req),
      grant_type: "authorization_code",
      code_verifier: verifier,
    }),
  });
  const data = (await res.json().catch(() => ({}))) as { id_token?: string; error?: string };
  if (!res.ok || !data.id_token) throw new Error(`google token exchange failed: ${data.error ?? res.status}`);

  return verifyIdToken(data.id_token, [process.env.GOOGLE_CLIENT_ID!]);
}

/** Client IDs a mobile app's Google Sign-In may use (Android / iOS), besides the web client. */
export const mobileClientIds = () =>
  [process.env.GOOGLE_CLIENT_ID, ...(process.env.GOOGLE_MOBILE_CLIENT_IDS ?? "").split(",")].map((s) => s?.trim()).filter((s): s is string => !!s);

/** Verifies a Google ID token (signature, issuer, audience, verified e-mail). */
export async function verifyIdToken(idToken: string, audience: string[]): Promise<GoogleProfile> {
  const { payload } = await jwtVerify(idToken, JWKS, {
    issuer: ["https://accounts.google.com", "accounts.google.com"],
    audience,
  });
  return profileOf(payload);
}

function profileOf(payload: JWTPayload): GoogleProfile {
  if (!payload.sub || typeof payload.email !== "string" || payload.email_verified !== true) {
    throw new Error("google account e-mail is not verified");
  }
  return {
    sub: payload.sub,
    email: payload.email.toLowerCase(),
    name: (payload.name as string | undefined) ?? payload.email.split("@")[0],
  };
}

export type GoogleUser = { user_id: number; google_sub: string | null; is_active: boolean };

/**
 * 1) account already linked to this Google account  2) same verified e-mail → link it now
 * 3) null → new person (finish sign-up). "other_account" when the e-mail belongs to another Google login.
 */
export async function findGoogleUser(profile: GoogleProfile): Promise<GoogleUser | null | "other_account"> {
  let row = await queryOne<GoogleUser>(`SELECT user_id, google_sub, is_active FROM users WHERE google_sub = $1`, [profile.sub]);
  if (row) return row;
  row = await queryOne<GoogleUser>(`SELECT user_id, google_sub, is_active FROM users WHERE lower(email) = $1`, [profile.email]);
  if (row?.google_sub && row.google_sub !== profile.sub) return "other_account";
  if (row) {
    await query(`UPDATE users SET google_sub = $2, email_verified_at = COALESCE(email_verified_at, now()) WHERE user_id = $1`, [row.user_id, profile.sub]);
  }
  return row;
}
