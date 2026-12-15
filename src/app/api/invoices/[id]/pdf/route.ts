import { reqInt, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { buildInvoicePdf, type ClinicHeader } from "@/lib/services/invoicePdf";
import { getInvoiceFor } from "@/lib/services/invoices";

// GET /api/invoices/:id/pdf — download the receipt (paid) / invoice (pending) as PDF
export const GET = route<{ id: string }>(["RECEPTIONIST", "MANAGER", "OWNER"], async ({ user, params }) => {
  const inv = await getInvoiceFor(user, reqInt(params.id, "invoice_id"));
  // the bill's clinic (Row-Level Security: the only row visible in this request)
  const clinic = await queryOne<NonNullable<ClinicHeader>>(`SELECT name, address, phone, tax_id FROM clinics`);
  const pdf = await buildInvoicePdf(inv, clinic);
  return new Response(new Uint8Array(pdf), {
    headers: {
      "Content-Type": "application/pdf",
      "Content-Disposition": `inline; filename="${inv.invoice_no}.pdf"`,
      "Cache-Control": "private, no-store",
    },
  });
});
