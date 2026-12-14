import { body, reqInt, route } from "@/lib/api";
import { issueReferral, listForClinic } from "@/lib/services/referrals";

/** GET /api/referrals?dir=in|out — staff: referrals received by (in) or issued by (out) this clinic */
export const GET = route(["RECEPTIONIST", "VET", "NURSE", "MANAGER"], async ({ user, url }) =>
  listForClinic(user.clinicId!, url.searchParams.get("dir") === "out" ? "out" : "in"),
);

/**
 * POST /api/referrals { pet_id } — staff (path B): issue a referral for one of this clinic's pets.
 * Builds the PDF snapshot + code/QR; if the owner has an app account it lands in their app too.
 */
export const POST = route(
  ["RECEPTIONIST", "VET", "MANAGER"],
  async ({ req, user }) => {
    const b = await body(req);
    return issueReferral({ clinicId: user.clinicId!, petId: reqInt(b.pet_id, "pet_id"), via: "clinic", issuedBy: user.userId });
  },
  { status: 201 },
);
