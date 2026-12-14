import "server-only";
import { query, queryOne, runOutsideClinic } from "../db";
import { notifyClinic, notifyUser } from "./notifications";

// Owner-app notifications about appointments and vaccines, honouring the owner's settings.

export type NotifyPrefs = {
  appointment_updates: boolean; // clinic confirmed / cancelled / booked for me
  appointment_reminder: boolean; // reminder before the appointment
  reminder_hours: 3 | 24; // how long before
  vaccine_reminder: boolean; // next dose due soon / overdue
  push: boolean; // also send to the phone (in-app list always keeps them)
};
export const DEFAULT_PREFS: NotifyPrefs = { appointment_updates: true, appointment_reminder: true, reminder_hours: 24, vaccine_reminder: true, push: true };

export function prefsOf(raw: unknown): NotifyPrefs {
  const r = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  const bool = (k: keyof NotifyPrefs) => (typeof r[k] === "boolean" ? (r[k] as boolean) : (DEFAULT_PREFS[k] as boolean));
  return {
    appointment_updates: bool("appointment_updates"),
    appointment_reminder: bool("appointment_reminder"),
    reminder_hours: r.reminder_hours === 3 ? 3 : 24,
    vaccine_reminder: bool("vaccine_reminder"),
    push: bool("push"),
  };
}

