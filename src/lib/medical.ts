/** Shared (client + server) medical-record vocabularies, vital-sign ranges and dose maths. */

export const MEDIA_CATEGORY: Record<string, { label: string; hint: string; examples: string[] }> = {
  lab: { label: "ผลแล็บ / สลิปเครื่องตรวจเลือด", hint: "CBC, Blood Chemistry, ปัสสาวะ", examples: ["CBC", "Blood Chemistry", "Urinalysis", "Electrolytes"] },
  rapid_test: { label: "ชุดตรวจสำเร็จรูป", hint: "FPV, FIV/FeLV, พยาธิหนอนหัวใจ (แถบ C/T)", examples: ["FPV", "FIV/FeLV", "Heartworm", "CPV", "CDV"] },
  imaging: { label: "X-ray / Ultrasound", hint: "Lateral, VD, ภาพนิ่งอัลตราซาวด์", examples: ["X-ray Lateral", "X-ray VD", "Ultrasound"] },
  microscopy: { label: "กล้องจุลทรรศน์", hint: "สเมียร์หู, ขูดผิวหนัง, อุจจาระ", examples: ["Ear cytology", "Skin scrape", "Fecal exam", "Blood smear"] },
  progression: { label: "ติดตามรอยโรค", hint: "แผล, ผิวหนัง/ขน, ช่องปากและฟัน", examples: ["แผลผ่าตัด", "แผลสด", "ผิวหนัง/ขน", "ช่องปาก/ฟัน"] },
};

export const ROUTE_LABEL: Record<string, string> = {
  PO: "ป้อน / กิน", SC: "ฉีดใต้ผิวหนัง (SC)", IM: "ฉีดเข้ากล้าม (IM)", IV: "ฉีดเข้าเส้น (IV)", TOPICAL: "ทาภายนอก",
  OPHTHALMIC: "หยอดตา", OTIC: "หยอดหู", INHAL: "พ่น / สูดดม", RECTAL: "ทางทวารหนัก",
};
export const FREQUENCY_LABEL: Record<string, string> = {
  ONCE: "ครั้งเดียว", SID: "วันละ 1 ครั้ง", BID: "วันละ 2 ครั้ง (ทุก 12 ชม.)", TID: "วันละ 3 ครั้ง (ทุก 8 ชม.)",
  QID: "วันละ 4 ครั้ง (ทุก 6 ชม.)", Q4H: "ทุก 4 ชั่วโมง", Q6H: "ทุก 6 ชั่วโมง", EOD: "วันเว้นวัน", WEEKLY: "สัปดาห์ละ 1 ครั้ง", PRN: "เมื่อมีอาการ",
};
export const TIMING_LABEL: Record<string, string> = { AFTER_MEAL: "หลังอาหาร", BEFORE_MEAL: "ก่อนอาหาร", WITH_MEAL: "พร้อมอาหาร", ANY: "" };
export const DOSE_UNITS = ["mg", "ml", "tab", "cap", "drop", "unit", "g"] as const;
const UNIT_TH: Record<string, string> = { mg: "มก.", ml: "มล.", tab: "เม็ด", cap: "แคปซูล", drop: "หยด", unit: "ยูนิต", g: "กรัม" };
/** Doses per day for quantity estimates (null = not daily). */
export const PER_DAY: Record<string, number | null> = { ONCE: null, SID: 1, BID: 2, TID: 3, QID: 4, Q4H: 6, Q6H: 4, EOD: 0.5, WEEKLY: 1 / 7, PRN: null };

export type RxStructured = {
  dose_amount?: number | null;
  dose_unit?: string | null;
  route?: string | null;
  frequency?: string | null;
  timing?: string | null;
  duration_days?: number | null;
};

/** Thai label text printed on the drug bag, e.g. "ป้อน / กิน ครั้งละ 1 เม็ด วันละ 2 ครั้ง (ทุก 12 ชม.) หลังอาหาร นาน 7 วัน". */
export function dosageLabel(r: RxStructured, note?: string | null) {
  const parts = [
    r.route ? ROUTE_LABEL[r.route] : null,
    r.dose_amount ? `ครั้งละ ${trim(r.dose_amount)} ${UNIT_TH[r.dose_unit ?? ""] ?? r.dose_unit ?? ""}`.trim() : null,
    r.frequency ? FREQUENCY_LABEL[r.frequency] : null,
    r.timing ? TIMING_LABEL[r.timing] || null : null,
    r.duration_days ? `นาน ${r.duration_days} วัน` : null,
    note || null,
  ];
  return parts.filter(Boolean).join(" ");
}
const trim = (n: number) => String(Math.round(n * 1000) / 1000);

