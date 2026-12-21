import "server-only";
import { inBackground } from "../background";
import { query, queryOne, runOutsideClinic } from "../db";
import { sendExternalReminders } from "./externalClinics";
import { appUrl, sendOwnerMail } from "./mail";
import { notifyClinic, notifyUser } from "./notifications";

// Owner-app notifications about appointments and vaccines, honouring the owner's settings.

export type NotifyPrefs = {
  appointment_updates: boolean; // clinic confirmed / cancelled / booked for me
  appointment_reminder: boolean; // reminder before the appointment
  reminder_hours: 3 | 24; // how long before
  vaccine_reminder: boolean; // next dose due soon / overdue
  push: boolean; // also send to the phone (in-app list always keeps them)
  email: boolean; // reminders also by e-mail
};
export const DEFAULT_PREFS: NotifyPrefs = { appointment_updates: true, appointment_reminder: true, reminder_hours: 24, vaccine_reminder: true, push: true, email: true };

export function prefsOf(raw: unknown): NotifyPrefs {
  const r = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  const bool = (k: keyof NotifyPrefs) => (typeof r[k] === "boolean" ? (r[k] as boolean) : (DEFAULT_PREFS[k] as boolean));
  return {
    appointment_updates: bool("appointment_updates"),
    appointment_reminder: bool("appointment_reminder"),
    reminder_hours: r.reminder_hours === 3 ? 3 : 24,
    vaccine_reminder: bool("vaccine_reminder"),
    push: bool("push"),
    email: bool("email"),
  };
}

