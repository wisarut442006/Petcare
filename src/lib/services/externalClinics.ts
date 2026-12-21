import "server-only";
import sharp from "sharp";
import { ApiError, badRequest, notFound, oneOf, optStr, reqDate, reqStr } from "../api";
import { query, queryOne, runAsClinic, runOutsideClinic } from "../db";
import { notifyUser } from "./notifications";
import { assertOwnPetKey, ownerPetRefs, parsePetKey, petGroup, petNameKey } from "./ownerPets";
import { ownerLinks } from "./session";

// Appointments and vaccines at clinics OUTSIDE the system, recorded by the pet owner
// (db/migrations/013_external_clinics.sql). They belong to the owner's app account, never to a
// clinic: every query here runs outside the clinic context and is filtered by user_id.
// Clinic staff have no route to them, and the clinic database role has no access to the tables.

export const APPT_TYPES = ["checkup", "vaccine", "followup", "surgery", "grooming"] as const;
const SPECIES = ["dog", "cat", "rabbit", "bird", "other"] as const;
export const EXT_STATUS = ["scheduled", "done", "missed", "cancelled"] as const;

const outside = runOutsideClinic;

function clip(v: unknown, max: number, field: string): string | null {
  const s = optStr(v);
  if (s && s.length > max) throw badRequest(`${field} ยาวเกิน ${max} ตัวอักษร`);
  return s;
}
function reqClip(v: unknown, max: number, field: string): string {
  const s = reqStr(v, field);
  if (s.length > max) throw badRequest(`${field} ยาวเกิน ${max} ตัวอักษร`);
  return s;
}
function optTime(v: unknown): string | null {
  if (v === null || v === undefined || v === "") return null;
  if (typeof v !== "string" || !/^([01]\d|2[0-3]):[0-5]\d$/.test(v)) throw badRequest("เวลานัดต้องอยู่ในรูปแบบ HH:mm");
  return v;
}
function optSpecies(v: unknown) {
  return v === null || v === undefined || v === "" ? null : oneOf(v, SPECIES, "ชนิดสัตว์");
}
const optPetKey = (v: unknown) => (v === null || v === undefined || v === "" ? null : parsePetKey(v));
/** A pet the record is tied to must be one of the owner's own. */
async function checkPetKey(userId: number, key: string | null) {
  if (key) await assertOwnPetKey(userId, key);
}
function vaccineList(v: unknown): string[] {
  if (v === null || v === undefined) return [];
  if (!Array.isArray(v)) throw badRequest("รายการวัคซีนไม่ถูกต้อง");
  const names = [...new Set(v.map((x) => (typeof x === "string" ? x.trim() : "")).filter(Boolean))];
  if (names.length > 10) throw badRequest("ระบุวัคซีนได้ไม่เกิน 10 รายการ");
  if (names.some((n) => n.length > 150)) throw badRequest("ชื่อวัคซีนยาวเกิน 150 ตัวอักษร");
  return names;
}
function realDate(v: unknown, field: string) {
  const d = reqDate(v, field);
  if (Number.isNaN(new Date(`${d}T00:00:00Z`).getTime()) || new Date(`${d}T00:00:00Z`).toISOString().slice(0, 10) !== d) throw badRequest(`${field} ไม่ใช่วันที่ที่มีอยู่จริง`);
  return d;
}

export type ExternalInput = {
  clinic_name: string;
  clinic_phone: string | null;
  clinic_hn: string | null;
  pet_name: string;
  pet_key: string | null; // which of the owner's pets (p<pet_id> | h<home_pet_id>), when they picked one
  species: string | null;
  appointment_date: string;
  appointment_time: string | null;
  type: string;
  vaccines: string[];
  note: string | null;
  slip_id: number | null;
};

/** Same clinic name: case, spaces and dots ignored. */
export const clinicNameKey = (s: string) => s.toLowerCase().replace(/[\s.]+/g, "");

