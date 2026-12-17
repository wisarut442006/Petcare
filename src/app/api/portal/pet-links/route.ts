import { badRequest, body, route } from "@/lib/api";
import { linkPets } from "@/lib/services/ownerPets";

/**
 * POST /api/portal/pet-links { keys: ["p12", "h3", …], via?: "owner" | "match" } — pet owner: these records are the
 * same animal. Only the owner's view changes (shown together); no data is copied and no clinic is told.
 */
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => {
    const b = await body(req);
    if (!Array.isArray(b.keys)) throw badRequest("กรุณาระบุ keys");
    return linkPets(user.userId, b.keys, b.via === "match" ? "match" : "owner");
  },
  { noClinic: true },
);
