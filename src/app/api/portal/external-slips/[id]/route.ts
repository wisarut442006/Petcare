import { notFound, reqInt, route } from "@/lib/api";
import { getSlip } from "@/lib/services/externalClinics";

/** GET /api/portal/external-slips/:id — pet owner: the slip photo (own only) */
export const GET = route<{ id: string }>(
  ["OWNER"],
  async ({ user, params }) => {
    const s = await getSlip(user.userId, reqInt(params.id, "slip_id"));
    if (!s) throw notFound("ไม่พบรูปใบนัด");
    return new Response(new Uint8Array(s.data), {
      headers: { "Content-Type": s.mime, "Cache-Control": "private, max-age=86400", "X-Content-Type-Options": "nosniff" },
    });
  },
  { noClinic: true },
);
