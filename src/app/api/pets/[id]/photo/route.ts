import { notFound, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { STAFF } from "@/lib/roles";
import { photoHeaders, processPetPhoto } from "@/lib/services/petPhoto";
import { assertPetAccess } from "@/lib/services/pets";

type P = { id: string };

// The clinic's own photo of a patient — staff only. Pet owners keep their own photo, which no clinic
// sees, under /api/portal/pets/:key/photo (owner_pet_photos, migration 016); this one is never shown to them.

// GET /api/pets/:id/photo?v=<photo_version> — staff: the pet's photo at this clinic
export const GET = route<P>(STAFF, async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  const row = await queryOne<{ mime: string; data: Buffer }>(`SELECT mime, data FROM pet_photos WHERE pet_id = $1`, [id]);
  if (!row) throw notFound("ยังไม่มีรูป");
  return new Response(new Uint8Array(row.data), { headers: photoHeaders(row.mime) });
});

// PUT /api/pets/:id/photo — staff: upload / replace (multipart: file = JPG, PNG or WebP)
export const PUT = route<P>(STAFF, async ({ req, user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  const data = await processPetPhoto(req);
  const row = await queryOne<{ updated_at: string }>(
    `INSERT INTO pet_photos (pet_id, mime, data, updated_by) VALUES ($1, 'image/webp', $2, $3)
     ON CONFLICT (pet_id) DO UPDATE SET mime = EXCLUDED.mime, data = EXCLUDED.data, updated_by = EXCLUDED.updated_by, updated_at = now()
     RETURNING updated_at`,
    [id, data, user.userId],
  );
  return { photo_version: Math.floor(new Date(row!.updated_at).getTime()) };
});

// DELETE /api/pets/:id/photo — staff: remove the photo (the species emoji is shown again)
export const DELETE = route<P>(STAFF, async ({ user, params }) => {
  const id = reqInt(params.id, "pet_id");
  await assertPetAccess(user, id);
  await queryOne(`DELETE FROM pet_photos WHERE pet_id = $1 RETURNING pet_id`, [id]);
  return { ok: true };
});