/** Active clinics in the system, suggested by name in the owner's form. */
export function systemClinics() {
  return outside(() =>
    query<{ clinic_id: number; name: string; province: string | null; phone: string | null }>(
      `SELECT clinic_id, name, province, phone FROM clinics WHERE status = 'active' ORDER BY name`,
    ),
  );
}

/**
 * The typed clinic name matches a clinic in the system → keep that clinic's id and its exact name,
 * and tie the appointment to the pet's record at that clinic: the chosen pet's linked record there,
 * or, with no pet chosen, the owner's one living pet there with the same name.
 * Owner-only all the same: nothing is written to, or sent to, the clinic.
 */
async function matchClinic(userId: number, x: ExternalInput): Promise<ExternalInput & { clinic_id: number | null }> {
  if (x.pet_key) await checkPetKey(userId, x.pet_key);
  const key = clinicNameKey(x.clinic_name);
  const c = (await systemClinics()).find((c) => clinicNameKey(c.name) === key);
  if (!c) return { ...x, clinic_id: null };
  let petKey = x.pet_key;
  if (petKey) {
    const { group } = await petGroup(userId, petKey);
    const there = [...group.members].reverse().find((m) => m.kind === "clinic" && m.clinic_id === c.clinic_id);
    if (there) petKey = there.key;
  } else {
    const same = (await ownerPetRefs(userId)).filter(
      (r) => r.kind === "clinic" && r.clinic_id === c.clinic_id && !r.is_deceased && petNameKey(r.name) === petNameKey(x.pet_name),
    );
    if (same.length === 1) petKey = same[0].key;
  }
  return { ...x, clinic_id: c.clinic_id, clinic_name: c.name.length <= 150 ? c.name : x.clinic_name, pet_key: petKey };
}

/** Validates a create body. The clinic name is required so the owner always sees where it is. */
export function parseExternal(b: Record<string, unknown>): ExternalInput {
  const type = oneOf(b.type ?? "checkup", APPT_TYPES, "ประเภทนัด");
  return {
    clinic_name: reqClip(b.clinic_name, 150, "ชื่อคลินิก"),
    clinic_phone: clip(b.clinic_phone, 30, "เบอร์โทรคลินิก"),
    clinic_hn: clip(b.clinic_hn, 50, "HN"),
    pet_name: reqClip(b.pet_name, 100, "ชื่อสัตว์เลี้ยง"),
    pet_key: optPetKey(b.pet_key),
    species: optSpecies(b.species),
    appointment_date: realDate(b.appointment_date, "วันที่นัด"),
    appointment_time: optTime(b.appointment_time),
    type,
    vaccines: type === "vaccine" ? vaccineList(b.vaccines) : [],
    note: clip(b.note, 1000, "หมายเหตุ"),
    slip_id: b.slip_id == null || b.slip_id === "" ? null : Number(b.slip_id),
  };
}

const APPT_COLS = `e.ext_appt_id, e.clinic_id AS linked_clinic_id, e.clinic_name, e.clinic_phone, e.clinic_hn, e.pet_name, e.pet_key, e.species, e.appointment_date,
  to_char(e.appointment_time, 'HH24:MI') AS appointment_time, e.type, e.vaccines, e.note, e.status, e.slip_id, e.created_at,
  ((e.appointment_date + COALESCE(e.appointment_time, '00:00'::time)) AT TIME ZONE 'Asia/Bangkok') AS appointment_at`;

async function assertOwnSlip(userId: number, slipId: number | null) {
  if (slipId == null) return;
  if (!Number.isInteger(slipId) || slipId < 1) throw badRequest("slip_id ไม่ถูกต้อง");
  const s = await outside(() => queryOne(`SELECT 1 FROM external_slips WHERE slip_id = $1 AND user_id = $2`, [slipId, userId]));
  if (!s) throw notFound("ไม่พบรูปใบนัด");
}

export function listExternalAppointments(userId: number) {
  return outside(() => query(`SELECT ${APPT_COLS} FROM external_appointments e WHERE e.user_id = $1 ORDER BY e.appointment_date, e.appointment_time NULLS FIRST`, [userId]));
}

