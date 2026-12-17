import { reqInt, route } from "@/lib/api";
import { scanSlip } from "@/lib/services/slipScan";

/**
 * POST /api/portal/external-slips/:id/scan — pet owner: read an uploaded slip photo with AI and get draft
 * appointments back (one per slip in the photo) to check in the form. Saves nothing.
 * 503 when the scan is not set up (no ANTHROPIC_API_KEY / GEMINI_API_KEY); 429 when every model is busy.
 * The photo is sent to the chosen provider (Anthropic or Google) to be read.
 * → { slips: [{ clinic_name, clinic_phone, clinic_hn, pet_name, species, appointment_date, date_text,
 *              appointment_time, type, vaccines, marked_services, note, uncertain: string[] }] }
 */
// Up to 3 Gemini models × 45 s each when they are busy, or one 90 s Claude call.
export const maxDuration = 150;

export const POST = route<{ id: string }>(["OWNER"], async ({ user, params }) => scanSlip(user.userId, reqInt(params.id, "slip_id")), { noClinic: true });
