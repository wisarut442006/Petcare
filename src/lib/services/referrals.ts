import "server-only";
import { createHash, randomBytes } from "node:crypto";
import { ApiError, badRequest, conflict, notFound } from "../api";
import type { AuthUser } from "../auth";
import { query, queryOne, runAsClinic, runOutsideClinic, withTransaction } from "../db";
import { notifyClinic, notifyUser } from "./notifications";
import { linkReferral } from "./ownerPets";

// ใบส่งตัว / ย้ายประวัติ — see db/migrations/007_referrals_notifications.sql for the model.
// Referrals span clinics, so every query here runs outside the clinic context and filters by
// clinic explicitly. A clinic's own tables (pets, visits…) are read inside that clinic's context.

export const REFERRAL_TTL_DAYS = 30;
const ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"; // Crockford base32: no I, L, O, U
const MAX_FAILS_PER_USER = 10; // per 15 minutes
const MAX_FAILS_PER_CLINIC = 30; // per hour

export const formatCode = (c: string) => `${c.slice(0, 4)}-${c.slice(4, 8)}`;

function newCode() {
  const b = randomBytes(8);
  return Array.from(b, (x) => ALPHABET[x & 31]).join("");
}

/** Accepts "abcd-efgh", "ABCDEFGH", or a pasted verification URL; maps look-alikes (O→0, I/L→1). */
export function normalizeCode(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const fromUrl = input.match(/\/verify\/([^/?#\s]+)/i);
  const raw = (fromUrl ? decodeURIComponent(fromUrl[1]) : input).toUpperCase().replace(/[\s-]/g, "").replace(/O/g, "0").replace(/[IL]/g, "1");
  if (raw.length !== 8 || [...raw].some((ch) => !ALPHABET.includes(ch))) return null;
  return raw;
}

export function verifyUrl(code: string) {
  const base = (process.env.APP_URL || "http://localhost:3000").replace(/\/$/, "");
  return `${base}/verify/${formatCode(code)}`;
}

// ---------------------------------------------------------------------
// Snapshot: everything the owner can see about the pet, made by the clinic. No billing, no
// internal notes, no clinical working notes (HPI, differentials), no pet.notes.
// ---------------------------------------------------------------------
export type SnapshotFile = {
  n: number;
  category: string;
  label: string | null;
  caption: string | null;
  taken_at: string;
  mime: string;
  storage_key?: string;
  thumb_key?: string | null;
  has_thumb?: boolean;
};
export type Snapshot = {
  version: 1;
  issued_at: string;
  source_clinic: { name: string; phone: string | null; address: string | null; province: string | null };
  pet: Record<string, unknown> & { name: string; species: string; microchip: string | null; allergies: string | null };
  owner: { full_name: string; phone: string; email: string | null };
  visits: Record<string, unknown>[];
  vaccinations: Record<string, unknown>[];
  files: SnapshotFile[];
};

/** Must run inside the source clinic's context. */
async function buildSnapshot(petId: number) {
  const pet = await queryOne<any>(
    `SELECT p.pet_id, p.owner_id, p.name, p.species, p.breed, p.sex, p.neutered, p.birth_date, p.weight_kg, p.color, p.microchip,
            p.allergies, p.is_deceased, o.full_name AS owner_name, o.phone AS owner_phone, o.email AS owner_email, o.user_id AS owner_user_id
       FROM pets p JOIN owners o ON o.owner_id = p.owner_id WHERE p.pet_id = $1`,
    [petId],
  );
  if (!pet) throw notFound("ไม่พบสัตว์เลี้ยง");
  const [clinic, visits, vaccinations, files] = await Promise.all([
    queryOne<any>(`SELECT name, phone, address, province FROM clinics`),
    query(
      `SELECT v.visit_date, v.chief_complaint, d.full_name AS doctor_name,
              t.symptoms, t.examination, t.diagnosis, t.procedures, t.plan, t.advice,
              t.weight_kg, t.temperature_c, t.heart_rate, t.respiratory_rate,
              COALESCE((SELECT json_agg(json_build_object('name', m.name, 'quantity', pr.quantity, 'unit', m.unit, 'dosage', pr.dosage,
                                                          'route', pr.route, 'frequency', pr.frequency, 'duration_days', pr.duration_days)
                                        ORDER BY pr.prescription_id)
                          FROM prescriptions pr JOIN medicines m ON m.medicine_id = pr.medicine_id
                         WHERE pr.treatment_id = t.treatment_id), '[]') AS prescriptions
         FROM visits v
         JOIN treatments t ON t.visit_id = v.visit_id
         LEFT JOIN users d ON d.user_id = COALESCE(t.vet_id, v.doctor_id)
        WHERE v.pet_id = $1 AND v.status <> 'CANCELLED'
        ORDER BY v.visit_date DESC, v.visit_id DESC`,
      [petId],
    ),
    query(
      `SELECT va.vaccine_name, va.dose_no, va.vaccinated_at, va.next_due_date, u.full_name AS vet_name, va.notes
         FROM vaccinations va LEFT JOIN users u ON u.user_id = va.vet_id
        WHERE va.pet_id = $1 ORDER BY va.vaccinated_at DESC`,
      [petId],
    ),
    query<any>(
      `SELECT category, label, caption, taken_at, mime, storage_key, thumb_key
         FROM medical_files WHERE pet_id = $1 AND owner_visible AND deleted_at IS NULL
        ORDER BY taken_at DESC, file_id DESC`,
      [petId],
    ),
  ]);
  const snapshot: Snapshot = {
    version: 1,
    issued_at: new Date().toISOString(),
    source_clinic: clinic,
    pet: {
      name: pet.name, species: pet.species, breed: pet.breed, sex: pet.sex, neutered: pet.neutered, birth_date: pet.birth_date,
      weight_kg: pet.weight_kg, color: pet.color, microchip: pet.microchip, allergies: pet.allergies, is_deceased: pet.is_deceased,
    },
    owner: { full_name: pet.owner_name, phone: pet.owner_phone, email: pet.owner_email },
    visits,
    vaccinations,
    files: files.map((f, i) => ({ n: i + 1, ...f })),
  };
  return { snapshot, pet };
}

const sha = (s: string) => createHash("sha256").update(s).digest("hex");

/** The snapshot as clients see it: storage keys stay on the server. */
export function publicSnapshot(s: Snapshot): Snapshot {
  return { ...s, files: s.files.map(({ storage_key: _k, thumb_key, ...f }) => ({ ...f, has_thumb: !!thumb_key })) };
}

async function logEvent(referralId: number, event: string, by: { clinicId?: number | null; userId?: number | null }, detail?: unknown) {
  await runOutsideClinic(() =>
    query(`INSERT INTO referral_events (referral_id, event, clinic_id, user_id, detail) VALUES ($1,$2,$3,$4,$5)`, [
      referralId, event, by.clinicId ?? null, by.userId ?? null, detail === undefined ? null : JSON.stringify(detail),
    ]),
  );
}

/** Lazily marks overdue pending referrals as expired (nobody is notified; it shows as a status). */
export async function expireDue() {
  const rows = await runOutsideClinic(() =>
    query<{ referral_id: number }>(`UPDATE referrals SET status = 'expired' WHERE status = 'pending' AND expires_at <= now() RETURNING referral_id`),
  );
  for (const r of rows) await logEvent(r.referral_id, "expired", {});
}

// ---------------------------------------------------------------------
// Issue
// ---------------------------------------------------------------------
export async function issueReferral(a: { clinicId: number; petId: number; via: "owner" | "clinic"; issuedBy: number }) {
  const { snapshot, pet } = await runAsClinic(a.clinicId, () => buildSnapshot(a.petId));
  const json = JSON.stringify(snapshot);
  // content fingerprint (not the issue time): re-issuing unchanged history gives the same hash,
  // which is how a clinic is stopped from importing the same set twice
  const hash = sha(`${a.clinicId}|${pet.pet_id}|${JSON.stringify({ ...snapshot, issued_at: null })}`);
  let row: { referral_id: number; code: string; expires_at: string } | null = null;
  for (let i = 0; i < 5 && !row; i++) {
    try {
      row = await runOutsideClinic(() =>
        queryOne<{ referral_id: number; code: string; expires_at: string }>(
          `INSERT INTO referrals (code, issued_via, source_clinic_id, source_pet_id, source_owner_id, owner_user_id, issued_by,
                                  pet_name, species, owner_name, snapshot, snapshot_sha256, expires_at)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12, now() + make_interval(days => $13))
           RETURNING referral_id, code, expires_at`,
          [newCode(), a.via, a.clinicId, pet.pet_id, pet.owner_id, pet.owner_user_id, a.issuedBy, pet.name, pet.species, pet.owner_name,
           json, hash, REFERRAL_TTL_DAYS],
        ),
      );
    } catch (e) {
      if ((e as { code?: string }).code !== "23505") throw e; // code collision → try another
    }
  }
  if (!row) throw new Error("could not allocate a referral code");
  await logEvent(row.referral_id, "issued", { clinicId: a.via === "clinic" ? a.clinicId : null, userId: a.issuedBy }, { via: a.via });

  const code = formatCode(row.code);
  if (a.via === "clinic" && pet.owner_user_id) {
    await notifyUser(pet.owner_user_id, {
      kind: "referral_received",
      title: `ใบส่งตัวของ ${pet.name} พร้อมแล้ว`,
      body: `${snapshot.source_clinic.name} ออกใบส่งตัวให้ · รหัส ${code} · ใช้ได้ ${REFERRAL_TTL_DAYS} วัน`,
      link: "/portal/referrals",
      refType: "referral",
      refId: row.referral_id,
    });
    await logEvent(row.referral_id, "sent_to_owner", { clinicId: a.clinicId, userId: a.issuedBy });
  }
  if (a.via === "owner") {
    await notifyClinic(a.clinicId, {
      kind: "referral_out",
      title: `เจ้าของขอย้ายประวัติของ ${pet.name}`,
      body: `${pet.owner_name} ออกใบส่งตัวจากแอป · รหัส ${code}`,
      link: "/referrals?tab=out",
      refType: "referral",
      refId: row.referral_id,
    });
  }
  return { referral_id: row.referral_id, code, expires_at: row.expires_at, verify_url: verifyUrl(row.code) };
}

// ---------------------------------------------------------------------
// Read
// ---------------------------------------------------------------------
type Row = {
  referral_id: number;
  code: string;
  issued_via: "owner" | "clinic";
  source_clinic_id: number;
  source_pet_id: number;
  owner_user_id: number | null;
  pet_name: string;
  species: string;
  owner_name: string;
  snapshot: Snapshot;
  snapshot_sha256: string;
  status: "pending" | "accepted" | "rejected" | "expired";
  created_at: string;
  expires_at: string;
  claimed_clinic_id: number | null;
  claimed_at: string | null;
  target_pet_id: number | null;
  decided_at: string | null;
  reject_reason: string | null;
  source_clinic_name: string;
  claimed_clinic_name: string | null;
};

const SELECT = `SELECT r.*, sc.name AS source_clinic_name, cc.name AS claimed_clinic_name
                  FROM referrals r JOIN clinics sc ON sc.clinic_id = r.source_clinic_id
                  LEFT JOIN clinics cc ON cc.clinic_id = r.claimed_clinic_id`;

export const getReferral = (id: number) => runOutsideClinic(() => queryOne<Row>(`${SELECT} WHERE r.referral_id = $1`, [id]));

/** Source clinic's view: never says which clinic claimed it; accepted shows as "transferred". */
function sourceView(r: Row) {
  return {
    referral_id: r.referral_id, code: formatCode(r.code), issued_via: r.issued_via, pet_id: r.source_pet_id, pet_name: r.pet_name,
    species: r.species, owner_name: r.owner_name, status: r.status === "accepted" ? "transferred" : r.status,
    created_at: r.created_at, expires_at: r.expires_at, decided_at: r.status === "accepted" ? r.decided_at : null,
  };
}
function receiverView(r: Row) {
  return {
    referral_id: r.referral_id, code: formatCode(r.code), issued_via: r.issued_via, pet_name: r.pet_name, species: r.species,
    owner_name: r.owner_name, owner_phone: r.snapshot.owner.phone, source_clinic_name: r.source_clinic_name, status: r.status,
    created_at: r.created_at, expires_at: r.expires_at, claimed_at: r.claimed_at, decided_at: r.decided_at, target_pet_id: r.target_pet_id,
    reject_reason: r.reject_reason,
  };
}
function ownerView(r: Row) {
  return {
    referral_id: r.referral_id, code: formatCode(r.code), issued_via: r.issued_via, pet_name: r.pet_name, species: r.species,
    source_clinic_name: r.source_clinic_name, status: r.status, created_at: r.created_at, expires_at: r.expires_at,
    claimed_clinic_name: r.claimed_clinic_name, claimed_at: r.claimed_at, decided_at: r.decided_at, reject_reason: r.reject_reason,
    verify_url: verifyUrl(r.code),
  };
}

export async function listForClinic(clinicId: number, dir: "in" | "out") {
  await expireDue();
  const rows = await runOutsideClinic(() =>
    query<Row>(
      dir === "out"
        ? `${SELECT} WHERE r.source_clinic_id = $1 ORDER BY r.created_at DESC LIMIT 200`
        : `${SELECT} WHERE r.claimed_clinic_id = $1 ORDER BY (r.status = 'pending') DESC, r.claimed_at DESC LIMIT 200`,
      [clinicId],
    ),
  );
  return dir === "out" ? rows.map(sourceView) : rows.map(receiverView);
}

export async function listForOwner(userId: number) {
  await expireDue();
  const rows = await runOutsideClinic(() => query<Row>(`${SELECT} WHERE r.owner_user_id = $1 ORDER BY r.created_at DESC LIMIT 100`, [userId]));
  return rows.map(ownerView);
}

/** Who may read a referral (PDF, files): its source clinic, the clinic that claimed it, the owner. */
export function canRead(r: Row, user: AuthUser) {
  const staff = user.roles.some((x) => x !== "OWNER");
  if (staff) return user.clinicId === r.source_clinic_id || user.clinicId === r.claimed_clinic_id;
  return r.owner_user_id != null && r.owner_user_id === user.userId;
}

export async function readableReferral(id: number, user: AuthUser) {
  const r = await getReferral(id);
  if (!r || !canRead(r, user)) throw notFound("ไม่พบใบส่งตัว");
  return r;
}

/** Detail for a staff member of the source or receiving clinic. */
export async function detailForClinic(id: number, user: AuthUser) {
  await expireDue();
  const r = await readableReferral(id, user);
  if (user.clinicId === r.source_clinic_id) return { ...sourceView(r), direction: "out" as const };
  const suggestions = r.status === "pending" ? await runAsClinic(r.claimed_clinic_id!, () => suggestPets(r.snapshot)) : [];
  return { ...receiverView(r), direction: "in" as const, snapshot: publicSnapshot(r.snapshot), suggestions };
}

export async function detailForOwner(id: number, user: AuthUser) {
  await expireDue();
  const r = await readableReferral(id, user);
  return { ...ownerView(r), snapshot: publicSnapshot(r.snapshot) };
}

/** Pets of the receiving clinic that look like the referred animal. Runs inside that clinic. */
async function suggestPets(s: Snapshot) {
  const digits = (s.owner.phone ?? "").replace(/\D/g, "");
  return query(
    `SELECT p.pet_id, p.name, p.species, p.breed, p.microchip, o.owner_id, o.full_name AS owner_name, o.hn, o.phone,
            CASE WHEN $1::text IS NOT NULL AND p.microchip = $1 THEN 'microchip'
                 WHEN lower(p.name) = lower($3) THEN 'phone_name'
                 ELSE 'phone' END AS reason
       FROM pets p JOIN owners o ON o.owner_id = p.owner_id
      WHERE ($1::text IS NOT NULL AND p.microchip = $1)
         OR ($2 <> '' AND regexp_replace(o.phone, '\\D', '', 'g') = $2)
      ORDER BY (CASE WHEN $1::text IS NOT NULL AND p.microchip = $1 THEN 0 WHEN lower(p.name) = lower($3) THEN 1 ELSE 2 END), p.pet_id DESC
      LIMIT 10`,
    [s.pet.microchip || null, digits, s.pet.name],
  );
}

// ---------------------------------------------------------------------
// Receive: enter code → accept / reject
// ---------------------------------------------------------------------
async function throttle(clinicId: number, userId: number) {
  const c = await runOutsideClinic(() =>
    queryOne<{ by_user: number; by_clinic: number }>(
      `SELECT count(*) FILTER (WHERE user_id = $2 AND attempted_at > now() - interval '15 minutes')::int AS by_user,
              count(*)::int AS by_clinic
         FROM referral_code_attempts WHERE clinic_id = $1 AND NOT ok AND attempted_at > now() - interval '1 hour'`,
      [clinicId, userId],
    ),
  );
  if (c!.by_user >= MAX_FAILS_PER_USER || c!.by_clinic >= MAX_FAILS_PER_CLINIC)
    throw new ApiError(429, "กรอกรหัสผิดหลายครั้งเกินไป กรุณารอสักครู่แล้วลองใหม่");
}
const recordAttempt = (clinicId: number, userId: number, ok: boolean) =>
  runOutsideClinic(() => query(`INSERT INTO referral_code_attempts (clinic_id, user_id, ok) VALUES ($1,$2,$3)`, [clinicId, userId, ok]));

export async function claimByCode(input: unknown, clinicId: number, userId: number) {
  const code = normalizeCode(input);
  if (!code) throw badRequest("รหัสใบส่งตัวต้องมี 8 ตัว เช่น 7KQ2-M9XD");
  await throttle(clinicId, userId);
  await expireDue();
  const r = await runOutsideClinic(() => queryOne<Row>(`${SELECT} WHERE r.code = $1`, [code]));
  await recordAttempt(clinicId, userId, !!r);
  if (!r) throw notFound("ไม่พบรหัสใบส่งตัวนี้ — ตรวจตัวอักษรอีกครั้ง");
  if (r.source_clinic_id === clinicId) throw badRequest("ใบส่งตัวนี้ออกโดยคลินิกนี้เอง");
  if (r.claimed_clinic_id === clinicId) return { referral_id: r.referral_id, already: true };
  if (r.status === "expired") throw new ApiError(410, "รหัสนี้หมดอายุแล้ว — ให้เจ้าของออกใบส่งตัวใหม่");
  if (r.claimed_clinic_id != null || r.status !== "pending") throw conflict("รหัสนี้ถูกใช้ไปแล้ว");
  const dup = await runOutsideClinic(() =>
    queryOne(`SELECT 1 FROM referrals WHERE claimed_clinic_id = $1 AND status = 'accepted' AND snapshot_sha256 = $2`, [clinicId, r.snapshot_sha256]),
  );
  if (dup) throw conflict("ประวัติชุดนี้เคยนำเข้าคลินิกนี้แล้ว");

  const ok = await runOutsideClinic(() =>
    queryOne(
      `UPDATE referrals SET claimed_clinic_id = $2, claimed_at = now(), claimed_by = $3
        WHERE referral_id = $1 AND claimed_clinic_id IS NULL AND status = 'pending' AND expires_at > now() RETURNING referral_id`,
      [r.referral_id, clinicId, userId],
    ),
  );
  if (!ok) throw conflict("รหัสนี้ถูกใช้ไปแล้ว");
  await logEvent(r.referral_id, "claimed", { clinicId, userId });
  await notifyClinic(clinicId, {
    kind: "referral_incoming",
    title: `มีประวัติเข้ามา: ${r.pet_name}`,
    body: `${r.owner_name} · จาก ${r.source_clinic_name} · รหัส ${formatCode(r.code)}`,
    link: `/referrals?open=${r.referral_id}`,
    refType: "referral",
    refId: r.referral_id,
  });
  return { referral_id: r.referral_id, already: false };
}

async function pendingHere(id: number, clinicId: number) {
  await expireDue();
  const r = await getReferral(id);
  if (!r || r.claimed_clinic_id !== clinicId) throw notFound("ไม่พบใบส่งตัว");
  if (r.status === "expired") throw new ApiError(410, "ใบส่งตัวนี้หมดอายุแล้ว");
  if (r.status !== "pending") throw conflict("ใบส่งตัวนี้ดำเนินการไปแล้ว");
  return r;
}

/** Creates the owner (matched by phone) and the pet at the receiving clinic. Runs inside that clinic. */
async function createFromSnapshot(r: Row) {
  const s = r.snapshot;
  const digits = (s.owner.phone ?? "").replace(/\D/g, "");
  return withTransaction(async (c) => {
    const found = digits
      ? (await c.query<{ owner_id: number; user_id: number | null }>(
          `SELECT owner_id, user_id FROM owners WHERE regexp_replace(phone, '\\D', '', 'g') = $1 ORDER BY owner_id DESC`,
          [digits],
        )).rows
      : [];
    let owner = found.length === 1 ? found[0] : null;
    if (!owner) {
      owner = (await c.query<{ owner_id: number; user_id: number | null }>(
        `INSERT INTO owners (full_name, phone, email) VALUES ($1,$2,$3) RETURNING owner_id, user_id`,
        [s.owner.full_name, s.owner.phone, s.owner.email],
      )).rows[0];
    }
    // the owner shared this from their own account → link it here too, unless already linked in this clinic
    if (r.owner_user_id && owner.user_id == null) {
      const taken = await c.query(`SELECT 1 FROM owners WHERE user_id = $1`, [r.owner_user_id]);
      if (!taken.rowCount) await c.query(`UPDATE owners SET user_id = $2 WHERE owner_id = $1`, [owner.owner_id, r.owner_user_id]);
    }
    const chip = s.pet.microchip && !(await c.query(`SELECT 1 FROM pets WHERE microchip = $1`, [s.pet.microchip])).rowCount ? s.pet.microchip : null;
    const p = s.pet as any;
    const pet = await c.query<{ pet_id: number }>(
      `INSERT INTO pets (owner_id, name, species, breed, sex, neutered, birth_date, weight_kg, color, microchip, allergies)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING pet_id`,
      [owner.owner_id, p.name, p.species, p.breed ?? null, p.sex ?? "unknown", !!p.neutered, p.birth_date ?? null, p.weight_kg ?? null,
       p.color ?? null, chip, p.allergies ?? null],
    );
    return pet.rows[0].pet_id;
  });
}

export async function acceptReferral(id: number, clinicId: number, userId: number, target: { petId: number | null; createNew: boolean }) {
  const r = await pendingHere(id, clinicId);
  let petId: number;
  if (target.createNew) {
    petId = await runAsClinic(clinicId, () => createFromSnapshot(r));
  } else {
    if (!target.petId) throw badRequest("เลือกสัตว์ที่จะผูก หรือเลือกสร้างข้อมูลใหม่");
    const pet = await runAsClinic(clinicId, () => queryOne(`SELECT pet_id FROM pets WHERE pet_id = $1`, [target.petId]));
    if (!pet) throw notFound("ไม่พบสัตว์เลี้ยงในคลินิกนี้");
    petId = target.petId;
  }
  const ok = await runOutsideClinic(() =>
    queryOne(
      `UPDATE referrals SET status = 'accepted', target_pet_id = $3, decided_at = now(), decided_by = $4
        WHERE referral_id = $1 AND claimed_clinic_id = $2 AND status = 'pending' RETURNING referral_id`,
      [id, clinicId, petId, userId],
    ),
  );
  if (!ok) throw conflict("ใบส่งตัวนี้ดำเนินการไปแล้ว");
  await logEvent(id, "accepted", { clinicId, userId }, { pet_id: petId, created: target.createNew });
  // the owner's app shows both records as one animal (owner's view only; nothing goes to either clinic)
  await linkReferral(r.source_pet_id, petId);
  if (r.owner_user_id)
    await notifyUser(r.owner_user_id, {
      kind: "referral_accepted",
      title: `${r.claimed_clinic_name ?? "คลินิกปลายทาง"} รับประวัติของ ${r.pet_name} แล้ว`,
      body: `รหัส ${formatCode(r.code)}`,
      link: "/portal/referrals",
      refType: "referral",
      refId: id,
    });
  return { referral_id: id, pet_id: petId };
}

export async function rejectReferral(id: number, clinicId: number, userId: number, reason: string | null) {
  const r = await pendingHere(id, clinicId);
  const ok = await runOutsideClinic(() =>
    queryOne(
      `UPDATE referrals SET status = 'rejected', reject_reason = $3, decided_at = now(), decided_by = $4
        WHERE referral_id = $1 AND claimed_clinic_id = $2 AND status = 'pending' RETURNING referral_id`,
      [id, clinicId, reason, userId],
    ),
  );
  if (!ok) throw conflict("ใบส่งตัวนี้ดำเนินการไปแล้ว");
  await logEvent(id, "rejected", { clinicId, userId }, { reason });
  if (r.owner_user_id)
    await notifyUser(r.owner_user_id, {
      kind: "referral_rejected",
      title: `${r.claimed_clinic_name ?? "คลินิกปลายทาง"} ไม่รับประวัติของ ${r.pet_name}`,
      body: reason ? `เหตุผล: ${reason}` : "ติดต่อคลินิกเพื่อสอบถามเพิ่มเติม",
      link: "/portal/referrals",
      refType: "referral",
      refId: id,
    });
  return { ok: true };
}

/** Accepted referrals linked to one of the receiving clinic's pets ("รับมาจาก…"). */
export async function importedForPet(clinicId: number, petId: number) {
  const rows = await runOutsideClinic(() =>
    query<Row>(`${SELECT} WHERE r.claimed_clinic_id = $1 AND r.target_pet_id = $2 AND r.status = 'accepted' ORDER BY r.decided_at DESC`, [
      clinicId,
      petId,
    ]),
  );
  return rows.map((r) => ({ referral_id: r.referral_id, code: formatCode(r.code), source_clinic_name: r.source_clinic_name, decided_at: r.decided_at,
                            snapshot: publicSnapshot(r.snapshot) }));
}

// ---------------------------------------------------------------------
// Public verification (QR on the PDF)
// ---------------------------------------------------------------------
export async function verifyPublic(input: unknown) {
  const code = normalizeCode(input);
  if (!code) return { valid: false as const };
  await expireDue();
  const r = await runOutsideClinic(() => queryOne<Row>(`${SELECT} WHERE r.code = $1`, [code]));
  if (!r) return { valid: false as const };
  await logEvent(r.referral_id, "verified", {});
  return {
    valid: true as const,
    code: formatCode(r.code),
    source_clinic_name: r.source_clinic_name,
    pet_name: r.pet_name,
    species: r.species,
    issued_at: r.created_at,
    expires_at: r.expires_at,
    status: r.status,
    fingerprint: r.snapshot_sha256.slice(0, 16).toUpperCase(),
  };
}