export function getExternalAppointment(userId: number, id: number) {
  return outside(() => queryOne(`SELECT ${APPT_COLS} FROM external_appointments e WHERE e.ext_appt_id = $1 AND e.user_id = $2`, [id, userId]));
}

export async function createExternalAppointment(userId: number, input: ExternalInput) {
  await assertOwnSlip(userId, input.slip_id);
  const x = await matchClinic(userId, input);
  const row = await outside(() =>
    queryOne<{ ext_appt_id: number }>(
      `INSERT INTO external_appointments (user_id, clinic_name, clinic_phone, clinic_hn, pet_name, species, appointment_date, appointment_time, type, vaccines, note, slip_id, pet_key, clinic_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) RETURNING ext_appt_id`,
      [userId, x.clinic_name, x.clinic_phone, x.clinic_hn, x.pet_name, x.species, x.appointment_date, x.appointment_time, x.type, x.vaccines, x.note, x.slip_id, x.pet_key, x.clinic_id],
    ),
  );
  return getExternalAppointment(userId, row!.ext_appt_id);
}

/** Full replace of the editable fields; a changed date or time re-arms the reminder and the follow-up. */
export async function updateExternalAppointment(userId: number, id: number, input: ExternalInput & { status?: string }) {
  await assertOwnSlip(userId, input.slip_id);
  const status = input.status === undefined ? null : oneOf(input.status, EXT_STATUS, "สถานะ");
  const x = await matchClinic(userId, input);
  const row = await outside(() =>
    queryOne(
      `UPDATE external_appointments SET clinic_name = $3, clinic_phone = $4, clinic_hn = $5, pet_name = $6, species = $7,
              reminded_at = CASE WHEN appointment_date IS DISTINCT FROM $8::date OR appointment_time IS DISTINCT FROM $9::time THEN NULL ELSE reminded_at END,
              followup_asked_at = CASE WHEN appointment_date IS DISTINCT FROM $8::date THEN NULL ELSE followup_asked_at END,
              appointment_date = $8, appointment_time = $9, type = $10, vaccines = $11, note = $12, slip_id = $13,
              status = COALESCE($14, status), pet_key = $15, clinic_id = $16, updated_at = now()
        WHERE ext_appt_id = $1 AND user_id = $2 RETURNING ext_appt_id`,
      [id, userId, x.clinic_name, x.clinic_phone, x.clinic_hn, x.pet_name, x.species, x.appointment_date, x.appointment_time, x.type, x.vaccines, x.note, x.slip_id, status, x.pet_key, x.clinic_id],
    ),
  );
  if (!row) throw notFound("ไม่พบนัดหมาย");
  await dropOrphanSlips(userId);
  return getExternalAppointment(userId, id);
}

export async function deleteExternalAppointment(userId: number, id: number) {
  const row = await outside(() => queryOne(`DELETE FROM external_appointments WHERE ext_appt_id = $1 AND user_id = $2 RETURNING ext_appt_id`, [id, userId]));
  if (!row) throw notFound("ไม่พบนัดหมาย");
  await dropOrphanSlips(userId);
  return { ok: true };
}

/** Slips no appointment points at any more (older than a day, so a scan still being filled in is kept). */
function dropOrphanSlips(userId: number) {
  return outside(() =>
    query(
      `DELETE FROM external_slips s WHERE s.user_id = $1 AND s.created_at < now() - interval '1 day'
          AND NOT EXISTS (SELECT 1 FROM external_appointments e WHERE e.slip_id = s.slip_id)`,
      [userId],
    ),
  );
}

/**
 * After the date: the owner says whether they went. Went → status done, and each vaccine given is
 * added to the owner's external vaccine history (never to a clinic's). Did not go → missed.
 */