const thDateTime = (d: string | Date) =>
  new Date(d).toLocaleString("th-TH", { timeZone: "Asia/Bangkok", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
const thDate = (d: string) => new Date(`${d}T00:00:00+07:00`).toLocaleDateString("th-TH", { timeZone: "Asia/Bangkok", day: "numeric", month: "short", year: "numeric" });
const TYPE: Record<string, string> = { checkup: "ตรวจรักษา", vaccine: "ฉีดวัคซีน", followup: "ติดตามอาการ", surgery: "ผ่าตัด/หัตถการ", grooming: "อาบน้ำตัดขน" };

type Appt = {
  appointment_id: number; appointment_at: string; type: string; status: string; reason: string | null; pet_name: string; owner_name: string;
  owner_email: string | null; user_id: number | null; clinic_id: number; clinic_name: string; clinic_phone: string | null;
  mail_sender_name: string | null; mail_reply_to: string | null; mail_appointment_reminders: boolean;
};

/** Must run inside the appointment's clinic. */
function loadAppt(id: number) {
  return queryOne<Appt>(
    `SELECT a.appointment_id, a.appointment_at, a.type, a.status, a.reason, a.clinic_id, p.name AS pet_name, o.full_name AS owner_name,
            NULLIF(trim(o.email), '') AS owner_email, o.user_id,
            c.name AS clinic_name, c.phone AS clinic_phone, c.mail_sender_name, c.mail_reply_to, c.mail_appointment_reminders
       FROM appointments a JOIN pets p ON p.pet_id = a.pet_id JOIN owners o ON o.owner_id = p.owner_id
       JOIN clinics c ON c.clinic_id = a.clinic_id
      WHERE a.appointment_id = $1`,
    [id],
  );
}

/**
 * Staff created / confirmed / cancelled an appointment, or answered the owner's request (rescheduled =
 * confirmed at another time, rejected = request declined) → tell the owner. Runs inside the clinic.
 * App account: in-app + push when "appointment updates" is on, plus e-mail unless they turned e-mail off.
 * No account: e-mail to the address on the owner record. E-mail also needs the clinic's appointment
 * e-mail switch (Settings → อีเมลแจ้งเตือน); it is sent in the background.
 */
export async function appointmentChangedByClinic(
  id: number,
  event: "created" | "confirmed" | "cancelled" | "rescheduled" | "rejected",
  extra: { from?: string | Date; reason?: string | null } = {},
) {
  const a = await loadAppt(id);
  if (!a) return;
  let inApp = false;
  let email: string | null = null;
  if (a.user_id) {
    const uid = a.user_id;
    const u = await runOutsideClinic(() =>
      queryOne<{ notify_prefs: unknown; email: string; is_active: boolean }>(`SELECT notify_prefs, email, is_active FROM users WHERE user_id = $1`, [uid]),
    );
    const prefs = prefsOf(u?.notify_prefs);
    if (u?.is_active && prefs.appointment_updates) {
      inApp = true;
      if (prefs.email) email = u.email;
    }
  } else email = a.owner_email;
  if (!a.mail_appointment_reminders) email = null;
  if (!inApp && !email) return;

  const when = thDateTime(a.appointment_at);
  const title = {
    created: `${a.clinic_name} นัดหมาย ${a.pet_name}`,
    confirmed: `ยืนยันนัดของ ${a.pet_name} แล้ว`,
    cancelled: `นัดของ ${a.pet_name} ถูกยกเลิก`,
    rescheduled: `ยืนยันนัดของ ${a.pet_name} แล้ว (เปลี่ยนเวลา)`,
    rejected: `คลินิกไม่สามารถรับนัดของ ${a.pet_name}`,
  }[event];
  const detail = {
    created: "",
    confirmed: "",
    cancelled: " — ติดต่อคลินิกเพื่อนัดใหม่",
    rescheduled: `${extra.from ? ` — เปลี่ยนจาก ${thDateTime(extra.from)}` : ""} · ถ้าเวลาใหม่ไม่สะดวก ยกเลิกหรือขอนัดใหม่ได้`,
    rejected: `${extra.reason ? ` — เหตุผล: ${extra.reason}` : ""} · ขอนัดใหม่ได้`,
  }[event];
  if (inApp)
    await notifyUser(a.user_id!, {
      kind: `appointment_${event}`,
      title,
      body: `${when} · ${TYPE[a.type] ?? a.type} · ${a.clinic_name}${detail}`,
      link: "/portal/appointments",
      refType: "appointment",
      refId: id,
      pet: a.pet_name,
      clinic: a.clinic_name,
    });
  if (email) {
    const lead = {
      created: `${a.clinic_name} ได้นัดหมาย ${a.pet_name} ไว้ตามรายละเอียดด้านล่าง`,
      confirmed: `คลินิกยืนยันนัดหมายของ ${a.pet_name} แล้ว`,
      cancelled: `นัดหมายของ ${a.pet_name} ถูกยกเลิก หากต้องการนัดใหม่กรุณาติดต่อคลินิก`,
      rescheduled: `คลินิกยืนยันนัดของ ${a.pet_name} แล้ว แต่เปลี่ยนเป็นเวลาใหม่ หากไม่สะดวกกรุณาแจ้งคลินิก`,
      rejected: `ขออภัย คลินิกไม่สามารถรับนัดของ ${a.pet_name} ในเวลาที่ขอได้ กรุณาเลือกเวลาใหม่`,
    }[event];
    const facts: [string, string][] = [["คลินิก", a.clinic_name], [event === "cancelled" || event === "rejected" ? "นัดเดิม" : "วันเวลา", when], ["ประเภท", TYPE[a.type] ?? a.type]];
    if (event === "rescheduled" && extra.from) facts.push(["เปลี่ยนจาก", thDateTime(extra.from)]);
    if (a.reason) facts.push(["รายละเอียด", a.reason]);
    if (event === "rejected" && extra.reason) facts.push(["เหตุผล", extra.reason]);
    const link = a.user_id ? appUrl("/portal/appointments") : null;
    mailBestEffort(sendOwnerMail({
      to: email,
      clinicName: a.clinic_name,
      senderName: a.mail_sender_name,
      replyTo: a.mail_reply_to,
      subject: title,
      heading: title,
      lines: [`เรียน คุณ${a.owner_name}`, lead],
      facts,
      action: link ? { label: event === "rejected" || event === "cancelled" ? "ขอนัดใหม่" : "ดูนัดหมาย", url: link } : null,
      footer: a.clinic_phone ? `ติดต่อคลินิก โทร ${a.clinic_phone}` : null,
    }));
  }
}

/** Owner booked or cancelled from the app → tell the clinic's staff. Runs inside the clinic. */
export async function appointmentChangedByOwner(id: number, event: "requested" | "cancelled", reason?: string | null) {
  const a = await loadAppt(id);
  if (!a) return;
  await notifyClinic(a.clinic_id, {
    kind: event === "requested" ? "appointment_request" : "appointment_owner_cancelled",
    title: event === "requested" ? `คำขอนัดหมายใหม่: ${a.pet_name}` : `เจ้าของยกเลิกนัด: ${a.pet_name}`,
    body: `${a.owner_name} · ${thDateTime(a.appointment_at)} · ${TYPE[a.type] ?? a.type}${reason ? ` · เหตุผล: ${reason}` : ""}`,
    link: event === "requested" ? `/appointments?request=${id}` : "/appointments",
    refType: "appointment",
    refId: id,
  });
}

/**
 * Who gets a reminder: an owner with an app account (in-app + push, and e-mail to the account's
 * address unless they turned e-mail off), or an owner without one who has an e-mail on file
 * (e-mail only). `pref` is the owner's on/off setting for this kind of reminder (accounts only);
 * `clinicMail` the clinic's switch for this kind of e-mail (Settings → อีเมลแจ้งเตือน).
 */
const RECIPIENT_SQL = (pref: string, clinicMail: string) => `
  ((u.user_id IS NOT NULL AND u.is_active AND COALESCE((u.notify_prefs->>'${pref}')::boolean, true))
   OR (o.user_id IS NULL AND o.email IS NOT NULL AND c.${clinicMail}))`;
const RECIPIENT_EMAIL = (clinicMail: string) => `CASE WHEN NOT c.${clinicMail} THEN NULL
       WHEN u.user_id IS NOT NULL
       THEN CASE WHEN COALESCE((u.notify_prefs->>'email')::boolean, true) THEN u.email END
       ELSE o.email END AS email, c.mail_sender_name, c.mail_reply_to`;

function mailBestEffort(p: Promise<boolean>) {
  inBackground(p, "notify e-mail");
}

/**
 * Reminders that are due: confirmed appointments within the owner's lead time (24 h / 3 h; 24 h for
 * owners without an account) and vaccines due within the clinic's lead time (default 7 days; or overdue up to 30 days, latest dose
 * only). Each is sent once, in-app and/or by e-mail (see RECIPIENT_SQL). Then the owners' own
 * outside-clinic appointments (externalClinics.ts).
 * Runs across all clinics (outside the clinic context); `userId` limits it to one account.
 */
export async function sendDueReminders(userId: number | null = null) {
  let sent = 0;
  const appts = await runOutsideClinic(() =>
    query<{ appointment_id: number; appointment_at: string; type: string; reason: string | null; pet_name: string; owner_name: string; clinic_name: string; clinic_phone: string | null; user_id: number | null; email: string | null; mail_sender_name: string | null; mail_reply_to: string | null }>(
      `SELECT a.appointment_id, a.appointment_at, a.type, a.reason, p.name AS pet_name, o.full_name AS owner_name,
              c.name AS clinic_name, c.phone AS clinic_phone, o.user_id, ${RECIPIENT_EMAIL("mail_appointment_reminders")}
         FROM appointments a
         JOIN pets p ON p.pet_id = a.pet_id
         JOIN owners o ON o.owner_id = p.owner_id
         LEFT JOIN users u ON u.user_id = o.user_id
         JOIN clinics c ON c.clinic_id = a.clinic_id
        WHERE a.reminded_at IS NULL AND a.status = 'confirmed' AND a.appointment_at > now()
          AND a.appointment_at <= now() + make_interval(hours => CASE WHEN u.notify_prefs->>'reminder_hours' = '3' THEN 3 ELSE 24 END)
          AND ${RECIPIENT_SQL("appointment_reminder", "mail_appointment_reminders")}
          AND ($1::int IS NULL OR o.user_id = $1)`,
      [userId],
    ),
  );
  for (const a of appts) {
    const claimed = await runOutsideClinic(() =>
      queryOne(`UPDATE appointments SET reminded_at = now() WHERE appointment_id = $1 AND reminded_at IS NULL RETURNING 1`, [a.appointment_id]),
    );
    if (!claimed) continue;
    if (a.user_id)
      await notifyUser(a.user_id, {
        kind: "appointment_reminder",
        title: `เตือนนัด: ${a.pet_name} ${thDateTime(a.appointment_at)}`,
        body: `${TYPE[a.type] ?? a.type} · ${a.clinic_name}`,
        link: "/portal/appointments",
        refType: "appointment",
        refId: a.appointment_id,
        pet: a.pet_name,
        clinic: a.clinic_name,
      });
    if (a.email)
      mailBestEffort(sendOwnerMail({
        to: a.email,
        clinicName: a.clinic_name,
        senderName: a.mail_sender_name,
        replyTo: a.mail_reply_to,
        subject: `เตือนนัด ${a.pet_name} ${thDateTime(a.appointment_at)}`,
        heading: `เตือนนัดหมายของ ${a.pet_name}`,
        lines: [`เรียน คุณ${a.owner_name}`, `${a.clinic_name} ขอเตือนนัดหมายของ ${a.pet_name} ตามรายละเอียดด้านล่าง หากไม่สะดวกกรุณาแจ้งคลินิกล่วงหน้า`],
        facts: [["คลินิก", a.clinic_name], ["วันเวลา", thDateTime(a.appointment_at)], ["ประเภท", TYPE[a.type] ?? a.type], ...(a.reason ? [["รายละเอียด", a.reason] as [string, string]] : [])],
        action: a.user_id && appUrl("/portal/appointments") ? { label: "ดูนัดหมาย", url: appUrl("/portal/appointments")! } : null,
        footer: a.clinic_phone ? `ติดต่อคลินิก โทร ${a.clinic_phone}` : null,
      }));
    sent++;
  }

  const vacc = await runOutsideClinic(() =>
    query<{ vaccine_record_id: number; vaccine_name: string; dose_no: number; next_due_date: string; pet_name: string; owner_name: string; clinic_name: string; clinic_phone: string | null; user_id: number | null; email: string | null; mail_sender_name: string | null; mail_reply_to: string | null; overdue: boolean }>(
      `SELECT va.vaccine_record_id, va.vaccine_name, va.dose_no, va.next_due_date, p.name AS pet_name, o.full_name AS owner_name,
              c.name AS clinic_name, c.phone AS clinic_phone, o.user_id, ${RECIPIENT_EMAIL("mail_vaccine_reminders")},
              va.next_due_date < (now() AT TIME ZONE 'Asia/Bangkok')::date AS overdue
         FROM vaccinations va
         JOIN pets p ON p.pet_id = va.pet_id
         JOIN owners o ON o.owner_id = p.owner_id
         LEFT JOIN users u ON u.user_id = o.user_id
         JOIN clinics c ON c.clinic_id = va.clinic_id
        WHERE va.due_reminded_at IS NULL AND NOT p.is_deceased
          AND va.next_due_date BETWEEN (now() AT TIME ZONE 'Asia/Bangkok')::date - 30 AND (now() AT TIME ZONE 'Asia/Bangkok')::date + c.vaccine_remind_days
          AND NOT EXISTS (SELECT 1 FROM vaccinations v2 WHERE v2.pet_id = va.pet_id AND v2.vaccine_name = va.vaccine_name
                           AND v2.vaccinated_at > va.vaccinated_at)
          AND ${RECIPIENT_SQL("vaccine_reminder", "mail_vaccine_reminders")}
          AND ($1::int IS NULL OR o.user_id = $1)`,
      [userId],
    ),
  );
  for (const v of vacc) {
    const claimed = await runOutsideClinic(() =>
      queryOne(`UPDATE vaccinations SET due_reminded_at = now() WHERE vaccine_record_id = $1 AND due_reminded_at IS NULL RETURNING 1`, [v.vaccine_record_id]),
    );
    if (!claimed) continue;
    const title = `${v.overdue ? "เลยกำหนดวัคซีน" : "ใกล้ถึงกำหนดวัคซีน"}: ${v.pet_name}`;
    if (v.user_id)
      await notifyUser(v.user_id, {
        kind: "vaccine_due",
        title,
        body: `${v.vaccine_name} · กำหนด ${thDate(v.next_due_date)} · ${v.clinic_name} — จองนัดได้ในแอป`,
        link: "/portal/appointments?book=vaccine",
        refType: "vaccination",
        refId: v.vaccine_record_id,
        pet: v.pet_name,
        clinic: v.clinic_name,
      });
    if (v.email) {
      const book = v.user_id ? appUrl("/portal/appointments?book=vaccine") : null;
      mailBestEffort(sendOwnerMail({
        to: v.email,
        clinicName: v.clinic_name,
        senderName: v.mail_sender_name,
        replyTo: v.mail_reply_to,
        subject: title,
        heading: title,
        lines: [
          `เรียน คุณ${v.owner_name}`,
          v.overdue
            ? `วัคซีนของ ${v.pet_name} เลยกำหนดแล้ว เพื่อให้ภูมิคุ้มกันต่อเนื่อง กรุณานัดฉีดโดยเร็ว`
            : `วัคซีนของ ${v.pet_name} ใกล้ถึงกำหนดฉีดแล้ว กรุณานัดหมายกับคลินิก`,
        ],
        facts: [["คลินิก", v.clinic_name], ["วัคซีน", v.vaccine_name], ["เข็มถัดไป", `เข็มที่ ${v.dose_no + 1}`], ["กำหนด", thDate(v.next_due_date)]],
        action: book ? { label: "จองนัดฉีดวัคซีน", url: book } : null,
        footer: v.clinic_phone ? `นัดหมายได้ที่ โทร ${v.clinic_phone}` : null,
      }));
    }
    sent++;
  }
  // the owner's own outside-clinic appointments (reminder before, "did you go?" after)
  sent += await sendExternalReminders(userId);
  return sent;
}
