import { notFound, route } from "@/lib/api";
import { query, queryOne, runOutsideClinic } from "@/lib/db";
import { photoHeaders, processPetPhoto } from "@/lib/services/petPhoto";

// The pet owner's own profile photo (user_avatars, migration 017): kept with the account only and
// never shown to a clinic. Deleted with the account.

/** GET /api/portal/avatar?v=<avatar_version> — pet owner: the photo */
export const GET = route(
  ["OWNER"],
  async ({ user }) => {
    const row = await runOutsideClinic(() =>
      queryOne<{ mime: string; data: Buffer }>(`SELECT mime, data FROM user_avatars WHERE user_id = $1`, [user.userId]),
    );
    if (!row) throw notFound("ยังไม่มีรูป");
    return new Response(new Uint8Array(row.data), { headers: photoHeaders(row.mime) });
  },
  { noClinic: true },
);

/** PUT /api/portal/avatar — pet owner: set / replace (multipart: file = JPG, PNG or WebP) → { avatar_version } */
export const PUT = route(
  ["OWNER"],
  async ({ req, user }) => {
    const data = await processPetPhoto(req);
    const row = await runOutsideClinic(() =>
      queryOne<{ updated_at: string }>(
        `INSERT INTO user_avatars (user_id, mime, data) VALUES ($1, 'image/webp', $2)
         ON CONFLICT (user_id) DO UPDATE SET mime = EXCLUDED.mime, data = EXCLUDED.data, updated_at = now()
         RETURNING updated_at`,
        [user.userId, data],
      ),
    );
    return { avatar_version: String(new Date(row!.updated_at).getTime()) };
  },
  { noClinic: true },
);

/** DELETE /api/portal/avatar — pet owner: remove the photo */
export const DELETE = route(
  ["OWNER"],
  async ({ user }) => {
    await runOutsideClinic(() => query(`DELETE FROM user_avatars WHERE user_id = $1`, [user.userId]));
    return { ok: true };
  },
  { noClinic: true },
);
