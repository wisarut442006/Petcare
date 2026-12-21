import "server-only";
import { badRequest, notFound, oneOf, optStr, reqDate, reqStr } from "../api";
import { query, queryOne, runAsClinic, runOutsideClinic } from "../db";
import { notifyUser } from "./notifications";
import { weightHistory } from "./petWeights";

// A pet owner's animals across every record they have (db/migrations/014_owner_pets_links.sql):
// each clinic's own pets row ("p<pet_id>") and pets they added themselves ("h<home_pet_id>").
// Records the owner links are one animal: shown together (one weight chart, one history).
// Everything here runs outside the clinic context, filtered by the owner's user_id. Clinic data is
// only READ, inside that clinic's context, and nothing is ever copied to or shown to a clinic.

const outside = runOutsideClinic;
const SPECIES = ["dog", "cat", "rabbit", "bird", "other"] as const;
const SEX = ["male", "female", "unknown"] as const;

export type PetRef = {
  key: string; // p<pet_id> | h<home_pet_id>
  kind: "clinic" | "home";
  pet_id: number | null;
  home_pet_id: number | null;
  clinic_id: number | null;
  clinic_name: string | null; // null = added by the owner (home)
  name: string;
  species: string;
  breed: string | null;
  sex: string;
  neutered: boolean;
  birth_date: string | null;
  color: string | null;
  note: string | null;
  is_deceased: boolean;
  /** the owner's own photo of this record (016), as a cache-busting version; null = none */
  photo_version: string | null;
};

/** Same name for matching: case, spaces and dots ignored. */
export const petNameKey = (s: string) => s.toLowerCase().replace(/[\s.]+/g, "");
const pair = (a: string, b: string): [string, string] => (a < b ? [a, b] : [b, a]);

/** The owner's photo version of the record named by the SQL expression `key` (user is $1). */
const PHOTO_VERSION = (key: string) =>
  `(SELECT floor(extract(epoch FROM ph.updated_at) * 1000)::bigint FROM owner_pet_photos ph WHERE ph.user_id = $1 AND ph.pet_key = ${key}) AS photo_version`;

/** Every record of the owner's pets: clinic records (active clinics the account is linked to) + home ones. */
export function ownerPetRefs(userId: number): Promise<PetRef[]> {
  return outside(async () => {
    const [clinic, home] = await Promise.all([
      query<PetRef>(
        `SELECT 'p' || p.pet_id AS key, 'clinic' AS kind, p.pet_id, NULL::int AS home_pet_id, o.clinic_id, c.name AS clinic_name,
                p.name, p.species, p.breed, p.sex, p.neutered, p.birth_date, p.color, NULL::text AS note, p.is_deceased,
                ${PHOTO_VERSION("'p' || p.pet_id")}
           FROM pets p JOIN owners o ON o.owner_id = p.owner_id JOIN clinics c ON c.clinic_id = o.clinic_id
          WHERE o.user_id = $1 AND c.status = 'active'
          ORDER BY p.pet_id`,
        [userId],
      ),
      query<PetRef>(
        `SELECT 'h' || home_pet_id AS key, 'home' AS kind, NULL::int AS pet_id, home_pet_id, NULL::int AS clinic_id, NULL AS clinic_name,
                name, species, breed, sex, neutered, birth_date, color, note, is_deceased,
                ${PHOTO_VERSION("'h' || home_pet_id")}
           FROM home_pets WHERE user_id = $1 ORDER BY home_pet_id`,
        [userId],
      ),
    ]);
    return [...clinic, ...home];
  });
}

/** Groups of records that are the same animal (connected by the owner's links), in record order. */
function groupsOf(refs: PetRef[], edges: { key_a: string; key_b: string }[]) {
  const parent = new Map(refs.map((r) => [r.key, r.key]));
  const find = (k: string): string => {
    let r = k;
    while (parent.get(r) !== r) r = parent.get(r)!;
    parent.set(k, r);
    return r;
  };
  for (const e of edges) {
    if (!parent.has(e.key_a) || !parent.has(e.key_b)) continue; // a record no longer theirs
    const a = find(e.key_a), b = find(e.key_b);
    if (a !== b) parent.set(b, a);
  }
  const groups = new Map<string, PetRef[]>();
  for (const r of refs) {
    const root = find(r.key);
    groups.set(root, [...(groups.get(root) ?? []), r]);
  }
  return [...groups.values()];
}

