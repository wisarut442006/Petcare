import { ApiError, body, reqInt, route } from "@/lib/api";
import { query, runOutsideClinic } from "@/lib/db";
import { issueSession, loadAuthUser } from "@/lib/services/session";

// POST /api/auth/switch-clinic { clinic_id } — pet owner: look at another clinic the account is linked to.
// Issues a new session for that clinic and remembers it for the next sign-in.
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => {
    const clinicId = reqInt((await body(req)).clinic_id, "clinic_id");
    const next = await loadAuthUser(user.userId, clinicId);
    if (!next || next.clinicId !== clinicId) throw new ApiError(403, "บัญชีนี้ไม่ได้ผูกกับคลินิกนี้");
    await runOutsideClinic(() => query(`UPDATE users SET portal_clinic_id = $1 WHERE user_id = $2`, [clinicId, user.userId]));
    return issueSession(next);
  },
  { noClinic: true },
);
