import { notFound, publicRoute, reqInt } from "@/lib/api";
import { queryOne } from "@/lib/db";

// GET /api/clinics/:id/logo — Public: a clinic's logo image (a logo is not private; used by
// <img> on sign-in pages, the staff app and the owner portal). ?v=<logo_version> busts the cache.
export const GET = publicRoute<{ id: string }>(async ({ params }) => {
  const id = reqInt(params.id, "clinic_id");
  const row = await queryOne<{ mime: string; data: Buffer }>(
    `SELECT l.mime, l.data FROM clinic_logos l JOIN clinics c ON c.clinic_id = l.clinic_id WHERE l.clinic_id = $1 AND c.status <> 'suspended'`,
    [id],
  );
  if (!row) throw notFound("ไม่มีโลโก้");
  return new Response(new Uint8Array(row.data), {
    headers: { "Content-Type": row.mime, "Cache-Control": "public, max-age=86400", "X-Content-Type-Options": "nosniff" },
  });
});
