import { notFound, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { assertPetAccess } from "@/lib/services/pets";

// DELETE /api/pets/:id/weights/:wid — pet owner: remove a home weight they recorded themselves
export const DELETE = route<{ id: string; wid: string }>(["OWNER"], async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  const row = await queryOne(`DELETE FROM pet_weights WHERE weight_id = $1 AND pet_id = $2 AND recorded_by = $3 RETURNING weight_id`, [
    reqInt(params.wid, "weight_id"), id, user.userId,
  ]);
  if (!row) throw notFound("ไม่พบรายการน้ำหนัก");
  return { ok: true };
});
