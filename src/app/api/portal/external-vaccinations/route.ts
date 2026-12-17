import { body, route } from "@/lib/api";
import { createExternalVaccination, listExternalVaccinations } from "@/lib/services/externalClinics";

/** GET /api/portal/external-vaccinations — pet owner: vaccines given at outside clinics (recorded by the owner) */
export const GET = route(["OWNER"], async ({ user }) => listExternalVaccinations(user.userId), { noClinic: true });

/** POST /api/portal/external-vaccinations { clinic_name*, pet_name*, species?, vaccine_name*, vaccinated_at*, next_due_date?, note? } */
export const POST = route(["OWNER"], async ({ req, user }) => createExternalVaccination(user.userId, await body(req)), { noClinic: true, status: 201 });
