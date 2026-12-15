import { ApiError, body, reqEmail, route } from "@/lib/api";
import { queryOne, runOutsideClinic } from "@/lib/db";
import { appUrl, type ClinicMailSettings, mailProvider, sendOwnerMail } from "@/lib/services/mail";

/**
 * POST /api/clinic/mail-settings/test { to? } — manager: send a sample e-mail with the clinic's
 * current settings (default: to the manager's own address). → { to, sent, provider }
 */
export const POST = route(["MANAGER"], async ({ req, user }) => {
  const b = await body(req).catch(() => ({}) as Record<string, unknown>);
  const me = await runOutsideClinic(() => queryOne<{ email: string }>(`SELECT email FROM users WHERE user_id = $1`, [user.userId]));
  const to = b.to ? reqEmail(b.to) : me?.email;
  if (!to) throw new ApiError(400, "ไม่พบอีเมลปลายทาง");
  const c = await queryOne<ClinicMailSettings & { name: string; phone: string | null }>(
    `SELECT name, phone, mail_sender_name, mail_reply_to, mail_receipts, mail_appointment_reminders, mail_vaccine_reminders, vaccine_remind_days FROM clinics`,
  );
  const on = (x: boolean | undefined) => (x ? "เปิด" : "ปิด");
  try {
    const sent = await sendOwnerMail({
      to,
      clinicName: c?.name ?? "",
      senderName: c?.mail_sender_name,
      replyTo: c?.mail_reply_to,
      subject: "อีเมลทดสอบ",
      heading: "อีเมลทดสอบจากระบบคลินิก",
      lines: ["ถ้าคุณได้รับอีเมลฉบับนี้ แปลว่าระบบส่งอีเมลถึงเจ้าของสัตว์ได้แล้ว เจ้าของจะเห็นชื่อผู้ส่งและหน้าตาอีเมลแบบนี้"],
      facts: [
        ["ชื่อผู้ส่ง", c?.mail_sender_name || c?.name || "-"],
        ["ตอบกลับไปที่", c?.mail_reply_to || "ไม่ได้ตั้ง (no-reply)"],
        ["ส่งใบเสร็จอัตโนมัติ", on(c?.mail_receipts)],
        ["อีเมลเรื่องนัดหมาย", on(c?.mail_appointment_reminders)],
        ["เตือนวัคซีน", `${on(c?.mail_vaccine_reminders)} · ล่วงหน้า ${c?.vaccine_remind_days ?? 7} วัน`],
      ],
      action: appUrl("/portal") ? { label: "ตัวอย่างปุ่มเข้าพอร์ทัลเจ้าของ", url: appUrl("/portal")! } : null,
      footer: c?.phone ? `ติดต่อคลินิก โทร ${c.phone}` : null,
    });
    return { to, sent, provider: mailProvider() };
  } catch (e) {
    console.error("[mail] test failed", e);
    throw new ApiError(502, `ส่งไม่สำเร็จ: ${(e as Error).message.slice(0, 200)}`);
  }
});
