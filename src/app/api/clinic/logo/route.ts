import sharp from "sharp";
import { badRequest, route } from "@/lib/api";
import { queryOne } from "@/lib/db";

const MAX_BYTES = 5 * 1024 * 1024;

// PUT /api/clinic/logo — Manager: upload / replace the clinic logo (multipart: file = JPG, PNG or WebP).
// Allowed before activation, so it can be set right after clinic sign-up.
export const PUT = route(
  ["MANAGER"],
  async ({ req }) => {
    let form: FormData;
    try {
      form = await req.formData();
    } catch {
      throw badRequest("ต้องส่งเป็น multipart/form-data");
    }
    const file = form.get("file");
    if (!(file instanceof File) || !file.size) throw badRequest("กรุณาเลือกไฟล์โลโก้");
    if (file.size > MAX_BYTES) throw badRequest("ไฟล์โลโก้ต้องมีขนาดไม่เกิน 5 MB");
    let data: Buffer;
    try {
      const img = sharp(Buffer.from(await file.arrayBuffer()), { failOn: "error" });
      const meta = await img.metadata();
      if (!meta.format || !["jpeg", "png", "webp"].includes(meta.format)) throw new Error("format");
      // square-ish mark for a 36–56 px slot: keep transparency, strip metadata
      data = await img.rotate().resize({ width: 512, height: 512, fit: "inside", withoutEnlargement: true }).webp({ quality: 90 }).toBuffer();
    } catch {
      throw badRequest("รองรับเฉพาะรูป JPG, PNG หรือ WebP");
    }
    const row = await queryOne<{ updated_at: string }>(
      `INSERT INTO clinic_logos (mime, data) VALUES ('image/webp', $1)
       ON CONFLICT (clinic_id) DO UPDATE SET mime = EXCLUDED.mime, data = EXCLUDED.data, updated_at = now()
       RETURNING updated_at`,
      [data],
    );
    return { logo_version: new Date(row!.updated_at).getTime() };
  },
  { inactiveClinic: true },
);

// DELETE /api/clinic/logo — Manager: remove the logo (the Pawbean logo is shown again)
export const DELETE = route(["MANAGER"], async () => {
  await queryOne(`DELETE FROM clinic_logos RETURNING clinic_id`);
  return { ok: true };
}, { inactiveClinic: true });