export type PetGroup = {
  key: string; // the group's main record: newest clinic record, else the home one
  keys: string[];
  name: string;
  species: string;
  members: PetRef[];
  /** the animal's photo: the main record's, else the first linked record's that has one */
  photo_key: string | null;
  photo_version: string | null;
};

function toGroup(members: PetRef[]): PetGroup {
  const main = [...members].reverse().find((m) => m.kind === "clinic") ?? members[0];
  const home = members.find((m) => m.kind === "home");
  const photo = [main, ...members].find((m) => m.photo_version != null);
  return {
    key: main.key, keys: members.map((m) => m.key), name: (home ?? main).name, species: (home ?? main).species, members,
    photo_key: photo?.key ?? null, photo_version: photo?.photo_version ?? null,
  };
}

/** Suggestion: two records in different groups with the same name and species, not turned down before. */
export type Suggestion = { a: string; b: string };

async function state(userId: number) {
  const [refs, edges, dismissed] = await Promise.all([
    ownerPetRefs(userId),
    outside(() => query<{ key_a: string; key_b: string }>(`SELECT key_a, key_b FROM pet_links WHERE user_id = $1`, [userId])),
    outside(() => query<{ key_a: string; key_b: string }>(`SELECT key_a, key_b FROM pet_match_dismissals WHERE user_id = $1`, [userId])),
  ]);
  const groups = groupsOf(refs, edges);
  const groupOf = new Map<string, number>();
  groups.forEach((g, i) => g.forEach((m) => groupOf.set(m.key, i)));
  const no = new Set(dismissed.map((d) => `${d.key_a}|${d.key_b}`));
  // one suggestion per pair of groups
  const seen = new Set<string>();
  const suggestions: Suggestion[] = [];
  for (let i = 0; i < refs.length; i++)
    for (let j = i + 1; j < refs.length; j++) {
      const x = refs[i], y = refs[j];
      const gx = groupOf.get(x.key)!, gy = groupOf.get(y.key)!;
      if (gx === gy || x.species !== y.species || petNameKey(x.name) !== petNameKey(y.name)) continue;
      if (x.is_deceased || y.is_deceased) continue;
      if (no.has(pair(x.key, y.key).join("|"))) continue;
      const gk = gx < gy ? `${gx}|${gy}` : `${gy}|${gx}`;
      if (seen.has(gk)) continue;
      seen.add(gk);
      suggestions.push({ a: x.key, b: y.key });
    }
  return { refs, groups: groups.map(toGroup), groupOf, suggestions };
}

/** The owner's pets, grouped, with link suggestions. */
export async function ownerPets(userId: number) {
  const s = await state(userId);
  return { refs: s.refs, groups: s.groups, suggestions: s.suggestions };
}

/** The group holding `key`; 404 when the record is not the owner's. */
export async function petGroup(userId: number, key: string) {
  const s = await state(userId);
  const g = s.groups.find((x) => x.keys.includes(key));
  if (!g) throw notFound("ไม่พบสัตว์เลี้ยง");
  return { group: g, all: s };
}

export function parsePetKey(v: unknown): string {
  if (typeof v !== "string" || !/^[ph][0-9]{1,9}$/.test(v)) throw badRequest("รหัสสัตว์เลี้ยงไม่ถูกต้อง");
  return v;
}

/** Throws 404 unless `key` is one of the owner's records. */
export async function assertOwnPetKey(userId: number, key: string) {
  const refs = await ownerPetRefs(userId);
  const ref = refs.find((r) => r.key === key);
  if (!ref) throw notFound("ไม่พบสัตว์เลี้ยง");
  return ref;
}

// ---------------- linking ----------------

