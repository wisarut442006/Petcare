import { route } from "@/lib/api";
import { listExternalVaccinations } from "@/lib/services/externalClinics";
import { combinedRecords } from "@/lib/services/ownerRecords";

/**
 * GET /api/portal/records — pet owner: medical history of their pets at EVERY linked clinic
 * (treatments, prescriptions, vaccines, images the clinic shared). No billing, no internal notes.
 * `external_vaccinations`: vaccines at outside clinics the owner recorded themselves.
 */
export const GET = route(
  ["OWNER"],
  async ({ user }) => {
    const [clinics, external_vaccinations] = await Promise.all([combinedRecords(user.userId), listExternalVaccinations(user.userId)]);
    return { clinics, external_vaccinations };
  },
  { noClinic: true },
);
