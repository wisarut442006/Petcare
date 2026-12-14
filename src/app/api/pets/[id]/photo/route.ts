import sharp from "sharp";
import { badRequest, notFound, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { assertPetAccess } from "@/lib/services/pets";

type P = { id: string };
const MAX_BYTES = 10 * 1024 * 1024;

// GET /api/pets/:id/photo?v=<photo_version> — the pet's profile photo (owner of the pet or clinic staff)
export const GET = route<P>("any", async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  const row = await queryOne<{ mime: string; data: Buffer }>(`SELECT mime, data FROM pet_photos WHERE pet_id = $1`, [id]);
  if (!row) throw notFound("ยังไม่มีรูป");
  return new Response(new Uint8Array(row.data), {
    headers: { "Content-Type": row.mime, "Cache-Control": "private, max-age=86400", "X-Content-Type-Options": "nosniff" },
  });
});

// PUT /api/pets/:id/photo — owner of the pet or staff: upload / replace (multipart: file = JPG, PNG or WebP)
export const PUT = route<P>("any", async ({ req, user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  let form: FormData;
  try {
    form = await req.formData();
  } catch {
    throw badRequest("ต้องส่งเป็น multipart/form-data");
  }
  const file = form.get("file");
  if (!(file instanceof File) || !file.size) throw badRequest("กรุณาเลือกรูป");
  if (file.size > MAX_BYTES) throw badRequest("รูปต้องมีขนาดไม่เกิน 10 MB");
  let data: Buffer;
  try {
    const img = sharp(Buffer.from(await file.arrayBuffer()), { failOn: "error" });
    const meta = await img.metadata();
    if (!meta.format || !["jpeg", "png", "webp", "heif"].includes(meta.format)) throw new Error("format");
    // square crop for the round avatar; rotate by EXIF, then strip metadata (no GPS from phone photos)
    data = await img.rotate().resize({ width: 640, height: 640, fit: "cover", position: "attention" }).webp({ quality: 85 }).toBuffer();
  } catch {
    throw badRequest("รองรับเฉพาะรูป JPG, PNG หรือ WebP");
  }
  const row = await queryOne<{ updated_at: string }>(
    `INSERT INTO pet_photos (pet_id, mime, data, updated_by) VALUES ($1, 'image/webp', $2, $3)
     ON CONFLICT (pet_id) DO UPDATE SET mime = EXCLUDED.mime, data = EXCLUDED.data, updated_by = EXCLUDED.updated_by, updated_at = now()
     RETURNING updated_at`,
    [id, data, user.userId],
  );
  return { photo_version: Math.floor(new Date(row!.updated_at).getTime()) };
});

// DELETE /api/pets/:id/photo — owner of the pet or staff: remove the photo (the species emoji is shown again)
export const DELETE = route<P>("any", async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  await queryOne(`DELETE FROM pet_photos WHERE pet_id = $1 RETURNING pet_id`, [id]);
  return { ok: true };
});
