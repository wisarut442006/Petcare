import { reqInt, route } from "@/lib/api";
import { deleteExternalVaccination } from "@/lib/services/externalClinics";

/** DELETE /api/portal/external-vaccinations/:id — pet owner: remove one of their outside-clinic vaccine records */
export const DELETE = route<{ id: string }>(["OWNER"], async ({ user, params }) => deleteExternalVaccination(user.userId, reqInt(params.id, "ext_vacc_id")), { noClinic: true });
