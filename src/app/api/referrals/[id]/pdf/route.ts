import { reqInt, route } from "@/lib/api";
import { referralPdf } from "@/lib/services/referralPdf";
import { formatCode, readableReferral } from "@/lib/services/referrals";

/** GET /api/referrals/:id/pdf — the referral document (source clinic, receiving clinic, or the owner) */
export const GET = route<{ id: string }>(
  "any",
  async ({ user, params }) => {
    const r = await readableReferral(reqInt(params.id, "referral_id"), user);
    const pdf = await referralPdf(r);
    return new Response(new Uint8Array(pdf), {
      headers: {
        "Content-Type": "application/pdf",
        "Content-Disposition": `inline; filename="referral-${formatCode(r.code)}.pdf"`,
        "Cache-Control": "private, no-store",
      },
    });
  },
  { noClinic: true },
);
