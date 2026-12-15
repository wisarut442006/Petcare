import "server-only";
import { NextResponse } from "next/server";
import type { PoolClient } from "pg";
import { query, queryOne, runOutsideClinic } from "../db";
import {
  ACCESS_COOKIE,
  ACCESS_TTL_SEC,
  REFRESH_COOKIE,
  REFRESH_TTL_SEC,
  sha256,
  signAccessToken,
  signRefreshToken,
  type AuthUser,
} from "../auth";
import type { Role } from "../roles";

/**
 * Session identity for a user. Staff belong to users.clinic_id. A pet-owner account belongs to no
 * clinic: its clinic is the linked one it is looking at — `preferClinic` if linked, else the one it
 * looked at last, else its most recently linked one; null when it is not linked to any clinic yet.
 * Runs outside the clinic context (owner accounts and their links span clinics).
 */
export function loadAuthUser(userId: number, preferClinic?: number | null): Promise<(AuthUser & { isActive: boolean }) | null> {
  return runOutsideClinic(async () => {
    const row = await queryOne<{
      user_id: number;
      email: string;
      full_name: string;
      is_active: boolean;
      roles: Role[];
      clinic_id: number | null;
      portal_clinic_id: number | null;
    }>(
      `SELECT u.user_id, u.email, u.full_name, u.is_active, u.clinic_id, u.portal_clinic_id,
              COALESCE(array_agg(r.code) FILTER (WHERE r.code IS NOT NULL), '{}') AS roles
         FROM users u
         LEFT JOIN user_roles ur ON ur.user_id = u.user_id
         LEFT JOIN roles r ON r.role_id = ur.role_id
        WHERE u.user_id = $1
        GROUP BY u.user_id`,
      [userId],
    );
    if (!row) return null;
    const base = { userId: row.user_id, email: row.email, name: row.full_name, roles: row.roles, isActive: row.is_active };
    if (row.clinic_id != null) {
      const own = await queryOne<{ owner_id: number }>(`SELECT owner_id FROM owners WHERE clinic_id = $1 AND user_id = $2`, [row.clinic_id, userId]);
      return { ...base, clinicId: row.clinic_id, ownerId: own?.owner_id ?? null };
    }
    if (!row.roles.includes("OWNER")) return null; // a staff account must belong to a clinic
    const links = await ownerLinks(userId);
    const pick = links.find((l) => l.clinic_id === preferClinic) ?? links.find((l) => l.clinic_id === row.portal_clinic_id) ?? links[0];
    return { ...base, clinicId: pick?.clinic_id ?? null, ownerId: pick?.owner_id ?? null };
  });
}

export type OwnerLink = { clinic_id: number; owner_id: number; hn: string; clinic_name: string; province: string | null };

/** Clinics a pet-owner account is linked to (active clinics only), most recently linked first. */
export function ownerLinks(userId: number): Promise<OwnerLink[]> {
  return runOutsideClinic(() =>
    query<OwnerLink>(
      `SELECT o.clinic_id, o.owner_id, o.hn, c.name AS clinic_name, c.province
         FROM owners o JOIN clinics c ON c.clinic_id = o.clinic_id
        WHERE o.user_id = $1 AND c.status = 'active'
        ORDER BY o.owner_id DESC`,
      [userId],
    ),
  );
}

