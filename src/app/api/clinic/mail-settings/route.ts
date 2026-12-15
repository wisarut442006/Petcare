import { badRequest, body, optStr, reqEmail, route } from "@/lib/api";
import { queryOne } from "@/lib/db";
import { type ClinicMailSettings, mailProvider, senderAddress } from "@/lib/services/mail";

const COLS = "mail_sender_name, mail_reply_to, mail_receipts, mail_appointment_reminders, mail_vaccine_reminders, vaccine_remind_days";

/** The system-wide sending service (set by the system owner in the server environment, not per clinic). */
function service() {
  const provider = mailProvider();
  return { provider, configured: provider !== null, from_email: senderAddress().email };
}

// GET /api/clinic/mail-settings — manager: the clinic's e-mail settings + whether e-mail can be sent at all
export const GET = route(["MANAGER"], async () => {
  const s = await queryOne<ClinicMailSettings & { name: string }>(`SELECT name, ${COLS} FROM clinics`);
  return { settings: s, service: service() };
});

/**
 * PATCH /api/clinic/mail-settings — manager. Any of:
 * { mail_sender_name, mail_reply_to, mail_receipts, mail_appointment_reminders, mail_vaccine_reminders, vaccine_remind_days }
 */
export const PATCH = route(["MANAGER"], async ({ req }) => {
  const b = await body(req);
  const sets: string[] = [];
  const vals: unknown[] = [];
  const put = (col: string, v: unknown) => {
    vals.push(v);
    sets.push(`${col} = $${vals.length}`);
  };
  if (b.mail_sender_name !== undefined) put("mail_sender_name", optStr(b.mail_sender_name)?.replace(/["<>]/g, "").slice(0, 100) || null);
  if (b.mail_reply_to !== undefined) put("mail_reply_to", optStr(b.mail_reply_to) ? reqEmail(b.mail_reply_to) : null);
  for (const k of ["mail_receipts", "mail_appointment_reminders", "mail_vaccine_reminders"] as const) {
    if (b[k] === undefined) continue;
    if (typeof b[k] !== "boolean") throw badRequest(`${k} ต้องเป็น true/false`);
    put(k, b[k]);
  }
  if (b.vaccine_remind_days !== undefined) {
    const d = Number(b.vaccine_remind_days);
    if (!Number.isInteger(d) || d < 1 || d > 60) throw badRequest("เตือนวัคซีนล่วงหน้าได้ 1–60 วัน");
    put("vaccine_remind_days", d);
  }
  if (!sets.length) throw badRequest("ไม่มีข้อมูลที่จะบันทึก");
  const s = await queryOne<ClinicMailSettings & { name: string }>(`UPDATE clinics SET ${sets.join(", ")} RETURNING name, ${COLS}`, vals);
  return { settings: s, service: service() };
});
