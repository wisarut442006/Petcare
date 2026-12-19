import { NextResponse } from "next/server";
import { ApiError, body, isStaff, route } from "@/lib/api";
import { queryOne, runOutsideClinic } from "@/lib/db";
import { consentState } from "@/lib/services/consent";
import { deleteOwnerAccount } from "@/lib/services/accountDelete";
import { clearSessionCookies, ownerLinks } from "@/lib/services/session";

// GET /api/auth/me — any logged-in role: current profile + roles + clinic (also while the clinic awaits
// activation). Pet owners also get every clinic their account is linked to (none right after sign-up).
export const GET = route(
  "any",
  async ({ user }) => {
    // owner accounts belong to no clinic, so the profile is read outside the clinic context (by id)
    const profile = await runOutsideClinic(() =>
      queryOne(`SELECT user_id, email, full_name, phone, last_login_at, created_at,
                      (SELECT floor(extract(epoch FROM a.updated_at) * 1000)::bigint FROM user_avatars a WHERE a.user_id = users.user_id) AS avatar_version
                 FROM users WHERE user_id = $1`, [user.userId]),
    );
    const clinic = user.clinicId == null ? null : await queryOne(`SELECT c.clinic_id, c.name, c.status, c.clinic_type,
                (SELECT floor(extract(epoch FROM l.updated_at) * 1000)::bigint FROM clinic_logos l WHERE l.clinic_id = c.clinic_id) AS logo_version
           FROM clinics c WHERE c.clinic_id = $1`, [user.clinicId]);
    const clinics = user.roles.includes("OWNER") ? await ownerLinks(user.userId) : undefined;
    // privacy_ok false → the app asks to accept the current privacy notice before anything else
    const consent = await consentState(user.userId);
    return { ...profile, roles: user.roles, owner_id: user.ownerId, clinic, clinics, ...consent };
  },
  { inactiveClinic: true, noClinic: true },
);

// DELETE /api/auth/me { confirm: true } — a pet owner deletes their own account and everything that is
// theirs alone (see deleteOwnerAccount). Clinic records stay with the clinics. Staff accounts are refused:
// a clinic's administrator removes those.
export const DELETE = route(
  "any",
  async ({ req, user }) => {
    if (isStaff(user)) throw new ApiError(403, "บัญชีเจ้าหน้าที่คลินิกลบเองไม่ได้ ติดต่อผู้ดูแลคลินิก");
    const b = await body(req);
    if (b.confirm !== true) throw new ApiError(400, "กรุณายืนยันการลบบัญชี");
    await runOutsideClinic(() => deleteOwnerAccount(user.userId));
    return clearSessionCookies(NextResponse.json({ ok: true }));
  },
  { inactiveClinic: true, noClinic: true },
);
