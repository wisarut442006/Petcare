import { body, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { assertPetAccess } from "@/lib/services/pets";
import { parseWeighing } from "@/lib/services/ownerPets";
import { weightHistory } from "@/lib/services/petWeights";

type P = { id: string };

// GET /api/pets/:id/weights — every role (owners: own pets only): weight history, oldest first
// (clinic visits + weights the owner recorded at home)
export const GET = route<P>("any", async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  return weightHistory(id, user.userId);
});

// POST /api/pets/:id/weights — pet owner: record a weight weighed at home { weight_kg, measured_on?, note? }.
// Does not change pets.weight_kg (the clinic's weight is the one used for doses).
export const POST = route<P>(["OWNER"], async ({ req, user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  const x = parseWeighing(await body(req));
  return queryOne(
    `INSERT INTO pet_weights (pet_id, weight_kg, measured_on, note, recorded_by) VALUES ($1, round($2::numeric, 2), $3, $4, $5)
     RETURNING weight_id, weight_kg, to_char(measured_on, 'YYYY-MM-DD') AS measured_on, note`,
    [id, x.weight_kg, x.measured_on, x.note, user.userId],
  );
}, { status: 201 });