/** "These records are the same animal": links every given record to the first. */
export async function linkPets(userId: number, keys: string[], via: "owner" | "match" = "owner") {
  const uniq = [...new Set(keys.map(parsePetKey))];
  if (uniq.length < 2) throw badRequest("เลือกสัตว์เลี้ยงอย่างน้อย 2 รายการ");
  const refs = await ownerPetRefs(userId);
  const found = uniq.map((k) => refs.find((r) => r.key === k));
  if (found.some((r) => !r)) throw notFound("ไม่พบสัตว์เลี้ยง");
  if (new Set(found.map((r) => r!.species)).size > 1) throw badRequest("ลิงก์ได้เฉพาะสัตว์ชนิดเดียวกัน");
  await outside(async () => {
    for (const k of uniq.slice(1)) {
      const [a, b] = pair(uniq[0], k);
      await query(`INSERT INTO pet_links (user_id, key_a, key_b, via) VALUES ($1,$2,$3,$4) ON CONFLICT DO NOTHING`, [userId, a, b, via]);
      await query(`DELETE FROM pet_match_dismissals WHERE user_id = $1 AND key_a = $2 AND key_b = $3`, [userId, a, b]);
    }
  });
  return petGroup(userId, uniq[0]).then((r) => r.group);
}

/** Takes one record out of its group (its own data is untouched). */
export async function unlinkPet(userId: number, key: string) {
  const { group } = await petGroup(userId, parsePetKey(key));
  await outside(() => query(`DELETE FROM pet_links WHERE user_id = $1 AND (key_a = $2 OR key_b = $2)`, [userId, key]));
  // not suggested again: they just said it is not the same animal as the rest of the group
  const me = group.members.find((r) => r.key === key)!;
  await dismissAll(userId, [me], group.members.filter((r) => r.key !== key));
  return { ok: true };
}

async function dismissAll(userId: number, xs: PetRef[], ys: PetRef[]) {
  await outside(async () => {
    for (const x of xs)
      for (const y of ys) {
        if (x.key === y.key) continue;
        const [a, b] = pair(x.key, y.key);
        await query(`INSERT INTO pet_match_dismissals (user_id, key_a, key_b) VALUES ($1,$2,$3) ON CONFLICT DO NOTHING`, [userId, a, b]);
      }
  });
}

/** "Not the same animal": the suggestion between these two groups is not shown again. */
export async function dismissMatch(userId: number, a: string, b: string) {
  parsePetKey(a);
  parsePetKey(b);
  const s = await state(userId);
  const ga = s.groups.find((g) => g.keys.includes(a)), gb = s.groups.find((g) => g.keys.includes(b));
  if (!ga || !gb) throw notFound("ไม่พบสัตว์เลี้ยง");
  if (ga === gb) throw badRequest("สองรายการนี้ลิงก์กันอยู่แล้ว");
  await dismissAll(userId, ga.members, gb.members);
  return { ok: true };
}

const placeOf = (r: PetRef) => r.clinic_name ?? "ที่บ้าน (เพิ่มเอง)";

/**
 * After a clinic registers a pet for this account (or links the account to its owners record):
 * ask the OWNER whether a same-name record is the same animal. Nothing is shown to the clinic.
 * Best-effort: never fails the clinic's request.
 */
export async function notifyPetMatches(userId: number, newKeys: string[]) {
  try {
    const s = await state(userId);
    for (const sg of s.suggestions) {
      const fresh = newKeys.includes(sg.b) ? sg.b : newKeys.includes(sg.a) ? sg.a : null;
      if (!fresh) continue;
      const other = fresh === sg.a ? sg.b : sg.a;
      const n = s.refs.find((r) => r.key === fresh)!, o = s.refs.find((r) => r.key === other)!;
      await notifyUser(userId, {
        kind: "pet_match",
        title: `${placeOf(n)} ลงทะเบียน “${n.name}” — ตัวเดียวกับ ${o.name} (${placeOf(o)}) ไหม?`,
        body: "กดเพื่อยืนยัน ถ้าใช่ ระบบจะแสดงประวัติและกราฟน้ำหนักรวมกันให้คุณ (คลินิกไม่เห็นข้อมูลนี้)",
        link: "/portal/pets?match=1",
        refType: "pet",
        refId: Number(fresh.slice(1)),
      });
    }
  } catch (e) {
    console.error("pet match notification failed", e);
  }
}