export async function recordOutcome(userId: number, id: number, b: Record<string, unknown>) {
  const appt = await getExternalAppointment(userId, id);
  if (!appt) throw notFound("ไม่พบนัดหมาย");
  if (appt.status === "cancelled") throw new ApiError(409, "นัดนี้ยกเลิกไปแล้ว");
  if (typeof b.attended !== "boolean") throw badRequest("กรุณาระบุว่าไปตามนัดหรือไม่");
  if (!b.attended) {
    await outside(() => query(`UPDATE external_appointments SET status = 'missed', updated_at = now() WHERE ext_appt_id = $1 AND user_id = $2`, [id, userId]));
    return { status: "missed", vaccinations: [] };
  }
  const given = Array.isArray(b.vaccines) ? b.vaccines : [];
  if (given.length > 10) throw badRequest("ระบุวัคซีนได้ไม่เกิน 10 รายการ");
  const at = b.vaccinated_at ? realDate(b.vaccinated_at, "วันที่ฉีด") : (appt.appointment_date as string);
  const rows = given.map((g) => {
    const v = (g ?? {}) as Record<string, unknown>;
    const next = v.next_due_date ? realDate(v.next_due_date, "กำหนดเข็มถัดไป") : null;
    if (next && next <= at) throw badRequest("กำหนดเข็มถัดไปต้องหลังวันที่ฉีด");
    return { name: reqClip(v.vaccine_name, 150, "ชื่อวัคซีน"), next };
  });
  return outside(async () => {
    await query(`UPDATE external_appointments SET status = 'done', updated_at = now() WHERE ext_appt_id = $1 AND user_id = $2`, [id, userId]);
    // answering again replaces what was recorded from this appointment
    await query(`DELETE FROM external_vaccinations WHERE ext_appt_id = $1 AND user_id = $2`, [id, userId]);
    const saved = [];
    for (const r of rows)
      saved.push(
        await queryOne(
          `INSERT INTO external_vaccinations (user_id, ext_appt_id, clinic_name, pet_name, species, vaccine_name, vaccinated_at, next_due_date, pet_key)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
          [userId, id, appt.clinic_name, appt.pet_name, appt.species, r.name, at, r.next, appt.pet_key],
        ),
      );
    return { status: "done", vaccinations: saved };
  });
}

// ---------------- external vaccine history ----------------

export function listExternalVaccinations(userId: number) {
  return outside(() => query(`SELECT * FROM external_vaccinations WHERE user_id = $1 ORDER BY vaccinated_at DESC, ext_vacc_id DESC`, [userId]));
}

/** A vaccine given at an outside clinic, added without an appointment (e.g. from an old vaccine book). */
export async function createExternalVaccination(userId: number, b: Record<string, unknown>) {
  const at = realDate(b.vaccinated_at, "วันที่ฉีด");
  const next = b.next_due_date ? realDate(b.next_due_date, "กำหนดเข็มถัดไป") : null;
  if (next && next <= at) throw badRequest("กำหนดเข็มถัดไปต้องหลังวันที่ฉีด");
  const petKey = optPetKey(b.pet_key);
  await checkPetKey(userId, petKey);
  return outside(() =>
    queryOne(
      `INSERT INTO external_vaccinations (user_id, clinic_name, pet_name, species, vaccine_name, vaccinated_at, next_due_date, note, pet_key)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
      [userId, reqClip(b.clinic_name, 150, "ชื่อคลินิก"), reqClip(b.pet_name, 100, "ชื่อสัตว์เลี้ยง"), optSpecies(b.species),
        reqClip(b.vaccine_name, 150, "ชื่อวัคซีน"), at, next, clip(b.note, 1000, "หมายเหตุ"), petKey],
    ),
  );
}

export async function deleteExternalVaccination(userId: number, id: number) {
  const row = await outside(() => queryOne(`DELETE FROM external_vaccinations WHERE ext_vacc_id = $1 AND user_id = $2 RETURNING 1`, [id, userId]));
  if (!row) throw notFound("ไม่พบรายการวัคซีน");
  return { ok: true };
}

// ---------------- slip photos ----------------

export const MAX_SLIP_BYTES = 10 * 1024 * 1024;

/** Stores a slip photo: EXIF orientation applied, all metadata dropped (phone photos carry GPS), ≤ 2000 px JPEG. */
export async function storeSlip(userId: number, input: Buffer) {
  if (!input.length) throw badRequest("ไฟล์ว่าง");
  if (input.length > MAX_SLIP_BYTES) throw badRequest("รูปต้องมีขนาดไม่เกิน 10 MB");
  let data: Buffer;
  try {
    const meta = await sharp(input, { failOn: "error" }).metadata();
    if (!["jpeg", "png", "webp", "heif"].includes(meta.format ?? "")) throw new Error("format");
    data = await sharp(input, { failOn: "error" }).rotate().resize({ width: 2000, height: 2000, fit: "inside", withoutEnlargement: true }).jpeg({ quality: 85, mozjpeg: true }).toBuffer();
  } catch {
    throw badRequest("รองรับเฉพาะรูป JPG, PNG หรือ WebP");
  }
  const row = await outside(() =>
    queryOne<{ slip_id: number }>(`INSERT INTO external_slips (user_id, mime, data) VALUES ($1, 'image/jpeg', $2) RETURNING slip_id`, [userId, data]),
  );
  return { slip_id: row!.slip_id, data };
}

export function getSlip(userId: number, slipId: number) {
  return outside(() => queryOne<{ mime: string; data: Buffer }>(`SELECT mime, data FROM external_slips WHERE slip_id = $1 AND user_id = $2`, [slipId, userId]));
}

// ---------------- one list for every clinic ----------------

/**
 * Every appointment of the owner in one list: each linked clinic in the system (read inside that
 * clinic, through that clinic's owners record) plus the outside clinics they recorded themselves.
 * Each row says where it is (source + clinic_name). Also the names to suggest in the form.
 */
export async function unifiedAppointments(userId: number) {
  const links = await ownerLinks(userId);
  const [perClinic, external, extNames, inSystem] = await Promise.all([
    Promise.all(
      links.map((link) =>
        runAsClinic(link.clinic_id, async () => {
          const [appts, pets] = await Promise.all([
            query<any>(
              `SELECT a.appointment_id, a.appointment_at, a.type, a.status, a.reason, p.name AS pet_name, p.species, u.full_name AS doctor_name
                 FROM appointments a JOIN pets p ON p.pet_id = a.pet_id LEFT JOIN users u ON u.user_id = a.doctor_id
                WHERE p.owner_id = $1 AND a.appointment_at >= now() - interval '365 days'
                ORDER BY a.appointment_at`,
              [link.owner_id],
            ),
            query<{ name: string; species: string }>(`SELECT name, species FROM pets WHERE owner_id = $1 AND NOT is_deceased ORDER BY pet_id`, [link.owner_id]),
          ]);
          return { link, appts, pets };
        }),
      ),
    ),
    listExternalAppointments(userId),
    outside(() =>
      query<{ clinic_name: string; clinic_phone: string | null }>(
        `SELECT DISTINCT ON (lower(clinic_name)) clinic_name, clinic_phone
           FROM (SELECT clinic_name, clinic_phone, created_at FROM external_appointments WHERE user_id = $1
                 UNION ALL SELECT clinic_name, NULL, created_at FROM external_vaccinations WHERE user_id = $1) x
          ORDER BY lower(clinic_name), clinic_phone IS NULL, created_at DESC`,
        [userId],
      ),
    ),
    systemClinics(),
  ]);

  const items = [
    ...perClinic.flatMap(({ link, appts }) =>
      appts.map((a) => ({
        key: `c${link.clinic_id}-${a.appointment_id}`,
        source: "clinic" as const,
        id: a.appointment_id,
        clinic_id: link.clinic_id,
        clinic_name: link.clinic_name,
        pet_name: a.pet_name,
        species: a.species,
        appointment_at: a.appointment_at,
        has_time: true,
        type: a.type,
        status: a.status,
        doctor_name: a.doctor_name,
        detail: a.reason,
      })),
    ),
    ...external.map((e: any) => ({
      key: `x${e.ext_appt_id}`,
      source: "external" as const,
      id: e.ext_appt_id,
      clinic_id: null,
      linked_clinic_id: e.linked_clinic_id, // a clinic in the system the owner named (018); still owner-only
      clinic_name: e.clinic_name,
      clinic_phone: e.clinic_phone,
      clinic_hn: e.clinic_hn,
      pet_name: e.pet_name,
      pet_key: e.pet_key,
      species: e.species,
      appointment_at: e.appointment_at,
      appointment_date: e.appointment_date,
      appointment_time: e.appointment_time,
      has_time: e.appointment_time != null,
      type: e.type,
      status: e.status,
      vaccines: e.vaccines,
      detail: e.note,
      slip_id: e.slip_id,
    })),
  ].sort((a, b) => new Date(a.appointment_at).getTime() - new Date(b.appointment_at).getTime());

  const petSeen = new Map<string, { name: string; species: string | null }>();
  for (const { pets } of perClinic) for (const p of pets) petSeen.set(`${p.name}|${p.species}`, p);
  for (const e of external as any[]) if (![...petSeen.values()].some((p) => p.name === e.pet_name)) petSeen.set(`${e.pet_name}|${e.species}`, { name: e.pet_name, species: e.species });

  return {
    clinics: links.map((l) => ({ clinic_id: l.clinic_id, clinic_name: l.clinic_name, province: l.province })),
    items,
    suggest: {
      clinics: extNames,
      pets: [...petSeen.values()],
      // clinics in the system: picking one ties the appointment to it (still seen by the owner only)
      system_clinics: inSystem.map((c) => ({ clinic_id: c.clinic_id, clinic_name: c.name, clinic_phone: c.phone, province: c.province })),
    },
    scan_available: scanAvailable(),
    scan_provider: slipScanProvider(), // "anthropic" | "gemini" | null — named in the privacy note
  };
}

/**
 * Which AI reads slip photos: SLIP_SCAN_PROVIDER=gemini|anthropic, or by the key that is set
 * (ANTHROPIC_API_KEY first, then GEMINI_API_KEY / GOOGLE_API_KEY). null = scan off.
 */
export function slipScanProvider(): "anthropic" | "gemini" | null {
  const want = process.env.SLIP_SCAN_PROVIDER?.trim().toLowerCase();
  const gemini = !!(process.env.GEMINI_API_KEY || process.env.GOOGLE_API_KEY);
  const anthropic = !!process.env.ANTHROPIC_API_KEY;
  if (want === "gemini") return gemini ? "gemini" : null;
  if (want === "anthropic") return anthropic ? "anthropic" : null;
  return anthropic ? "anthropic" : gemini ? "gemini" : null;
}
export const scanAvailable = () => slipScanProvider() !== null;

// ---------------- reminders ----------------

const thDate = (d: string) => new Date(`${d}T00:00:00+07:00`).toLocaleDateString("th-TH", { timeZone: "Asia/Bangkok", weekday: "short", day: "numeric", month: "short", year: "numeric" });
/** How a reminder labels an owner-recorded appointment: an outside clinic, or one in the system (018). */
const whose = (clinicId: number | null) => (clinicId == null ? "คลินิกภายนอก" : "นัดที่บันทึกเอง");
const TYPE: Record<string, string> = { checkup: "ตรวจรักษา", vaccine: "ฉีดวัคซีน", followup: "ติดตามอาการ", surgery: "ผ่าตัด/หัตถการ", grooming: "อาบน้ำตัดขน" };

/**
 * Owner's own outside-clinic appointments:
 *  - before: in-app + push reminder within the owner's lead time (24 h / 3 h before the time; a
 *    date-only appointment counts from 09:00). Same on/off setting as clinic reminders. No e-mail:
 *    the system sends e-mail on behalf of clinics in the system, not of outside clinics.
 *  - after the date: one "did you go?" asking them to record the outcome (and vaccines given).
 * Titles always name the outside clinic. `userId` limits it to one account.
 */
export async function sendExternalReminders(userId: number | null = null) {
  let sent = 0;
  const due = await outside(() =>
    query<{ ext_appt_id: number; user_id: number; clinic_id: number | null; clinic_name: string; pet_name: string; appointment_date: string; appointment_time: string | null; type: string; vaccines: string[] }>(
      `SELECT e.ext_appt_id, e.user_id, e.clinic_id, e.clinic_name, e.pet_name, e.appointment_date, to_char(e.appointment_time, 'HH24:MI') AS appointment_time, e.type, e.vaccines
         FROM external_appointments e JOIN users u ON u.user_id = e.user_id
        WHERE e.status = 'scheduled' AND e.reminded_at IS NULL AND u.is_active
          AND COALESCE((u.notify_prefs->>'appointment_reminder')::boolean, true)
          AND ((e.appointment_date + COALESCE(e.appointment_time, '09:00'::time)) AT TIME ZONE 'Asia/Bangkok') > now()
          AND ((e.appointment_date + COALESCE(e.appointment_time, '09:00'::time)) AT TIME ZONE 'Asia/Bangkok')
              <= now() + make_interval(hours => CASE WHEN u.notify_prefs->>'reminder_hours' = '3' THEN 3 ELSE 24 END)
          AND ($1::int IS NULL OR e.user_id = $1)`,
      [userId],
    ),
  );
  for (const e of due) {
    const claimed = await outside(() => queryOne(`UPDATE external_appointments SET reminded_at = now() WHERE ext_appt_id = $1 AND reminded_at IS NULL RETURNING 1`, [e.ext_appt_id]));
    if (!claimed) continue;
    const what = e.vaccines.length ? e.vaccines.join(", ") : TYPE[e.type] ?? e.type;
    await notifyUser(e.user_id, {
      kind: "appointment_reminder",
      title: `เตือนนัด: ${e.pet_name} ที่ ${e.clinic_name} (${whose(e.clinic_id)})`,
      body: `${thDate(e.appointment_date)}${e.appointment_time ? ` ${e.appointment_time} น.` : ""} · ${what}`,
      link: `/portal/appointments?ext=${e.ext_appt_id}`,
      refType: "external_appointment",
      refId: e.ext_appt_id,
    });
    sent++;
  }

  const past = await outside(() =>
    query<{ ext_appt_id: number; user_id: number; clinic_id: number | null; clinic_name: string; pet_name: string; appointment_date: string }>(
      `SELECT e.ext_appt_id, e.user_id, e.clinic_id, e.clinic_name, e.pet_name, e.appointment_date
         FROM external_appointments e JOIN users u ON u.user_id = e.user_id
        WHERE e.status = 'scheduled' AND e.followup_asked_at IS NULL AND u.is_active
          AND e.appointment_date < (now() AT TIME ZONE 'Asia/Bangkok')::date
          AND e.appointment_date >= (now() AT TIME ZONE 'Asia/Bangkok')::date - 30
          AND ($1::int IS NULL OR e.user_id = $1)`,
      [userId],
    ),
  );
  for (const e of past) {
    const claimed = await outside(() => queryOne(`UPDATE external_appointments SET followup_asked_at = now() WHERE ext_appt_id = $1 AND followup_asked_at IS NULL RETURNING 1`, [e.ext_appt_id]));
    if (!claimed) continue;
    await notifyUser(e.user_id, {
      kind: "external_followup",
      title: `${e.pet_name} ไปตามนัดที่ ${e.clinic_name} แล้วหรือยัง?`,
      body: `นัดวันที่ ${thDate(e.appointment_date)} (${whose(e.clinic_id)}) — กดเพื่อบันทึกผล และวัคซีนที่ได้รับ`,
      link: `/portal/appointments?ext=${e.ext_appt_id}`,
      refType: "external_appointment",
      refId: e.ext_appt_id,
    });
    sent++;
  }
  return sent;
}
