import "server-only";
import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import { ApiError as GeminiApiError, GoogleGenAI, ThinkingLevel } from "@google/genai";
import { z } from "zod";
import { ApiError, notFound } from "../api";
import { queryOne, runOutsideClinic } from "../db";
import { assertAiScanConsent } from "./consent";
import { getSlip, slipScanProvider } from "./externalClinics";

// Reads a photo of an outside clinic's appointment slip with an AI model (vision + structured output)
// and returns draft appointments for the owner to check. Nothing is saved here: the owner reviews every
// field in the form before saving. Provider: Claude (ANTHROPIC_API_KEY) or Gemini (GEMINI_API_KEY),
// see slipScanProvider(); with neither key the scan button is hidden.

const TYPES = ["checkup", "vaccine", "followup", "surgery", "grooming"] as const;
const SPECIES = ["dog", "cat", "rabbit", "bird", "other"] as const;
const FIELDS = ["clinic_name", "clinic_phone", "hn", "pet_name", "species", "date", "time", "type", "vaccines"] as const;

const SlipSchema = z.object({
  clinic_name: z.string().nullable().describe("Hospital / clinic name as printed, in its original language"),
  clinic_phone: z.string().nullable().describe("Clinic phone number as printed"),
  hn: z.string().nullable().describe("Patient HN number exactly as written, e.g. 671322-1"),
  pet_name: z.string().nullable().describe("Pet name exactly as handwritten, in Thai script when written in Thai"),
  species: z.enum(SPECIES).nullable().describe("Only if the slip makes it clear (e.g. a cat vaccine is marked → cat)"),
  date_text: z.string().nullable().describe("The appointment date exactly as written, e.g. '6 มี.ค. 70'"),
  date_day: z.number().int().nullable().describe("Day of month 1-31"),
  date_month: z.number().int().nullable().describe("Month 1-12 (ม.ค.=1 … ธ.ค.=12)"),
  date_year: z.number().int().nullable().describe("Year exactly as written: 2-digit Buddhist year (70), 4-digit Buddhist (2570) or Christian (2027)"),
  time: z.string().nullable().describe("Appointment time as HH:mm only if a time is written for this appointment; opening hours are NOT an appointment time"),
  marked_services: z.array(z.string()).describe("Text of every option that is ticked, circled or highlighted, verbatim"),
  type: z.enum(TYPES).describe("vaccine if any vaccine option is marked; otherwise the closest of checkup / followup / surgery / grooming"),
  vaccines: z.array(z.string()).describe("Short Thai names of the marked vaccines, e.g. 'วัคซีนรวมแมว (ประจำปี)', 'พิษสุนัขบ้า', 'ลิวโตสไปโรซิส'"),
  note: z.string().nullable().describe("Other handwritten notes or instructions worth keeping, else null"),
  uncertain_fields: z.array(z.enum(FIELDS)).describe("Fields you could not read with confidence"),
});
const ResultSchema = z.object({ slips: z.array(SlipSchema).describe("One entry per appointment slip visible in the photo, top to bottom") });

const SYSTEM = `You read photos of appointment slips from veterinary clinics in Thailand and return their contents as data.
A photo may show several slips (often stapled or overlapping): return each separate slip whose date is readable, top to bottom.
Slips are pre-printed forms with handwritten fields (HN, pet name, date). Services are chosen by ticking, circling or highlighting an option; unmarked printed options are not chosen.
Dates are usually Thai Buddhist Era, often abbreviated: "6 มี.ค. 70" = day 6, month 3, year 70. Report the year exactly as written; do not convert it.
Copy names and numbers exactly as written; do not translate pet names. If a field is unreadable, use null and list it in uncertain_fields rather than guessing.`;

export type ScannedSlip = {
  clinic_name: string | null;
  clinic_phone: string | null;
  clinic_hn: string | null;
  pet_name: string | null;
  species: string | null;
  appointment_date: string | null;
  date_text: string | null;
  appointment_time: string | null;
  type: string;
  vaccines: string[];
  marked_services: string[];
  note: string | null;
  uncertain: string[];
};

