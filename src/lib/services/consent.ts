import "server-only";
import type { PoolClient } from "pg";
import { ApiError, badRequest } from "../api";
import { query, queryOne, runOutsideClinic } from "../db";
import { PRIVACY_VERSION } from "../privacy";

// PDPA consent records (db/migrations/015_privacy_consent.sql). Account-level: always outside the clinic context.

type Kind = "privacy" | "ai_scan" | "clinic_dpa";
type Q = Pick<PoolClient, "query">;

/** Sign-up bodies must carry accept_privacy: true (the checkbox under the form). */
export function requirePrivacyAccepted(b: Record<string, unknown>) {
  if (b.accept_privacy !== true) throw badRequest("กรุณาอ่านและยอมรับนโยบายความเป็นส่วนตัวก่อนสมัคร", { code: "PRIVACY_REQUIRED" });
}

/** Records acceptance of the current notice inside the sign-up transaction. */
export async function acceptPrivacyTx(c: Q, userId: number) {
  await c.query(`UPDATE users SET privacy_version = $2, privacy_accepted_at = now() WHERE user_id = $1`, [userId, PRIVACY_VERSION]);
  await c.query(`INSERT INTO consent_events (user_id, kind, version, granted) VALUES ($1, 'privacy', $2, true)`, [userId, PRIVACY_VERSION]);
}

/** A new clinic accepts the data-processor terms (same notice version) through its manager. */
export async function acceptClinicDpaTx(c: Q, clinicId: number, userId: number) {
  await c.query(`UPDATE clinics SET dpa_version = $2, dpa_accepted_at = now(), dpa_accepted_by = $3 WHERE clinic_id = $1`, [clinicId, PRIVACY_VERSION, userId]);
  await c.query(`INSERT INTO consent_events (user_id, kind, version, granted) VALUES ($1, 'clinic_dpa', $2, true)`, [userId, PRIVACY_VERSION]);
}

export type ConsentState = { privacy_version: string | null; privacy_ok: boolean; current_version: string; ai_scan_consent: boolean };

export async function consentState(userId: number): Promise<ConsentState> {
  const u = await runOutsideClinic(() =>
    queryOne<{ privacy_version: string | null; ai_scan_consent_at: string | null }>(`SELECT privacy_version, ai_scan_consent_at FROM users WHERE user_id = $1`, [userId]),
  );
  return {
    privacy_version: u?.privacy_version ?? null,
    privacy_ok: u?.privacy_version === PRIVACY_VERSION,
    current_version: PRIVACY_VERSION,
    ai_scan_consent: !!u?.ai_scan_consent_at,
  };
}

async function log(userId: number, kind: Kind, granted: boolean) {
  await query(`INSERT INTO consent_events (user_id, kind, version, granted) VALUES ($1, $2, $3, $4)`, [userId, kind, PRIVACY_VERSION, granted]);
}

/**
 * Signed-in changes: { privacy: true } accepts the current notice (existing accounts, or after it changed);
 * { ai_scan: true | false } gives or withdraws consent to AI slip reading (pet owners).
 */
export async function updateConsent(userId: number, isOwner: boolean, b: Record<string, unknown>) {
  if (b.privacy !== undefined && b.privacy !== true) throw badRequest("ยอมรับนโยบายได้เท่านั้น — ถ้าไม่ต้องการให้ระบบเก็บข้อมูล ติดต่อขอลบบัญชีได้");
  if (b.ai_scan !== undefined && typeof b.ai_scan !== "boolean") throw badRequest("ai_scan ต้องเป็น true หรือ false");
  if (b.privacy === undefined && b.ai_scan === undefined) throw badRequest("ไม่มีรายการที่จะบันทึก");
  if (b.ai_scan !== undefined && !isOwner) throw new ApiError(403, "สำหรับบัญชีเจ้าของสัตว์เลี้ยง");
  await runOutsideClinic(async () => {
    if (b.privacy === true) {
      await query(`UPDATE users SET privacy_version = $2, privacy_accepted_at = now() WHERE user_id = $1`, [userId, PRIVACY_VERSION]);
      await log(userId, "privacy", true);
    }
    if (b.ai_scan !== undefined) {
      await query(`UPDATE users SET ai_scan_consent_at = CASE WHEN $2 THEN now() END WHERE user_id = $1`, [userId, b.ai_scan]);
      await log(userId, "ai_scan", b.ai_scan as boolean);
    }
  });
  return consentState(userId);
}

/** Slip photos go to the AI provider only with the owner's consent. */
export async function assertAiScanConsent(userId: number) {
  if (!(await consentState(userId)).ai_scan_consent)
    throw new ApiError(403, "ต้องยินยอมให้ AI อ่านรูปใบนัดก่อน (ส่งรูปไปประมวลผลที่ผู้ให้บริการต่างประเทศ)", { code: "AI_CONSENT_REQUIRED" });
}
