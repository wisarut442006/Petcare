import { body, reqInt, route } from "@/lib/api";
import { acceptReferral } from "@/lib/services/referrals";

/** POST /api/referrals/:id/accept { pet_id } | { create_new: true } — receiving clinic: link to a pet or create one */
export const POST = route<{ id: string }>(["RECEPTIONIST", "VET", "MANAGER"], async ({ req, user, params }) => {
  const b = await body(req);
  const createNew = b.create_new === true;
  return acceptReferral(reqInt(params.id, "referral_id"), user.clinicId!, user.userId, {
    createNew,
    petId: createNew ? null : reqInt(b.pet_id, "pet_id"),
  });
});
