import { isStaff, reqInt, route } from "@/lib/api";
import { detailForClinic, detailForOwner } from "@/lib/services/referrals";

/**
 * GET /api/referrals/:id — the source clinic (summary, never the receiving clinic), the receiving
 * clinic (snapshot + matching pets) or the owner (snapshot + where it went).
 */
export const GET = route<{ id: string }>(
  "any",
  async ({ user, params }) => {
    const id = reqInt(params.id, "referral_id");
    return isStaff(user) ? detailForClinic(id, user) : detailForOwner(id, user);
  },
  { noClinic: true },
);
