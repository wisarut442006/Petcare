import { reqInt, route } from "@/lib/api";
import { deleteWeight } from "@/lib/services/ownerPets";

/** DELETE /api/portal/pets/:key/weights/:wid — pet owner: remove a home weight they recorded on that record */
export const DELETE = route<{ key: string; wid: string }>(
  ["OWNER"],
  async ({ user, params }) => deleteWeight(user.userId, params.key, reqInt(params.wid, "weight_id")),
  { noClinic: true },
);