/**
 * Weight-based dose. mg = weight × mg/kg; units per dose = mg ÷ strength (mg per tablet/ml).
 * A suggestion only — the vet decides.
 */
export function suggestDose(weightKg: number | null | undefined, mgPerKg: number | null | undefined, strengthMg: number | null | undefined) {
  if (!weightKg || !mgPerKg) return null;
  const mg = weightKg * mgPerKg;
  const units = strengthMg ? mg / strengthMg : null;
  return { mg: Math.round(mg * 100) / 100, units: units == null ? null : Math.round(units * 100) / 100 };
}

/** Quantity to dispense for a course (rounded up). */
export function suggestQuantity(r: RxStructured): number | null {
  const perDay = r.frequency ? PER_DAY[r.frequency] : null;
  if (!r.dose_amount || !perDay || !r.duration_days) return null;
  return Math.ceil(r.dose_amount * perDay * r.duration_days);
}

// ---------------------------------------------------------------------
// Vital signs — common adult reference ranges (textbook values; adjust to the clinic's protocol)
// ---------------------------------------------------------------------
export type Range = [number, number];
export const VITAL_RANGES: Record<string, { temperature_c: Range; heart_rate: Range; respiratory_rate: Range } | undefined> = {
  dog: { temperature_c: [38.0, 39.2], heart_rate: [60, 140], respiratory_rate: [10, 30] },
  cat: { temperature_c: [38.0, 39.2], heart_rate: [140, 220], respiratory_rate: [20, 30] },
  rabbit: { temperature_c: [38.5, 40.0], heart_rate: [130, 325], respiratory_rate: [30, 60] },
};
export const VITAL_LABEL = { temperature_c: "อุณหภูมิ", heart_rate: "ชีพจร", respiratory_rate: "อัตราการหายใจ" } as const;

export type VitalFlag = { field: keyof typeof VITAL_LABEL; value: number; range: Range; level: "low" | "high" };
export function vitalFlags(species: string | null | undefined, v: Partial<Record<keyof typeof VITAL_LABEL, number | null | undefined>>): VitalFlag[] {
  const ranges = VITAL_RANGES[species ?? ""];
  if (!ranges) return [];
  const out: VitalFlag[] = [];
  for (const k of Object.keys(VITAL_LABEL) as (keyof typeof VITAL_LABEL)[]) {
    const val = v[k];
    if (val == null || Number.isNaN(val)) continue;
    const [lo, hi] = ranges[k];
    if (val < lo) out.push({ field: k, value: val, range: ranges[k], level: "low" });
    else if (val > hi) out.push({ field: k, value: val, range: ranges[k], level: "high" });
  }
  return out;
}

// ---------------------------------------------------------------------
// Per-species dosing presets (medicine_dose_presets) → a filled-in prescription row
// ---------------------------------------------------------------------
export const PRESET_SPECIES = ["dog", "cat", "rabbit", "bird", "other"] as const;
export type DosePreset = {
  species: string;
  dose_mg_per_kg: number | string;
  max_dose_mg?: number | string | null;
  route?: string | null;
  frequency?: string | null;
  timing?: string | null;
  duration_days?: number | null;
  note?: string | null;
};

/** Smallest practical step for a unit: quarter tablets, whole capsules, 0.1 ml … */
const STEP: Record<string, number> = { tab: 0.25, cap: 1, ml: 0.1, drop: 1, mg: 0.1, g: 0.01, unit: 1 };

/**
 * Dose for one administration from weight × mg/kg, capped at max_dose_mg, converted to the
 * dosing unit (needs the strength for tab/cap/ml) and rounded to a practical step.
 * `deviation` = how far rounding moved the dose (0.25 = +25 %) — the OPD warns above 15 %.
 */
export function presetDose(weightKg: number | null | undefined, p: DosePreset, strengthMg: number | null | undefined, unit: string) {
  if (!weightKg || weightKg <= 0) return null;
  const perKg = Number(p.dose_mg_per_kg);
  const max = p.max_dose_mg == null ? null : Number(p.max_dose_mg);
  const raw = weightKg * perKg;
  const capped = max != null && raw > max;
  const mg = capped ? max : raw;
  const byStrength = unit !== "mg" && unit !== "g";
  if (byStrength && !strengthMg) return { mg: round2(mg), capped, amount: null, unit, givenMg: null, deviation: 0 };
  const exact = unit === "g" ? mg / 1000 : byStrength ? mg / strengthMg! : mg;
  const step = STEP[unit] ?? 0.1;
  const amount = Math.max(step, Math.round(exact / step) * step);
  const givenMg = unit === "g" ? amount * 1000 : byStrength ? amount * strengthMg! : amount;
  return { mg: round2(mg), capped, amount: round2(amount), unit, givenMg: round2(givenMg), deviation: mg ? givenMg / mg - 1 : 0 };
}
const round2 = (n: number) => Math.round(n * 100) / 100;

