import { publicRoute } from "@/lib/api";
import { verifyPublic } from "@/lib/services/referrals";

/**
 * GET /api/referrals/verify/:code — public (QR on the PDF): is this a genuine referral?
 * Shows only the issuing clinic, pet name, dates, status and the document fingerprint.
 */
export const GET = publicRoute<{ code: string }>(async ({ params }) => verifyPublic(params.code));