/** A referral the receiving clinic accepted: the two records are the same animal when one account owns both. */
export async function linkReferral(sourcePetId: number, targetPetId: number) {
  await outside(async () => {
    const row = await queryOne<{ user_id: number }>(
      `SELECT os.user_id FROM pets ps JOIN owners os ON os.owner_id = ps.owner_id, pets pt JOIN owners ot ON ot.owner_id = pt.owner_id
        WHERE ps.pet_id = $1 AND pt.pet_id = $2 AND os.user_id IS NOT NULL AND os.user_id = ot.user_id`,
      [sourcePetId, targetPetId],
    );
    if (!row) return;
    const [a, b] = pair(`p${sourcePetId}`, `p${targetPetId}`);
    await query(`INSERT INTO pet_links (user_id, key_a, key_b, via) VALUES ($1,$2,$3,'referral') ON CONFLICT DO NOTHING`, [row.user_id, a, b]);
  });
}

// ---------------- pets the owner adds ----------------

function clip(v: unknown, max: number, field: string) {
  const s = optStr(v);
  if (s && s.length > max) throw badRequest(`${field} ยาวเกิน ${max} ตัวอักษร`);
  return s;
}

function parseHomePet(b: Record<string, unknown>) {
  const name = reqStr(b.name, "ชื่อสัตว์เลี้ยง");
  if (name.length > 100) throw badRequest("ชื่อสัตว์เลี้ยงยาวเกิน 100 ตัวอักษร");
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });
  const birth = b.birth_date ? reqDate(b.birth_date, "วันเกิด") : null;
  if (birth && birth > today) throw badRequest("วันเกิดต้องไม่เกินวันนี้");
  return {
    name,
    species: oneOf(b.species, SPECIES, "ชนิดสัตว์"),
    breed: clip(b.breed, 100, "สายพันธุ์"),
    sex: b.sex ? oneOf(b.sex, SEX, "เพศ") : "unknown",
    neutered: Boolean(b.neutered),
    birth_date: birth,
    color: clip(b.color, 100, "สี"),
    note: clip(b.note, 1000, "หมายเหตุ"),
    is_deceased: Boolean(b.is_deceased),
  };
}

/** Adds a pet the owner keeps at home. Returns it with any same-name records to confirm right away. */
export async function createHomePet(userId: number, b: Record<string, unknown>) {
  const f = parseHomePet(b);
  const row = await outside(() =>
    queryOne<{ home_pet_id: number }>(
      `INSERT INTO home_pets (user_id, name, species, breed, sex, neutered, birth_date, color, note, is_deceased)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING home_pet_id`,
      [userId, f.name, f.species, f.breed, f.sex, f.neutered, f.birth_date, f.color, f.note, f.is_deceased],
    ),
  );
  const key = `h${row!.home_pet_id}`;
  const s = await state(userId);
  return {
    pet: s.refs.find((r) => r.key === key)!,
    suggestions: s.suggestions.filter((x) => x.a === key || x.b === key),
  };
}

export async function updateHomePet(userId: number, homePetId: number, b: Record<string, unknown>) {
  const f = parseHomePet(b);
  const row = await outside(() =>
    queryOne(
      `UPDATE home_pets SET name = $3, species = $4, breed = $5, sex = $6, neutered = $7, birth_date = $8, color = $9, note = $10,
              is_deceased = $11, updated_at = now()
        WHERE home_pet_id = $1 AND user_id = $2 RETURNING home_pet_id`,
      [homePetId, userId, f.name, f.species, f.breed, f.sex, f.neutered, f.birth_date, f.color, f.note, f.is_deceased],
    ),
  );
  if (!row) throw notFound("ไม่พบสัตว์เลี้ยง");
  return assertOwnPetKey(userId, `h${homePetId}`);
}

