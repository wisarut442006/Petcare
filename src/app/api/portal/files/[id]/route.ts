import { notFound, optNum, reqInt, route } from "@/lib/api";
import { ownerFile, ownerLink } from "@/lib/services/ownerRecords";
import { storage, streamOf } from "@/lib/storage";

/** GET /api/portal/files/:id?clinic_id=&variant=thumb — pet owner: bytes of a shared image (own pets only) */
export const GET = route<{ id: string }>(
  ["OWNER"],
  async ({ user, params, url }) => {
    const link = await ownerLink(user.userId, optNum(url.searchParams.get("clinic_id")) ?? user.clinicId);
    const f = await ownerFile(link, reqInt(params.id, "file_id"));
    if (!f) throw notFound("ไม่พบไฟล์");
    const thumb = url.searchParams.get("variant") === "thumb" && f.thumb_key;
    const data = await storage().get(thumb ? f.thumb_key! : f.storage_key);
    if (!data) throw notFound("ไม่พบไฟล์ในที่จัดเก็บ");
    const name = f.original_name ?? `medical-${f.file_id}`;
    return new Response(streamOf(data), {
      headers: {
        "Content-Type": thumb ? "image/webp" : f.mime,
        "Content-Disposition": `${f.mime === "application/dicom" ? "attachment" : "inline"}; filename*=UTF-8''${encodeURIComponent(name)}`,
        "Cache-Control": "private, max-age=3600",
        "X-Content-Type-Options": "nosniff",
      },
    });
  },
  { noClinic: true },
);
