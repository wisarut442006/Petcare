import { badRequest, body, optStr, reqDate, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { assertPetAccess } from "@/lib/services/pets";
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
  const b = await body(req);
  const w = Number(b.weight_kg);
  if (!Number.isFinite(w) || w <= 0 || w >= 1000) throw badRequest("น้ำหนักต้องมากกว่า 0 และน้อยกว่า 1000 กก.");
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });
  const on = b.measured_on ? reqDate(b.measured_on, "วันที่ชั่ง") : today;
  if (on > today) throw badRequest("วันที่ชั่งต้องไม่เกินวันนี้");
  const note = optStr(b.note);
  if (note && note.length > 200) throw badRequest("หมายเหตุยาวเกิน 200 ตัวอักษร");
  return queryOne(
    `INSERT INTO pet_weights (pet_id, weight_kg, measured_on, note, recorded_by) VALUES ($1, round($2::numeric, 2), $3, $4, $5)
     RETURNING weight_id, weight_kg, to_char(measured_on, 'YYYY-MM-DD') AS measured_on, note`,
    [id, w, on, note, user.userId],
  );
}, { status: 201 });
