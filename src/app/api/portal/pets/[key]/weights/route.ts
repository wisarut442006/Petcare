import { body, route } from "@/lib/api";
import { addWeight, combinedWeights, parsePetKey, petGroup } from "@/lib/services/ownerPets";

type P = { key: string };

/** GET /api/portal/pets/:key/weights — pet owner: weights of the animal from every linked record, oldest first, each with `place` */
export const GET = route<P>(
  ["OWNER"],
  async ({ user, params }) => {
    const { group } = await petGroup(user.userId, parsePetKey(params.key));
    return combinedWeights(user.userId, group.members);
  },
  { noClinic: true },
);

/**
 * POST /api/portal/pets/:key/weights — pet owner: a weight weighed at home { weight_kg, measured_on?, note? }, on that record.
 * A clinic record keeps it with that clinic (as POST /api/pets/:id/weights); a home record keeps it in the owner's account.
 */
export const POST = route<P>(["OWNER"], async ({ req, user, params }) => addWeight(user.userId, params.key, await body(req)), { noClinic: true, status: 201 });