/** Creates a new access + refresh pair and stores the refresh token's hash. */
async function createTokens(user: AuthUser) {
  const accessToken = await signAccessToken(user);
  const refreshToken = await signRefreshToken(user.userId);
  await query(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, now() + make_interval(secs => $3))`,
    [user.userId, sha256(refreshToken), REFRESH_TTL_SEC],
  );
  return { accessToken, refreshToken };
}

function setSessionCookies(res: NextResponse, t: { accessToken: string; refreshToken: string }) {
  const secure = process.env.NODE_ENV === "production";
  res.cookies.set(ACCESS_COOKIE, t.accessToken, { httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: ACCESS_TTL_SEC });
  res.cookies.set(REFRESH_COOKIE, t.refreshToken, { httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: REFRESH_TTL_SEC });
  return res;
}

/** Replaces only the access-token cookie (identity changed mid-session; the refresh token stays as it is). */
export async function renewAccessCookie(res: NextResponse, user: AuthUser) {
  const secure = process.env.NODE_ENV === "production";
  res.cookies.set(ACCESS_COOKIE, await signAccessToken(user), { httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: ACCESS_TTL_SEC });
}

/** Issues a new session as JSON (tokens in body + httpOnly cookies). */
export async function issueSession(user: AuthUser) {
  const t = await createTokens(user);
  const res = NextResponse.json({
    access_token: t.accessToken,
    refresh_token: t.refreshToken,
    token_type: "Bearer",
    expires_in: ACCESS_TTL_SEC,
    user: { user_id: user.userId, email: user.email, full_name: user.name, roles: user.roles, owner_id: user.ownerId },
  });
  return setSessionCookies(res, t);
}

/** Issues a new session and redirects (used by the Google OAuth callback). */
export async function issueSessionRedirect(user: AuthUser, url: URL) {
  return setSessionCookies(NextResponse.redirect(url), await createTokens(user));
}

/**
 * Creates a pet-owner account (user + OWNER role) that belongs to no clinic, inside a transaction
 * run outside the clinic context. Clinics that already recorded this (OTP/Google-verified) e-mail
 * on an owners record with no account get linked automatically — the newest record per clinic.
 */
export async function createOwnerAccount(
  c: PoolClient,
  a: { email: string; fullName: string; phone: string; passwordHash: string | null; googleSub?: string | null },
): Promise<number> {
  const u = await c.query<{ user_id: number }>(
    `INSERT INTO users (clinic_id, email, password_hash, full_name, phone, google_sub, email_verified_at, last_login_at)
     VALUES (NULL, $1, $2, $3, $4, $5, now(), now()) RETURNING user_id`,
    [a.email, a.passwordHash, a.fullName, a.phone, a.googleSub ?? null],
  );
  const userId = u.rows[0].user_id;
  await c.query(`INSERT INTO user_roles (user_id, role_id) SELECT $1, role_id FROM roles WHERE code = 'OWNER'`, [userId]);
  await c.query(
    `UPDATE owners SET user_id = $1
      WHERE owner_id IN (SELECT DISTINCT ON (clinic_id) owner_id FROM owners
                          WHERE lower(email) = $2 AND user_id IS NULL ORDER BY clinic_id, owner_id DESC)`,
    [userId, a.email],
  );
  return userId;
}

export type OwnerAccount = { user_id: number; email: string; full_name: string; phone: string | null };

/**
 * Finds a pet-owner account for the clinic counter, by e-mail (exact) or phone (must match exactly
 * one account). Runs outside the clinic context: owner accounts belong to no clinic.
 */
export function findOwnerAccount(by: { email?: string | null; phone?: string | null }): Promise<OwnerAccount[]> {
  return runOutsideClinic(() =>
    query<OwnerAccount>(
      `SELECT u.user_id, u.email, u.full_name, u.phone FROM users u
        WHERE u.clinic_id IS NULL AND u.is_active
          AND EXISTS (SELECT 1 FROM user_roles ur JOIN roles r ON r.role_id = ur.role_id WHERE ur.user_id = u.user_id AND r.code = 'OWNER')
          AND (($1::text IS NOT NULL AND lower(u.email) = lower($1))
               OR ($2::text IS NOT NULL AND regexp_replace(u.phone, '\\D', '', 'g') = regexp_replace($2, '\\D', '', 'g')))
        LIMIT 5`,
      [by.email ?? null, by.phone ?? null],
    ),
  );
}

export function clearSessionCookies(res: NextResponse) {
  res.cookies.set(ACCESS_COOKIE, "", { path: "/", maxAge: 0 });
  res.cookies.set(REFRESH_COOKIE, "", { path: "/", maxAge: 0 });
  return res;
}
