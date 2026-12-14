import { body, notFound, optStr, reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { linkAtCounter } from "@/lib/services/ownerAccounts";

type P = { id: string };

// POST /api/owners/:id/account { email? , phone? } — counter confirmation: link this clinic's owner
// record to the app account the owner signed up with (they tell staff their e-mail or phone).
export const POST = route<P>(["RECEPTIONIST", "MANAGER"], async ({ req, params }) => {
  const b = await body(req);
  return linkAtCounter(reqInt(params.id, "owner_id"), { email: optStr(b.email)?.toLowerCase() ?? null, phone: optStr(b.phone) });
});

// DELETE /api/owners/:id/account — unlink (the owner no longer sees this clinic in the app)
export const DELETE = route<P>(["RECEPTIONIST", "MANAGER"], async ({ params }) => {
  const row = await queryOne(`UPDATE owners SET user_id = NULL WHERE owner_id = $1 RETURNING owner_id`, [reqInt(params.id, "owner_id")]);
  if (!row) throw notFound();
  return { ok: true };
});