/** Deletes a home record with its home weights; outside-clinic records that named it keep their pet name. */
export async function deleteHomePet(userId: number, homePetId: number) {
  const key = `h${homePetId}`;
  return outside(async () => {
    const row = await queryOne(`DELETE FROM home_pets WHERE home_pet_id = $1 AND user_id = $2 RETURNING home_pet_id`, [homePetId, userId]);
    if (!row) throw notFound("ไม่พบสัตว์เลี้ยง");
    await query(`DELETE FROM pet_links WHERE user_id = $1 AND (key_a = $2 OR key_b = $2)`, [userId, key]);
    await query(`DELETE FROM owner_pet_photos WHERE user_id = $1 AND pet_key = $2`, [userId, key]);
    await query(`DELETE FROM pet_match_dismissals WHERE user_id = $1 AND (key_a = $2 OR key_b = $2)`, [userId, key]);
    await query(`UPDATE external_appointments SET pet_key = NULL WHERE user_id = $1 AND pet_key = $2`, [userId, key]);
    await query(`UPDATE external_vaccinations SET pet_key = NULL WHERE user_id = $1 AND pet_key = $2`, [userId, key]);
    return { ok: true };
  });
}

// ---------------- weights ----------------

export type CombinedWeight = {
  id: string;
  pet_key: string;
  weight_kg: number;
  date: string;
  source: "clinic" | "owner";
  place: string; // clinic name, or "ที่บ้าน"
  note: string | null;
  weight_id: number | null;
  mine: boolean;
};

/** Every weight of the animal: each clinic's (visits + home weights recorded there) and the home record's. Oldest first. */
export async function combinedWeights(userId: number, members: PetRef[]): Promise<CombinedWeight[]> {
  const parts = await Promise.all(
    members.map(async (m): Promise<CombinedWeight[]> => {
      if (m.kind === "clinic") {
        const pts = await runAsClinic(m.clinic_id!, () => weightHistory(m.pet_id!, userId));
        return pts.map((p) => ({ ...p, id: `${m.key}:${p.id}`, pet_key: m.key, place: p.source === "owner" ? "ที่บ้าน" : m.clinic_name! }));
      }
      const rows = await outside(() =>
        query<{ weight_id: number; weight_kg: number; date: string; note: string | null }>(
          `SELECT weight_id, weight_kg, to_char(measured_on, 'YYYY-MM-DD') AS date, note FROM home_pet_weights WHERE home_pet_id = $1 ORDER BY measured_on, weight_id`,
          [m.home_pet_id],
        ),
      );
      return rows.map((r) => ({
        id: `${m.key}:w${r.weight_id}`, pet_key: m.key, weight_kg: Number(r.weight_kg), date: r.date, source: "owner" as const,
        place: "ที่บ้าน", note: r.note, weight_id: r.weight_id, mine: true,
      }));
    }),
  );
  return parts.flat().sort((a, b) => a.date.localeCompare(b.date));
}

/** Validates a home weighing { weight_kg, measured_on?, note? } (shared with POST /api/pets/:id/weights). */
export function parseWeighing(b: Record<string, unknown>) {
  const w = Number(b.weight_kg);
  if (!Number.isFinite(w) || w <= 0 || w >= 1000) throw badRequest("น้ำหนักต้องมากกว่า 0 และน้อยกว่า 1000 กก.");
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });
  const on = b.measured_on ? reqDate(b.measured_on, "วันที่ชั่ง") : today;
  if (on > today) throw badRequest("วันที่ชั่งต้องไม่เกินวันนี้");
  const note = optStr(b.note);
  if (note && note.length > 200) throw badRequest("หมายเหตุยาวเกิน 200 ตัวอักษร");
  return { weight_kg: w, measured_on: on, note };
}

/**
 * A weight weighed at home, on one record: a clinic record keeps it in that clinic's pet_weights
 * (as POST /api/pets/:id/weights does — that clinic sees it), a home record in home_pet_weights.
 */