/** "Amoxicillin 250 mg" → true when the pet's allergy note mentions the drug's first word (case-insensitive). */
export function allergyHit(allergies: string | null | undefined, medicineName: string | null | undefined) {
  if (!allergies || !medicineName) return false;
  const key = medicineName.trim().split(/[\s(]/)[0].toLowerCase();
  return key.length >= 4 && allergies.toLowerCase().includes(key);
}

// ---------------------------------------------------------------------
// Vaccine programme per species (vaccine_protocols) → dose number + next due date
// ---------------------------------------------------------------------
export type VaccineProtocol = {
  species: string;
  min_age_weeks?: number | null;
  primary_doses: number;
  primary_interval_days?: number | null;
  booster_interval_days?: number | null;
  note?: string | null;
};
type VaccinationLike = { medicine_id?: number | null; vaccine_name?: string | null; vaccinated_at: string; dose_no?: number | null; next_due_date?: string | null };

const addDays = (ymd: string, days: number) => {
  const d = new Date(`${ymd}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
};
const daysBetween = (a: string, b: string) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 864e5);

/** "เข็มที่ 2/3 (ชุดแรก)" / "เข็มกระตุ้น" for a dose number under a protocol */
export function vaccineStageLabel(p: VaccineProtocol, doseNo: number) {
  return doseNo <= p.primary_doses ? `ชุดแรก เข็มที่ ${doseNo}/${p.primary_doses}` : "เข็มกระตุ้น";
}

/** "3 เข็ม ห่าง 21 วัน · กระตุ้นทุก 365 วัน · เริ่มอายุ 8 สัปดาห์" */
export function vaccineProtocolSummary(p: VaccineProtocol) {
  return [
    p.primary_doses > 1 ? `${p.primary_doses} เข็ม ห่าง ${p.primary_interval_days} วัน` : "1 เข็ม",
    p.booster_interval_days ? `กระตุ้นทุก ${p.booster_interval_days} วัน` : "ไม่มีเข็มกระตุ้น",
    p.min_age_weeks != null ? `เริ่มอายุ ${p.min_age_weeks} สัปดาห์` : null,
  ].filter(Boolean).join(" · ");
}

/**
 * Plan the dose given today from the pet's earlier doses of the same vaccine (matched by medicine_id,
 * else by name): dose number = latest dose number + 1; next due = today + primary interval while the
 * first series is not complete, then + booster interval (null = no further dose).
 * Warnings: pet younger than the programme's starting age, or the previous dose's due date still far ahead.
 */
export function planVaccineDose(
  p: VaccineProtocol | undefined,
  vaccine: { medicine_id: number; name: string },
  history: VaccinationLike[],
  today: string,
  birthDate?: string | null,
) {
  const same = history
    .filter((h) => (h.medicine_id != null ? Number(h.medicine_id) === Number(vaccine.medicine_id) : h.vaccine_name === vaccine.name))
    .sort((a, b) => b.vaccinated_at.localeCompare(a.vaccinated_at));
  const last = same[0];
  const doseNo = last ? Math.max(Number(last.dose_no) || same.length, same.length) + 1 : 1;
  const warnings: string[] = [];
  if (last?.next_due_date && daysBetween(today, last.next_due_date) > 14)
    warnings.push(`ยังไม่ถึงกำหนด — เข็มก่อนหน้า (${last.vaccinated_at}) นัดเข็มถัดไปไว้ ${last.next_due_date}`);
  if (!p) return { doseNo, nextDue: null as string | null, stage: null as string | null, warnings };
  if (p.min_age_weeks != null && birthDate && daysBetween(birthDate, today) < p.min_age_weeks * 7)
    warnings.push(`อายุยังไม่ถึง ${p.min_age_weeks} สัปดาห์ตามโปรแกรมวัคซีน`);
  const gap = doseNo < p.primary_doses ? p.primary_interval_days : p.booster_interval_days;
  return { doseNo, nextDue: gap ? addDays(today, gap) : null, stage: vaccineStageLabel(p, doseNo), warnings };
}
