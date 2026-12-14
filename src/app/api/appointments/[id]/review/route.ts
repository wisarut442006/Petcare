import { badRequest, body, conflict, notFound, oneOf, optStr, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { appointmentChangedByClinic } from "@/lib/services/ownerNotify";

const TYPES = ["checkup", "vaccine", "followup", "surgery", "grooming"] as const;

/**
 * POST /api/appointments/:id/review — staff answer a pending request (from the owner's portal / app):
 *   { action: "confirm", appointment_at?, doctor_id?, duration_min?, type? }
 *       confirm as requested, or change time / doctor / service and confirm at once
 *       (the owner is told the new time and can cancel or ask again)
 *   { action: "reject", reason? } → cancelled, the owner is told why
 */
export const POST = route<{ id: string }>(["RECEPTIONIST", "VET", "MANAGER"], async ({ req, params }) => {
  const id = reqInt(params.id, "appointment_id");
  const b = await body(req);
  const action = oneOf(b.action, ["confirm", "reject"] as const, "action");
  const cur = await queryOne<{ status: string; appointment_at: string; doctor_id: number | null; duration_min: number; type: string }>(
    `SELECT status, appointment_at, doctor_id, duration_min, type FROM appointments WHERE appointment_id = $1`,
    [id],
  );
  if (!cur) throw notFound("ไม่พบนัดหมาย");
  if (cur.status !== "pending") throw conflict("คำขอนี้ได้รับการตอบไปแล้ว");

  if (action === "reject") {
    const reason = optStr(b.reason);
    if (reason && reason.length > 300) throw badRequest("เหตุผลยาวเกิน 300 ตัวอักษร");
    const row = await queryOne(
      `UPDATE appointments SET status = 'cancelled', cancel_reason = $2 WHERE appointment_id = $1 AND status = 'pending' RETURNING *`,
      [id, reason],
    );
    if (!row) throw conflict("คำขอนี้ได้รับการตอบไปแล้ว");
    await appointmentChangedByClinic(id, "rejected", { reason });
    return row;
  }

  // confirm, optionally with changes (time is local Bangkok YYYY-MM-DDTHH:mm)
  let at: string | null = null;
  if (b.appointment_at != null && b.appointment_at !== "") {
    if (typeof b.appointment_at !== "string" || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(b.appointment_at)) throw badRequest("วันเวลานัดต้องอยู่ในรูปแบบ YYYY-MM-DDTHH:mm");
    at = b.appointment_at;
  }
  const doctorId = b.doctor_id === undefined ? cur.doctor_id : b.doctor_id ? reqInt(b.doctor_id, "doctor_id") : null;
  const duration = b.duration_min ? reqInt(b.duration_min, "duration_min", 10) : cur.duration_min;
  const type = b.type ? oneOf(b.type, TYPES, "ประเภทนัด") : cur.type;

  const slot = await queryOne<{ start: string; moved: boolean; past: boolean }>(
    `SELECT s AS start, s <> $2::timestamptz AS moved, s < now() AS past
       FROM (SELECT COALESCE($1::timestamp AT TIME ZONE 'Asia/Bangkok', $2::timestamptz) AS s) x`,
    [at, cur.appointment_at],
  );
  if (slot!.past) throw badRequest(at ? "ไม่สามารถนัดย้อนหลังได้" : "เวลาที่ขอผ่านไปแล้ว — กรุณาเลือกเวลาใหม่");
  if (doctorId) {
    const clash = await queryOne(
      `SELECT appointment_id FROM appointments
        WHERE doctor_id = $1 AND appointment_id <> $4 AND status IN ('pending','confirmed','checked_in')
          AND tstzrange(appointment_at, appointment_at + make_interval(mins => duration_min))
              && tstzrange($2::timestamptz, $2::timestamptz + make_interval(mins => $3))`,
      [doctorId, slot!.start, duration, id],
    );
    if (clash) throw conflict("แพทย์มีนัดหมายอื่นในช่วงเวลานี้แล้ว");
  }
  const row = await queryOne(
    `UPDATE appointments SET status = 'confirmed', appointment_at = $2, doctor_id = $3, duration_min = $4, type = $5
      WHERE appointment_id = $1 AND status = 'pending' RETURNING *`,
    [id, slot!.start, doctorId, duration, type],
  );
  if (!row) throw conflict("คำขอนี้ได้รับการตอบไปแล้ว");
  if (slot!.moved) await appointmentChangedByClinic(id, "rescheduled", { from: cur.appointment_at });
  else await appointmentChangedByClinic(id, "confirmed");
  return { ...row, rescheduled: slot!.moved };
});
