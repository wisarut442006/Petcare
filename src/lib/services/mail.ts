import "server-only";
import nodemailer, { type Transporter } from "nodemailer";
import type { OtpPurpose } from "./otp";
import { OTP_RESEND_SEC, OTP_TTL_SEC } from "./otp";

const CLINIC = process.env.CLINIC_NAME || "Pawbean";

// ---------------------------------------------------------------------
// Sending service — set once for the whole system in the server environment (first one set wins):
//   RESEND_API_KEY  → Resend HTTP API      BREVO_API_KEY → Brevo HTTP API
//   SMTP_HOST (+ SMTP_PORT, SMTP_USER, SMTP_PASS) → any SMTP server (Gmail App Password, Brevo SMTP …)
// MAIL_FROM is the sender address ("Name <no-reply@your-domain>"); API providers need a verified domain.
// Replies go to the mail's own reply-to (a clinic's setting), else MAIL_REPLY_TO, else the MAIL_FROM
// address: a service may rewrite a free-mail sender (Brevo: …@<id>.brevosend.com), replies must not follow.
// Nothing set → development: e-mails are printed to the server console.
// ---------------------------------------------------------------------
export type MailProvider = "resend" | "brevo" | "smtp";
export function mailProvider(): MailProvider | null {
  if (process.env.RESEND_API_KEY) return "resend";
  if (process.env.BREVO_API_KEY) return "brevo";
  if (process.env.SMTP_HOST) return "smtp";
  return null;
}
export const smtpConfigured = () => mailProvider() !== null;

/**
 * MAIL_FROM ("Name <a@b>" or "a@b"), else SMTP_USER. Quotes around the whole value are dropped:
 * a dashboard (Vercel) keeps them literally, and the SMTP server then refuses "Invalid from".
 */