/** "70" / "2570" (Buddhist Era) or "2027" → Christian year; null when implausible. */
export function christianYear(y: number | null): number | null {
  if (y == null || !Number.isInteger(y)) return null;
  const ce = y < 100 ? 2500 + y - 543 : y >= 2400 ? y - 543 : y;
  return ce >= 2000 && ce <= 2100 ? ce : null;
}
export function isoDate(day: number | null, month: number | null, year: number | null): string | null {
  const y = christianYear(year);
  if (!y || !day || !month || month < 1 || month > 12 || day < 1 || day > 31) return null;
  const iso = `${y}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
  return new Date(`${iso}T00:00:00Z`).toISOString().slice(0, 10) === iso ? iso : null;
}

type Result = z.infer<typeof ResultSchema>;
const unreadable = () => new ApiError(422, "อ่านใบนัดไม่ได้ — กรุณากรอกข้อมูลเอง");
const failed = () => new ApiError(502, "อ่านใบนัดไม่สำเร็จ กรุณาลองใหม่ หรือกรอกข้อมูลเอง");
const busy = () => new ApiError(429, "มีผู้ใช้สแกนพร้อมกันมาก กรุณาลองใหม่อีกครั้ง");
const keyRejected = (who: string) => {
  console.error(`[slip-scan] ${who} API key rejected`);
  return new ApiError(503, "ระบบสแกนใบนัดใช้งานไม่ได้ชั่วคราว — กรอกข้อมูลเองได้ตามปกติ");
};

let claude: Anthropic | null = null;
async function readWithClaude(jpeg: Buffer): Promise<Result | null> {
  claude ??= new Anthropic({ timeout: 90_000, maxRetries: 1 });
  try {
    const res = await claude.beta.messages.parse({
      model: "claude-opus-5-5",
      max_tokens: 16000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      output_config: { effort: "medium", format: betaZodOutputFormat(ResultSchema) },
      system: SYSTEM,
      messages: [
        {
          role: "user",
          content: [
            { type: "image", source: { type: "base64", media_type: "image/jpeg", data: jpeg.toString("base64") } },
            { type: "text", text: "Read the appointment slip(s) in this photo." },
          ],
        },
      ],
    });
    if (res.stop_reason === "refusal" || res.stop_reason === "max_tokens") throw unreadable();
    return res.parsed_output;
  } catch (e) {
    if (e instanceof ApiError) throw e;
    if (e instanceof Anthropic.RateLimitError) throw busy();
    if (e instanceof Anthropic.AuthenticationError) throw keyRejected("ANTHROPIC");
    if (e instanceof Anthropic.APIError) console.error(`[slip-scan] Claude API error ${e.status}`, e.message);
    else console.error("[slip-scan] failed", e);
    throw failed();
  }
}

// Gemini: same schema as JSON Schema (its responseJsonSchema takes a subset: no "$schema" key), and
// the reply is validated with zod again. Models are tried in order: when one is overloaded (503),
// rate-limited (429) or too slow, the next one gets the photo. GEMINI_MODEL (comma-separated) overrides.
const GEMINI_SCHEMA = (() => {
  const { $schema: _drop, ...schema } = z.toJSONSchema(ResultSchema) as Record<string, unknown>;
  void _drop;
  return schema;
})();
const geminiModels = () =>
  (process.env.GEMINI_MODEL || "gemini-3.5-flash-lite,gemini-3.8-flash,gemini-3.6-flash").split(",").map((m) => m.trim()).filter(Boolean);
const PER_MODEL_MS = 45_000;

let gemini: GoogleGenAI | null = null;
async function readWithGemini(jpeg: Buffer): Promise<Result | null> {
  // No SDK retries: a busy model is skipped for the next one instead of waiting on it.
  gemini ??= new GoogleGenAI({
    apiKey: process.env.GEMINI_API_KEY || process.env.GOOGLE_API_KEY,
    httpOptions: { retryOptions: { attempts: 1 } },
  });
  const models = geminiModels();
  let lastBusy = false;
  for (const model of models) {
    try {
      const res = await gemini.models.generateContent({
        model,
        contents: [
          {
            role: "user",
            parts: [
              { inlineData: { mimeType: "image/jpeg", data: jpeg.toString("base64") } },
              { text: "Read the appointment slip(s) in this photo." },
            ],
          },
        ],
        config: {
          systemInstruction: SYSTEM,
          responseMimeType: "application/json",
          responseJsonSchema: GEMINI_SCHEMA,
          thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
          abortSignal: AbortSignal.timeout(PER_MODEL_MS),
        },
      });
      const text = res.text;
      if (!text) throw unreadable(); // blocked by safety settings, or no answer
      const ok = ResultSchema.safeParse(JSON.parse(text));
      if (!ok.success) {
        console.error(`[slip-scan] ${model} reply does not match the schema`, ok.error.issues.slice(0, 3));
        throw unreadable();
      }
      return ok.data;
    } catch (e) {
      if (e instanceof ApiError) throw e;
      if (e instanceof SyntaxError) throw unreadable();
      if (e instanceof GeminiApiError && (e.status === 401 || e.status === 403)) throw keyRejected("GEMINI");
      const busyNow =
        (e instanceof GeminiApiError && (e.status === 429 || e.status === 503 || e.status === 500)) ||
        (e instanceof Error && (e.name === "AbortError" || e.name === "TimeoutError"));
      if (!busyNow) {
        if (e instanceof GeminiApiError) console.error(`[slip-scan] ${model} API error ${e.status}`, e.message);
        else console.error("[slip-scan] failed", e);
        throw failed();
      }
      console.warn(`[slip-scan] ${model} busy (${e instanceof GeminiApiError ? e.status : "timeout"}), trying the next model`);
      lastBusy = true;
    }
  }
  throw lastBusy ? busy() : failed();
}

export async function scanSlip(userId: number, slipId: number): Promise<{ slips: ScannedSlip[] }> {
  const provider = slipScanProvider();
  if (!provider) throw new ApiError(503, "ระบบสแกนใบนัดยังไม่เปิดใช้งาน — กรอกข้อมูลเองได้ตามปกติ");
  const slip = await getSlip(userId, slipId);
  if (!slip) throw notFound("ไม่พบรูปใบนัด");
  await assertAiScanConsent(userId); // the photo leaves the system (to the AI provider, abroad) only with consent

  const jpeg = Buffer.from(slip.data);
  const parsed = provider === "gemini" ? await readWithGemini(jpeg) : await readWithClaude(jpeg);
  if (!parsed) throw unreadable();

  const slips: ScannedSlip[] = [];
  for (const s of parsed.slips) {
    const date = isoDate(s.date_day, s.date_month, s.date_year);
    const time = s.time && /^([01]\d|2[0-3]):[0-5]\d$/.test(s.time) ? s.time : null;
    const out: ScannedSlip = {
      clinic_name: s.clinic_name?.trim() || null,
      clinic_phone: s.clinic_phone?.trim().slice(0, 30) || null,
      clinic_hn: s.hn?.trim().slice(0, 50) || null,
      pet_name: s.pet_name?.trim().slice(0, 100) || null,
      species: s.species,
      appointment_date: date,
      date_text: s.date_text,
      appointment_time: time,
      type: s.type,
      vaccines: s.type === "vaccine" ? s.vaccines.map((v) => v.trim()).filter(Boolean).slice(0, 10) : [],
      marked_services: s.marked_services,
      note: s.note?.trim() || null,
      uncertain: [...new Set<string>(s.uncertain_fields.map((f) => (f === "hn" ? "clinic_hn" : f === "date" ? "appointment_date" : f === "time" ? "appointment_time" : f)))],
    };
    if (!date) out.uncertain.push("appointment_date");
    // the same HN at the same clinic was recorded before → reuse what the owner confirmed then
    if (out.clinic_hn) {
      const prev = await runOutsideClinic(() =>
        queryOne<{ clinic_name: string; clinic_phone: string | null; pet_name: string; species: string | null }>(
          `SELECT clinic_name, clinic_phone, pet_name, species FROM external_appointments
            WHERE user_id = $1 AND clinic_hn = $2 ORDER BY created_at DESC LIMIT 1`,
          [userId, out.clinic_hn],
        ),
      );
      if (prev) {
        out.pet_name = prev.pet_name;
        out.species = prev.species ?? out.species;
        out.clinic_name = prev.clinic_name;
        out.clinic_phone = prev.clinic_phone ?? out.clinic_phone;
        out.uncertain = out.uncertain.filter((f) => !["pet_name", "species", "clinic_name", "clinic_phone"].includes(f));
      }
    }
    slips.push(out);
  }
  return { slips };
}
