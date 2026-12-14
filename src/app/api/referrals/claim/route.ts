import { body, route } from "@/lib/api";
import { claimByCode } from "@/lib/services/referrals";

/**
 * POST /api/referrals/claim { code } — staff of the receiving clinic: enter the code from the PDF / app
 * (or paste the QR link). Single claim; rate-limited against guessing. Then accept or reject.
 */
export const POST = route(["RECEPTIONIST", "VET", "NURSE", "MANAGER"], async ({ req, user }) => {
  const b = await body(req);
  return claimByCode(b.code, user.clinicId!, user.userId);
});
