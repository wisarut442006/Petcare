import { body, route } from "@/lib/api";
import { createExternalAppointment, listExternalAppointments, parseExternal } from "@/lib/services/externalClinics";

/** GET /api/portal/external-appointments — pet owner: their own outside-clinic appointments */
export const GET = route(["OWNER"], async ({ user }) => listExternalAppointments(user.userId), { noClinic: true });

/**
 * POST /api/portal/external-appointments — pet owner: record an appointment at a clinic outside the system
 * { clinic_name*, clinic_phone?, clinic_hn?, pet_name*, species?, appointment_date* (YYYY-MM-DD), appointment_time? (HH:mm),
 *   type* (checkup|vaccine|followup|surgery|grooming), vaccines?: string[] (type vaccine), note?, slip_id? }
 * Kept with the owner's account only: no clinic in the system sees it.
 */
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => createExternalAppointment(user.userId, parseExternal(await body(req))),
  { noClinic: true, status: 201 },
);