export async function addWeight(userId: number, key: string, b: Record<string, unknown>) {
  const ref = await assertOwnPetKey(userId, parsePetKey(key));
  const x = parseWeighing(b);
  if (ref.kind === "clinic")
    return runAsClinic(ref.clinic_id!, () =>
      queryOne(
        `INSERT INTO pet_weights (pet_id, weight_kg, measured_on, note, recorded_by) VALUES ($1, round($2::numeric, 2), $3, $4, $5)
         RETURNING weight_id, weight_kg, to_char(measured_on, 'YYYY-MM-DD') AS measured_on, note`,
        [ref.pet_id, x.weight_kg, x.measured_on, x.note, userId],
      ),
    );
  return outside(() =>
    queryOne(
      `INSERT INTO home_pet_weights (home_pet_id, weight_kg, measured_on, note) VALUES ($1, round($2::numeric, 2), $3, $4)
       RETURNING weight_id, weight_kg, to_char(measured_on, 'YYYY-MM-DD') AS measured_on, note`,
      [ref.home_pet_id, x.weight_kg, x.measured_on, x.note],
    ),
  );
}

export async function deleteWeight(userId: number, key: string, weightId: number) {
  const ref = await assertOwnPetKey(userId, parsePetKey(key));
  const row =
    ref.kind === "clinic"
      ? await runAsClinic(ref.clinic_id!, () =>
          queryOne(`DELETE FROM pet_weights WHERE weight_id = $1 AND pet_id = $2 AND recorded_by = $3 RETURNING weight_id`, [weightId, ref.pet_id, userId]),
        )
      : await outside(() => queryOne(`DELETE FROM home_pet_weights WHERE weight_id = $1 AND home_pet_id = $2 RETURNING weight_id`, [weightId, ref.home_pet_id]));
  if (!row) throw notFound("ไม่พบรายการน้ำหนัก");
  return { ok: true };
}

// ---------------- one animal, every record ----------------

/**
 * Everything about one animal, from every record in its group: each clinic's visits, vaccines and
 * appointments (read inside that clinic), the outside-clinic ones the owner tied to it, and weights.
 * Each row says where it is from (clinic_name; external = outside clinic recorded by the owner).
 */
export async function petOverview(userId: number, key: string) {
  const { group, all } = await petGroup(userId, parsePetKey(key));
  const clinicMembers = group.members.filter((m) => m.kind === "clinic");
  const [perClinic, extAppts, extVaccs, weights] = await Promise.all([
    Promise.all(
      clinicMembers.map((m) =>
        runAsClinic(m.clinic_id!, async () => {
          const [visits, vaccinations, appointments] = await Promise.all([
            query<any>(
              `SELECT v.visit_id, v.visit_date, v.chief_complaint, t.diagnosis, d.full_name AS doctor_name
                 FROM visits v LEFT JOIN treatments t ON t.visit_id = v.visit_id LEFT JOIN users d ON d.user_id = COALESCE(t.vet_id, v.doctor_id)
                WHERE v.pet_id = $1 AND v.status <> 'CANCELLED' ORDER BY v.visit_date DESC, v.visit_id DESC`,
              [m.pet_id],
            ),
            query<any>(`SELECT vaccine_record_id, vaccine_name, dose_no, vaccinated_at, next_due_date FROM vaccinations WHERE pet_id = $1 ORDER BY vaccinated_at DESC`, [m.pet_id]),
            query<any>(
              `SELECT appointment_id, appointment_at, type, status, reason FROM appointments
                WHERE pet_id = $1 AND appointment_at >= now() - interval '365 days' ORDER BY appointment_at`,
              [m.pet_id],
            ),
          ]);
          const tag = { pet_key: m.key, clinic_id: m.clinic_id, clinic_name: m.clinic_name, external: false };
          return {
            visits: visits.map((x) => ({ ...x, ...tag })),
            vaccinations: vaccinations.map((x) => ({ ...x, ...tag })),
            appointments: appointments.map((x) => ({ ...x, ...tag, has_time: true })),
          };
        }),
      ),
    ),
    outside(() =>
      query<any>(
        `SELECT ext_appt_id, clinic_id AS linked_clinic_id, clinic_name, appointment_date, to_char(appointment_time, 'HH24:MI') AS appointment_time, type, status, vaccines, note,
                ((appointment_date + COALESCE(appointment_time, '00:00'::time)) AT TIME ZONE 'Asia/Bangkok') AS appointment_at, pet_key
           FROM external_appointments WHERE user_id = $1 AND pet_key = ANY($2) ORDER BY appointment_date`,
        [userId, group.keys],
      ),
    ),
    outside(() =>
      query<any>(
        `SELECT ext_vacc_id, clinic_name, vaccine_name, vaccinated_at, next_due_date, pet_key
           FROM external_vaccinations WHERE user_id = $1 AND pet_key = ANY($2) ORDER BY vaccinated_at DESC`,
        [userId, group.keys],
      ),
    ),
    combinedWeights(userId, group.members),
  ]);
  const ext = { external: true, clinic_id: null };
  return {
    key: group.key,
    group,
    // other animals of the owner of the same species: candidates for "the same as…"
    others: all.groups.filter((g) => g !== group && g.species === group.species).map((g) => ({ key: g.key, name: g.name, places: g.members.map(placeOf) })),
    suggestions: all.suggestions.filter((s) => group.keys.includes(s.a) || group.keys.includes(s.b)),
    refs: all.refs,
    visits: perClinic.flatMap((c) => c.visits).sort((a, b) => String(b.visit_date).localeCompare(String(a.visit_date))),
    vaccinations: [...perClinic.flatMap((c) => c.vaccinations), ...extVaccs.map((x) => ({ ...x, ...ext }))]
      .sort((a, b) => String(b.vaccinated_at).localeCompare(String(a.vaccinated_at))),
    appointments: [
      ...perClinic.flatMap((c) => c.appointments),
      ...extAppts.map((x) => ({ ...x, ...ext, has_time: x.appointment_time != null })),
    ].sort((a, b) => new Date(a.appointment_at).getTime() - new Date(b.appointment_at).getTime()),
    weights,
  };
}

