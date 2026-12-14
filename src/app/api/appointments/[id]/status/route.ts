import { badRequest, body, notFound, oneOf, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { appointmentChangedByClinic } from "@/lib/services/ownerNotify";

const STATUSES = ["pending", "confirmed", "checked_in", "completed", "cancelled", "no_show"] as const;
const ALLOWED: Record<string, string[]> = {
  pending: ["confirmed", "cancelled"],
  confirmed: ["checked_in", "cancelled", "no_show", "pending"],
  checked_in: ["completed"],
  completed: [],
  cancelled: [],
  no_show: [],
};

// PATCH /api/appointments/:id/status — confirmed | cancelled | checked_in | ... (confirm / cancel notify the owner)
export const PATCH = route<{ id: string }>(["RECEPTIONIST", "VET", "MANAGER"], async ({ req, params }) => {
  const id = reqInt(params.id, "appointment_id");
  const next = oneOf((await body(req)).status, STATUSES, "status");
  const cur = await queryOne<{ status: string }>(`SELECT status FROM appointments WHERE appointment_id = $1`, [id]);
  if (!cur) throw notFound("ไม่พบนัดหมาย");
  if (!ALLOWED[cur.status].includes(next)) throw badRequest(`ไม่สามารถเปลี่ยนสถานะจาก ${cur.status} เป็น ${next}`);
  const row = await queryOne(`UPDATE appointments SET status = $2 WHERE appointment_id = $1 RETURNING *`, [id, next]);
  // the owner's app hears about confirmations and cancellations
  if (next === "confirmed" || next === "cancelled") await appointmentChangedByClinic(id, next);
  return row;
});
