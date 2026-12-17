import { ApiError, body, notFound, optNum, optStr, reqInt, route } from "@/lib/api";
import { queryOne, runAsClinic } from "@/lib/db";
import { appointmentChangedByOwner } from "@/lib/services/ownerNotify";
import { ownerLink } from "@/lib/services/ownerRecords";

/**
 * POST /api/portal/appointments/:id/cancel { reason?, clinic_id? } — pet owner: cancel their own upcoming
 * appointment (pending or confirmed, not yet started). The clinic is notified.
 * clinic_id: any clinic the account is linked to (the combined list shows them all); default the one being looked at.
 */
export const POST = route<{ id: string }>(
  ["OWNER"],
  async ({ req, user, params }) => {
    const id = reqInt(params.id, "appointment_id");
    const b = await body(req).catch(() => ({}) as Record<string, unknown>);
    const reason = optStr(b.reason)?.slice(0, 300) ?? null;
    const link = await ownerLink(user.userId, optNum(b.clinic_id) ?? user.clinicId);
    return runAsClinic(link.clinic_id, async () => {
      const a = await queryOne<{ status: string; future: boolean }>(
        `SELECT a.status, a.appointment_at > now() AS future FROM appointments a JOIN pets p ON p.pet_id = a.pet_id
          WHERE a.appointment_id = $1 AND p.owner_id = $2`,
        [id, link.owner_id],
      );
      if (!a) throw notFound("ไม่พบนัดหมาย");
      if (!["pending", "confirmed"].includes(a.status) || !a.future) throw new ApiError(409, "นัดนี้ยกเลิกในแอปไม่ได้แล้ว — กรุณาโทรแจ้งคลินิก");
      const row = await queryOne(
        `UPDATE appointments SET status = 'cancelled', cancel_reason = $2 WHERE appointment_id = $1 AND status IN ('pending','confirmed') RETURNING *`,
        [id, reason],
      );
      if (!row) throw new ApiError(409, "นัดนี้ถูกเปลี่ยนสถานะไปแล้ว");
      await appointmentChangedByOwner(id, "cancelled", reason);
      return row;
    });
  },
  { noClinic: true },
);
