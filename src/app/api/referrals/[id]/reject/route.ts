import { body, optStr, reqInt, route } from "@/lib/api";
import { rejectReferral } from "@/lib/services/referrals";

/** POST /api/referrals/:id/reject { reason? } — receiving clinic: decline (the owner is told) */
export const POST = route<{ id: string }>(["RECEPTIONIST", "VET", "MANAGER"], async ({ req, user, params }) => {
  const b = await body(req).catch(() => ({}) as Record<string, unknown>);
  return rejectReferral(reqInt(params.id, "referral_id"), user.clinicId!, user.userId, optStr(b.reason)?.slice(0, 500) ?? null);
});
