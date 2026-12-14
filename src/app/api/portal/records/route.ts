import { route } from "@/lib/api";
import { combinedRecords } from "@/lib/services/ownerRecords";

/**
 * GET /api/portal/records — pet owner: medical history of their pets at EVERY linked clinic
 * (treatments, prescriptions, vaccines, images the clinic shared). No billing, no internal notes.
 */
export const GET = route(["OWNER"], async ({ user }) => ({ clinics: await combinedRecords(user.userId) }), { noClinic: true });
