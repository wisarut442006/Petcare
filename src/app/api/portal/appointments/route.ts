import { route } from "@/lib/api";
import { unifiedAppointments } from "@/lib/services/externalClinics";

/**
 * GET /api/portal/appointments — pet owner: every appointment in one list, each labelled with its
 * clinic: the clinics in the system the account is linked to (source "clinic") and the outside
 * clinics the owner recorded themselves (source "external"). Also names to suggest in the form.
 * → { clinics, items, suggest: { clinics, pets }, scan_available }
 */
export const GET = route(["OWNER"], async ({ user }) => unifiedAppointments(user.userId), { noClinic: true });
