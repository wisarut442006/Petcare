import { body, optNum, reqInt, route } from "@/lib/api";
import { assertOwnPet, ownerLink } from "@/lib/services/ownerRecords";
import { issueReferral, listForOwner } from "@/lib/services/referrals";

/** GET /api/portal/referrals — pet owner: referrals they issued + ones clinics issued for them, with status */
export const GET = route(["OWNER"], async ({ user }) => listForOwner(user.userId), { noClinic: true });

/**
 * POST /api/portal/referrals { pet_id, clinic_id? } — pet owner (path A): transfer a pet's history out of
 * a linked clinic. Tapping it is the owner's consent. Returns the code; the PDF is at /api/referrals/:id/pdf.
 * The clinic is told (in-app notification) but does not need to approve.
 */
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => {
    const b = await body(req);
    const link = await ownerLink(user.userId, optNum(b.clinic_id) ?? user.clinicId);
    const petId = reqInt(b.pet_id, "pet_id");
    await assertOwnPet(link, petId);
    return issueReferral({ clinicId: link.clinic_id, petId, via: "owner", issuedBy: user.userId });
  },
  { status: 201, noClinic: true },
);