// ---------------- the owner's own photos (016) ----------------
// Never stored with, or shown to, a clinic. A clinic's own photo of a patient (pet_photos) is never
// shown to the owner either: owner views carry only these.

export type OwnerPhoto = { photo_key: string | null; photo_version: string | null };

/** The animal's photo for each of the owner's clinic records, by pet_id (for owner views of clinic data). */
export async function ownerPhotosByPetId(userId: number): Promise<Map<number, OwnerPhoto>> {
  const { groups } = await state(userId);
  const out = new Map<number, OwnerPhoto>();
  for (const g of groups)
    for (const m of g.members) if (m.pet_id != null) out.set(m.pet_id, { photo_key: g.photo_key, photo_version: g.photo_version });
  return out;
}

export async function ownerPetPhoto(userId: number, key: string) {
  await assertOwnPetKey(userId, parsePetKey(key));
  const row = await outside(() =>
    queryOne<{ mime: string; data: Buffer }>(`SELECT mime, data FROM owner_pet_photos WHERE user_id = $1 AND pet_key = $2`, [userId, key]),
  );
  if (!row) throw notFound("ยังไม่มีรูป");
  return row;
}

/** Stores an already-processed image (see processPetPhoto) as the record's photo. */
export async function setOwnerPetPhoto(userId: number, key: string, data: Buffer) {
  await assertOwnPetKey(userId, parsePetKey(key));
  const row = await outside(() =>
    queryOne<{ updated_at: string }>(
      `INSERT INTO owner_pet_photos (user_id, pet_key, mime, data) VALUES ($1, $2, 'image/webp', $3)
       ON CONFLICT (user_id, pet_key) DO UPDATE SET mime = EXCLUDED.mime, data = EXCLUDED.data, updated_at = now()
       RETURNING updated_at`,
      [userId, key, data],
    ),
  );
  return { photo_key: key, photo_version: String(new Date(row!.updated_at).getTime()) };
}

export async function deleteOwnerPetPhoto(userId: number, key: string) {
  await assertOwnPetKey(userId, parsePetKey(key));
  await outside(() => query(`DELETE FROM owner_pet_photos WHERE user_id = $1 AND pet_key = $2`, [userId, key]));
  return { ok: true };
}
