import { notFound, reqInt, route } from "@/lib/api";
import { readableReferral } from "@/lib/services/referrals";
import { storage, streamOf } from "@/lib/storage";

/**
 * GET /api/referrals/:id/files/:n?variant=thumb — an image that is part of the referral snapshot.
 * Same readers as the referral; the stored object is shared, never copied.
 */
export const GET = route<{ id: string; n: string }>(
  "any",
  async ({ user, params, url }) => {
    const r = await readableReferral(reqInt(params.id, "referral_id"), user);
    const f = r.snapshot.files.find((x) => x.n === reqInt(params.n, "n"));
    if (!f?.storage_key) throw notFound("ไม่พบไฟล์");
    const thumb = url.searchParams.get("variant") === "thumb" && f.thumb_key;
    const data = await storage().get(thumb ? f.thumb_key! : f.storage_key);
    if (!data) throw notFound("ไม่พบไฟล์ในที่จัดเก็บ");
    return new Response(streamOf(data), {
      headers: {
        "Content-Type": thumb ? "image/webp" : f.mime,
        "Content-Disposition": f.mime === "application/dicom" ? "attachment" : "inline",
        "Cache-Control": "private, max-age=3600",
        "X-Content-Type-Options": "nosniff",
      },
    });
  },
  { noClinic: true },
);