export function senderAddress(): { name: string | null; email: string | null } {
  const raw = (process.env.MAIL_FROM || process.env.SMTP_USER || "").trim().replace(/^(["'“”])(.*)\1$|^[“](.*)[”]$/, "$2$3").trim();
  const m = raw.match(/^\s*"?([^"<]*?)"?\s*<([^>]+)>\s*$/);
  return m ? { name: m[1].trim() || null, email: m[2].trim() } : { name: null, email: raw || null };
}

export type Outgoing = {
  to: string;
  subject: string;
  text: string;
  html: string;
  /** display name; default: the name in MAIL_FROM */
  fromName?: string | null;
  /** default: MAIL_REPLY_TO, else the MAIL_FROM address */
  replyTo?: string | null;
  attachments?: { filename: string; content: Buffer; contentType: string }[];
};

/** Sends one e-mail through the configured service; false when none is configured (logged instead). */
export async function deliver(m: Outgoing): Promise<boolean> {
  const provider = mailProvider();
  if (!provider) {
    console.log(`[mail:dev] to ${m.to}: ${m.subject}${m.attachments?.length ? ` (+${m.attachments.map((a) => a.filename).join(", ")})` : ""}`);
    return false;
  }
  const from = senderAddress();
  if (!from.email) throw new Error("MAIL_FROM is not set");
  const name = (m.fromName || from.name || "").replace(/["<>]/g, "").trim();
  const replyTo = m.replyTo?.trim() || process.env.MAIL_REPLY_TO?.trim() || from.email;

  if (provider === "smtp") {
    await getTransport().sendMail({
      from: name ? { name, address: from.email } : from.email,
      to: m.to,
      replyTo,
      subject: m.subject,
      text: m.text,
      html: m.html,
      attachments: m.attachments,
    });
    return true;
  }
  const files = (m.attachments ?? []).map((a) => ({ name: a.filename, content: a.content.toString("base64") }));
  const res =
    provider === "resend"
      ? await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: { Authorization: `Bearer ${process.env.RESEND_API_KEY}`, "Content-Type": "application/json" },
          body: JSON.stringify({
            from: name ? `${name} <${from.email}>` : from.email,
            to: [m.to],
            subject: m.subject,
            text: m.text,
            html: m.html,
            reply_to: replyTo,
            ...(files.length ? { attachments: files.map((f) => ({ filename: f.name, content: f.content })) } : {}),
          }),
        })
      : await fetch("https://api.brevo.com/v3/smtp/email", {
          method: "POST",
          headers: { "api-key": process.env.BREVO_API_KEY!, "Content-Type": "application/json", Accept: "application/json" },
          body: JSON.stringify({
            sender: name ? { name, email: from.email } : { email: from.email },
            to: [{ email: m.to }],
            subject: m.subject,
            textContent: m.text,
            htmlContent: m.html,
            replyTo: { email: replyTo },
            ...(files.length ? { attachment: files } : {}),
          }),
        });
  if (!res.ok) throw new Error(`${provider} rejected the e-mail: ${res.status} ${(await res.text()).slice(0, 300)}`);
  return true;
}

let transport: Transporter | null = null;
function getTransport() {
  transport ??= nodemailer.createTransport({
    host: process.env.SMTP_HOST,
    port: Number(process.env.SMTP_PORT || 587),
    secure: Number(process.env.SMTP_PORT) === 465,
    auth: process.env.SMTP_USER ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS } : undefined,
  });
  return transport;
}

const SUBJECT: Record<OtpPurpose, string> = {
  REGISTER: "รหัสยืนยันการสมัครสมาชิก",
  RESET_PASSWORD: "รหัสสำหรับตั้งรหัสผ่านใหม่",
};

function otpHtml(code: string, purpose: OtpPurpose) {
  const minutes = Math.round(OTP_TTL_SEC / 60);
  const intro =
    purpose === "REGISTER"
      ? "ขอบคุณที่สมัครสมาชิก กรุณาใช้รหัสด้านล่างเพื่อยืนยันอีเมลของคุณ"
      : "มีการขอตั้งรหัสผ่านใหม่สำหรับบัญชีของคุณ กรุณาใช้รหัสด้านล่าง";
  return `<!doctype html><html><body style="margin:0;background:#f8fafc;font-family:Tahoma,'Noto Sans Thai',sans-serif">
  <table width="100%" cellpadding="0" cellspacing="0" style="padding:32px 12px"><tr><td align="center">
    <table width="480" cellpadding="0" cellspacing="0" style="max-width:480px;background:#fff;border-radius:16px;overflow:hidden;border:1px solid #e2e8f0">
      <tr><td style="background:#0d9488;color:#fff;padding:20px 28px;font-size:18px;font-weight:bold">${CLINIC}</td></tr>
      <tr><td style="padding:28px;color:#475569;font-size:15px;line-height:1.6">
        <p style="margin:0 0 8px;color:#0f172a;font-size:17px;font-weight:bold">${SUBJECT[purpose]}</p>
        <p style="margin:0 0 20px">${intro}</p>
        <p style="margin:0 0 20px;text-align:center"><span style="display:inline-block;letter-spacing:10px;font-size:32px;font-weight:bold;color:#0f172a;background:#fffbeb;border:1px solid #fcd34d;border-radius:12px;padding:12px 20px">${code}</span></p>
        <p style="margin:0">รหัสนี้ใช้ได้ครั้งเดียวภายใน ${minutes} นาที หากคุณไม่ได้ทำรายการนี้ โปรดเพิกเฉยต่ออีเมลฉบับนี้</p>
      </td></tr>
    </table>
  </td></tr></table></body></html>`;
}

/**
 * Sends the OTP e-mail. Without SMTP settings the code is printed to the server console
 * (development); returns whether a real e-mail was sent.
 */
export async function sendOtpMail(to: string, code: string, purpose: OtpPurpose): Promise<boolean> {
  if (!smtpConfigured()) {
    console.log(`[mail:dev] ${purpose} OTP for ${to}: ${code}`);
    return false;
  }
  return deliver({
    to,
    subject: `${SUBJECT[purpose]} — ${CLINIC}`,
    text: `${SUBJECT[purpose]}: ${code} (ใช้ได้ภายใน ${Math.round(OTP_TTL_SEC / 60)} นาที)`,
    html: otpHtml(code, purpose),
  });
}

// ---------------------------------------------------------------------
// E-mail to pet owners (reminders, receipts). Same branded layout as the OTP mail, sent in the
// clinic's name. Without SMTP it is printed to the server console and reported as not sent.
// ---------------------------------------------------------------------
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

export type OwnerMail = {
  to: string;
  clinicName: string;
  subject: string;
  heading: string;
  /** paragraphs (plain text, escaped) */
  lines: string[];
  /** label → value rows shown in a box (plain text, escaped) */
  facts?: [string, string][];
  /** footer line, e.g. the clinic's phone */
  footer?: string | null;
  /** the clinic's e-mail settings: sender display name (default clinicName) and reply-to */
  senderName?: string | null;
  replyTo?: string | null;
  /** button to the owner portal (absolute URL) */
  action?: { label: string; url: string } | null;
  attachments?: { filename: string; content: Buffer; contentType: string }[];
};

function ownerHtml(m: OwnerMail) {
  const facts = m.facts?.length
    ? `<table width="100%" cellpadding="0" cellspacing="0" style="margin:0 0 20px;background:#f8fafc;border:1px solid #e2e8f0;border-radius:12px">${m.facts
        .map(([k, v]) => `<tr><td style="padding:8px 14px;color:#64748b;font-size:14px;white-space:nowrap">${esc(k)}</td><td style="padding:8px 14px;color:#0f172a;font-size:14px;font-weight:bold">${esc(v)}</td></tr>`)
        .join("")}</table>`
    : "";
  const action = m.action
    ? `<p style="margin:0 0 20px"><a href="${esc(m.action.url)}" style="display:inline-block;background:#0d9488;color:#fff;text-decoration:none;font-weight:bold;padding:10px 20px;border-radius:10px">${esc(m.action.label)}</a></p>`
    : "";
  return `<!doctype html><html><body style="margin:0;background:#f8fafc;font-family:Tahoma,'Noto Sans Thai',sans-serif">
  <table width="100%" cellpadding="0" cellspacing="0" style="padding:32px 12px"><tr><td align="center">
    <table width="520" cellpadding="0" cellspacing="0" style="max-width:520px;background:#fff;border-radius:16px;overflow:hidden;border:1px solid #e2e8f0">
      <tr><td style="background:#0d9488;color:#fff;padding:20px 28px;font-size:18px;font-weight:bold">${esc(m.clinicName)}</td></tr>
      <tr><td style="padding:28px;color:#475569;font-size:15px;line-height:1.6">
        <p style="margin:0 0 12px;color:#0f172a;font-size:17px;font-weight:bold">${esc(m.heading)}</p>
        ${m.lines.map((l) => `<p style="margin:0 0 16px">${esc(l)}</p>`).join("")}
        ${facts}${action}
        ${m.footer ? `<p style="margin:0;color:#94a3b8;font-size:13px">${esc(m.footer)}</p>` : ""}
      </td></tr>
    </table>
  </td></tr></table></body></html>`;
}

/** Sends an e-mail to a pet owner; returns whether a real e-mail was sent (false = logged in development). */
export async function sendOwnerMail(m: OwnerMail): Promise<boolean> {
  const text = [m.heading, ...m.lines, ...(m.facts ?? []).map(([k, v]) => `${k}: ${v}`), m.action ? `${m.action.label}: ${m.action.url}` : "", m.footer ?? ""]
    .filter(Boolean)
    .join("\n");
  return deliver({
    to: m.to,
    subject: `${m.subject} — ${m.clinicName}`,
    text,
    html: ownerHtml(m),
    fromName: m.senderName || m.clinicName,
    replyTo: m.replyTo,
    attachments: m.attachments,
  });
}

/** The clinic's e-mail settings (run inside the clinic, or pass the row from a cross-clinic query). */
export type ClinicMailSettings = {
  mail_sender_name: string | null;
  mail_reply_to: string | null;
  mail_receipts: boolean;
  mail_appointment_reminders: boolean;
  mail_vaccine_reminders: boolean;
  vaccine_remind_days: number;
};

/** Absolute URL of a portal page for e-mail links (APP_URL, else none). */
export function appUrl(path: string) {
  const base = process.env.APP_URL?.replace(/\/+$/, "");
  return base ? `${base}${path}` : null;
}

/** Response fields describing an OTP that was just sent. Exposes the code only in development without SMTP. */
export function otpSentInfo(code: string | null, delivered: boolean) {
  const showCode = !delivered && code && process.env.NODE_ENV !== "production";
  return { expires_in: OTP_TTL_SEC, resend_after: OTP_RESEND_SEC, ...(showCode ? { dev_otp: code } : {}) };
}