const thDateTime = (d: string | Date) =>
  new Date(d).toLocaleString("th-TH", { timeZone: "Asia/Bangkok", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
const thDate = (d: string) => new Date(`${d}T00:00:00+07:00`).toLocaleDateString("th-TH", { timeZone: "Asia/Bangkok", day: "numeric", month: "short", year: "numeric" });
const TYPE: Record<string, string> = { checkup: "ตรวจรักษา", vaccine: "ฉีดวัคซีน", followup: "ติดตามอาการ", surgery: "ผ่าตัด/หัตถการ", grooming: "อาบน้ำตัดขน" };

type Appt = { appointment_id: number; appointment_at: string; type: string; status: string; pet_name: string; owner_name: string; user_id: number | null; clinic_id: number; clinic_name: string };

/** Must run inside the appointment's clinic. */
function loadAppt(id: number) {
  return queryOne<Appt>(
    `SELECT a.appointment_id, a.appointment_at, a.type, a.status, a.clinic_id, p.name AS pet_name, o.full_name AS owner_name, o.user_id,
            (SELECT name FROM clinics) AS clinic_name
       FROM appointments a JOIN pets p ON p.pet_id = a.pet_id JOIN owners o ON o.owner_id = p.owner_id
      WHERE a.appointment_id = $1`,
    [id],
  );
}

async function ownerWants(userId: number, key: keyof NotifyPrefs) {
  const u = await runOutsideClinic(() => queryOne<{ notify_prefs: unknown }>(`SELECT notify_prefs FROM users WHERE user_id = $1`, [userId]));
  return !!u && prefsOf(u.notify_prefs)[key] === true;
}

/**
 * Staff created / confirmed / cancelled an appointment, or answered the owner's request (rescheduled =
 * confirmed at another time, rejected = request declined) → tell the owner's app. Runs inside the clinic.
 */
export async function appointmentChangedByClinic(
  id: number,
  event: "created" | "confirmed" | "cancelled" | "rescheduled" | "rejected",
  extra: { from?: string | Date; reason?: string | null } = {},
) {
  const a = await loadAppt(id);
  if (!a?.user_id || !(await ownerWants(a.user_id, "appointment_updates"))) return;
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
  await notifyUser(a.user_id, {
    kind: `appointment_${event}`,
    title,
    body: `${when} · ${TYPE[a.type] ?? a.type} · ${a.clinic_name}${detail}`,
    link: "/portal/appointments",
    refType: "appointment",
    refId: id,
  });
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
 * Reminders that are due: confirmed appointments within the owner's lead time (24 h / 3 h) and
 * vaccines due within 7 days (or overdue up to 30 days, latest dose only). Each is sent once.
 * Runs across all clinics (outside the clinic context); `userId` limits it to one account.
 */
export async function sendDueReminders(userId: number | null = null) {
  let sent = 0;
  const appts = await runOutsideClinic(() =>
    query<{ appointment_id: number; appointment_at: string; type: string; pet_name: string; clinic_name: string; user_id: number }>(
      `SELECT a.appointment_id, a.appointment_at, a.type, p.name AS pet_name, c.name AS clinic_name, o.user_id
         FROM appointments a
         JOIN pets p ON p.pet_id = a.pet_id
         JOIN owners o ON o.owner_id = p.owner_id
         JOIN users u ON u.user_id = o.user_id
         JOIN clinics c ON c.clinic_id = a.clinic_id
        WHERE a.reminded_at IS NULL AND a.status = 'confirmed' AND a.appointment_at > now()
          AND a.appointment_at <= now() + make_interval(hours => CASE WHEN u.notify_prefs->>'reminder_hours' = '3' THEN 3 ELSE 24 END)
          AND COALESCE((u.notify_prefs->>'appointment_reminder')::boolean, true)
          AND u.is_active AND ($1::int IS NULL OR o.user_id = $1)`,
      [userId],
    ),
  );
  for (const a of appts) {
    const claimed = await runOutsideClinic(() =>
      queryOne(`UPDATE appointments SET reminded_at = now() WHERE appointment_id = $1 AND reminded_at IS NULL RETURNING 1`, [a.appointment_id]),
    );
    if (!claimed) continue;
    await notifyUser(a.user_id, {
      kind: "appointment_reminder",
      title: `เตือนนัด: ${a.pet_name} ${thDateTime(a.appointment_at)}`,
      body: `${TYPE[a.type] ?? a.type} · ${a.clinic_name}`,
      link: "/portal/appointments",
      refType: "appointment",
      refId: a.appointment_id,
    });
    sent++;
  }

  const vacc = await runOutsideClinic(() =>
    query<{ vaccine_record_id: number; vaccine_name: string; next_due_date: string; pet_name: string; clinic_name: string; user_id: number; overdue: boolean }>(
      `SELECT va.vaccine_record_id, va.vaccine_name, va.next_due_date, p.name AS pet_name, c.name AS clinic_name, o.user_id,
              va.next_due_date < (now() AT TIME ZONE 'Asia/Bangkok')::date AS overdue
         FROM vaccinations va
         JOIN pets p ON p.pet_id = va.pet_id
         JOIN owners o ON o.owner_id = p.owner_id
         JOIN users u ON u.user_id = o.user_id
         JOIN clinics c ON c.clinic_id = va.clinic_id
        WHERE va.due_reminded_at IS NULL AND NOT p.is_deceased
          AND va.next_due_date BETWEEN (now() AT TIME ZONE 'Asia/Bangkok')::date - 30 AND (now() AT TIME ZONE 'Asia/Bangkok')::date + 7
          AND NOT EXISTS (SELECT 1 FROM vaccinations v2 WHERE v2.pet_id = va.pet_id AND v2.vaccine_name = va.vaccine_name
                           AND v2.vaccinated_at > va.vaccinated_at)
          AND COALESCE((u.notify_prefs->>'vaccine_reminder')::boolean, true)
          AND u.is_active AND ($1::int IS NULL OR o.user_id = $1)`,
      [userId],
    ),
  );
  for (const v of vacc) {
    const claimed = await runOutsideClinic(() =>
      queryOne(`UPDATE vaccinations SET due_reminded_at = now() WHERE vaccine_record_id = $1 AND due_reminded_at IS NULL RETURNING 1`, [v.vaccine_record_id]),
    );
    if (!claimed) continue;
    await notifyUser(v.user_id, {
      kind: "vaccine_due",
      title: `${v.overdue ? "เลยกำหนดวัคซีน" : "ใกล้ถึงกำหนดวัคซีน"}: ${v.pet_name}`,
      body: `${v.vaccine_name} · กำหนด ${thDate(v.next_due_date)} · ${v.clinic_name} — จองนัดได้ในแอป`,
      link: "/portal/appointments?book=vaccine",
      refType: "vaccination",
      refId: v.vaccine_record_id,
    });
    sent++;
  }
  return sent;
}
