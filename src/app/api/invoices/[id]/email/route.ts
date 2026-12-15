import { body, reqEmail, reqInt, route } from "@/lib/api";
import { emailInvoice } from "@/lib/services/invoiceMail";

/**
 * POST /api/invoices/:id/email { to? } — reception / manager: e-mail the receipt (paid) or invoice
 * (pending) PDF to the owner (default address: owner record, else the owner's app account).
 * → { to, sent, emailed_at } — sent = false when SMTP is not configured (development: logged only).
 */
export const POST = route<{ id: string }>(["RECEPTIONIST", "MANAGER"], async ({ req, params }) => {
  const b = await body(req).catch(() => ({}) as Record<string, unknown>);
  const to = b.to == null || b.to === "" ? null : reqEmail(b.to);
  return emailInvoice(reqInt(params.id, "invoice_id"), to);
});
