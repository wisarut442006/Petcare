import { route } from "@/lib/api";
import { deleteOwnerPetPhoto, ownerPetPhoto, setOwnerPetPhoto } from "@/lib/services/ownerPets";
import { photoHeaders, processPetPhoto } from "@/lib/services/petPhoto";

type P = { key: string };

// The pet owner's own profile photo of a pet record (p<pet_id> | h<home_pet_id>): stored with the
// owner's account (owner_pet_photos, migration 016), never with a clinic, and never shown to one.

/** GET /api/portal/pets/:key/photo?v=<photo_version> — pet owner: the photo */
export const GET = route<P>(
  ["OWNER"],
  async ({ user, params }) => {
    const row = await ownerPetPhoto(user.userId, params.key);
    return new Response(new Uint8Array(row.data), { headers: photoHeaders(row.mime) });
  },
  { noClinic: true },
);

/** PUT /api/portal/pets/:key/photo — pet owner: set / replace (multipart: file = JPG, PNG or WebP) → { photo_key, photo_version } */
export const PUT = route<P>(
  ["OWNER"],
  async ({ req, user, params }) => setOwnerPetPhoto(user.userId, params.key, await processPetPhoto(req)),
  { noClinic: true },
);

/** DELETE /api/portal/pets/:key/photo — pet owner: remove the photo */
export const DELETE = route<P>(["OWNER"], async ({ user, params }) => deleteOwnerPetPhoto(user.userId, params.key), { noClinic: true });
