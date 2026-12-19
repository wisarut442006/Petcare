import "server-only";
import sharp from "sharp";
import { badRequest } from "../api";

const MAX_BYTES = 10 * 1024 * 1024;

/**
 * Reads the uploaded profile photo (multipart: file = JPG, PNG, WebP or HEIF) and returns it as a
 * square 640 px WebP: rotated by EXIF, then stripped of metadata (no GPS from phone photos).
 * Shared by the clinic's photo (pet_photos) and the owner's own (owner_pet_photos).
 */
export async function processPetPhoto(req: Request): Promise<Buffer> {
  let form: FormData;
  try {
    form = await req.formData();
  } catch {
    throw badRequest("ต้องส่งเป็น multipart/form-data");
  }
  const file = form.get("file");
  if (!(file instanceof File) || !file.size) throw badRequest("กรุณาเลือกรูป");
  if (file.size > MAX_BYTES) throw badRequest("รูปต้องมีขนาดไม่เกิน 10 MB");
  try {
    const img = sharp(Buffer.from(await file.arrayBuffer()), { failOn: "error" });
    const meta = await img.metadata();
    if (!meta.format || !["jpeg", "png", "webp", "heif"].includes(meta.format)) throw new Error("format");
    // square crop for the round avatar
    return await img.rotate().resize({ width: 640, height: 640, fit: "cover", position: "attention" }).webp({ quality: 85 }).toBuffer();
  } catch {
    throw badRequest("รองรับเฉพาะรูป JPG, PNG หรือ WebP");
  }
}

/** Response headers for a private profile photo. */
export const photoHeaders = (mime: string) => ({
  "Content-Type": mime,
  "Cache-Control": "private, max-age=86400",
  "X-Content-Type-Options": "nosniff",
});
