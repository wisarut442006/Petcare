import { notFound, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { importedForPet } from "@/lib/services/referrals";

/** GET /api/pets/:id/imported — staff: history received from other clinics for this pet (read-only, "รับมาจาก…") */
export const GET = route<{ id: string }>(["RECEPTIONIST", "VET", "NURSE", "MANAGER"], async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  if (!(await queryOne(`SELECT 1 FROM pets WHERE pet_id = $1`, [id]))) throw notFound("ไม่พบสัตว์เลี้ยง");
  return importedForPet(user.clinicId!, id);
});
