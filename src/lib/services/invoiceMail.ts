import "server-only";
import { ApiError } from "../api";
import { queryOne } from "../db";
import { INVOICE_DETAIL_SQL } from "./billing";
import { buildInvoicePdf, type ClinicHeader } from "./invoicePdf";
import type { InvoiceDetail } from "./invoices";
import { appUrl, type ClinicMailSettings, sendOwnerMail } from "./mail";

// E-mail the receipt (paid) / invoice (pending) PDF to the pet owner. Runs inside the bill's clinic.

const baht = (n: number) => n.toLocaleString("th-TH", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const thDate = (d: string | Date) => new Date(d).toLocaleString("th-TH", { timeZone: "Asia/Bangkok", dateStyle: "medium", timeStyle: "short" });

/** Whether the clinic sends receipts automatically when a bill is paid (Settings → อีเมลแจ้งเตือน). */
export async function autoReceiptsOn() {
  const c = await queryOne<{ mail_receipts: boolean }>(`SELECT mail_receipts FROM clinics`);
  return c?.mail_receipts ?? true;
}

/** Owner's e-mail for a bill: the one on the clinic's owner record, else the owner's app account. */
export async function receiptAddress(invoiceId: number) {
  const r = await queryOne<{ email: string | null }>(
    `SELECT COALESCE(NULLIF(trim(o.email), ''), (SELECT u.email FROM users u WHERE u.user_id = o.user_id)) AS email
       FROM invoices i JOIN owners o ON o.owner_id = i.owner_id WHERE i.invoice_id = $1`,
    [invoiceId],
  );
  return r?.email ?? null;
}

/**
 * Sends the bill's PDF to `to` (default: receiptAddress) and records emailed_at / emailed_to.
 * Returns { to, sent } — sent = false when SMTP is not configured (development: logged only).
 */
export async function emailInvoice(invoiceId: number, to?: string | null) {
  const inv = await queryOne<InvoiceDetail & { owner_user_id: number | null }>(
    `${INVOICE_DETAIL_SQL.replace("u.full_name AS received_by_name,", "u.full_name AS received_by_name, o.user_id AS owner_user_id,")} WHERE i.invoice_id = $1`,
    [invoiceId],
  );
  if (!inv) throw new ApiError(404, "ไม่พบใบแจ้งหนี้");
  if (inv.status === "void") throw new ApiError(409, "บิลนี้ถูกยกเลิกแล้ว");
  const address = to ?? (await receiptAddress(invoiceId));
  if (!address) throw new ApiError(400, "เจ้าของยังไม่มีอีเมล — เพิ่มอีเมลในทะเบียนเจ้าของ หรือระบุอีเมลปลายทาง");

  const clinic = await queryOne<NonNullable<ClinicHeader> & Pick<ClinicMailSettings, "mail_sender_name" | "mail_reply_to">>(
    `SELECT name, address, phone, tax_id, mail_sender_name, mail_reply_to FROM clinics`,
  );
  const pdf = await buildInvoicePdf(inv, clinic);
  const paid = inv.status === "paid";
  const doc = paid ? "ใบเสร็จรับเงิน" : "ใบแจ้งค่าบริการ";
  const bills = inv.owner_user_id ? appUrl("/portal/bills") : null;
  const sent = await sendOwnerMail({
    to: address,
    clinicName: clinic?.name ?? "",
    senderName: clinic?.mail_sender_name,
    replyTo: clinic?.mail_reply_to,
    subject: `${doc} ${inv.invoice_no}`,
    heading: `${doc} ${inv.invoice_no}`,
    lines: [
      `เรียน คุณ${inv.owner_name}`,
      paid
        ? `ขอบคุณที่ใช้บริการ${inv.pet_names.length ? `สำหรับ ${inv.pet_names.join(", ")}` : ""} แนบใบเสร็จรับเงินมากับอีเมลฉบับนี้`
        : `แนบใบแจ้งค่าบริการ${inv.pet_names.length ? `สำหรับ ${inv.pet_names.join(", ")}` : ""} มากับอีเมลฉบับนี้`,
    ],
    facts: [
      ["เลขที่", inv.invoice_no],
      ["วันที่", thDate(inv.paid_at ?? inv.created_at)],
      ["ยอดสุทธิ", `${baht(Number(inv.total))} บาท`],
      ...(paid ? [["สถานะ", "ชำระแล้ว"] as [string, string]] : []),
    ],
    action: bills ? { label: "ดูบิลทั้งหมด", url: bills } : null,
    footer: clinic?.phone ? `สอบถามได้ที่ โทร ${clinic.phone}` : null,
    attachments: [{ filename: `${inv.invoice_no}.pdf`, content: pdf, contentType: "application/pdf" }],
  });
  const row = await queryOne<{ emailed_at: string }>(
    `UPDATE invoices SET emailed_at = now(), emailed_to = $2 WHERE invoice_id = $1 RETURNING emailed_at`,
    [invoiceId, address],
  );
  return { to: address, sent, emailed_at: row?.emailed_at ?? null };
}
