import { body, route } from "@/lib/api";
import { consentState, updateConsent } from "@/lib/services/consent";

/** GET /api/auth/consent — any signed-in account: { privacy_version, privacy_ok, current_version, ai_scan_consent } */
export const GET = route("any", async ({ user }) => consentState(user.userId), { inactiveClinic: true, noClinic: true });

/**
 * POST /api/auth/consent { privacy?: true, ai_scan?: boolean } — accept the current privacy notice, and/or (pet
 * owners) give or withdraw consent to AI slip reading. Every change is kept in consent_events.
 */
export const POST = route(
  "any",
  async ({ req, user }) => updateConsent(user.userId, user.roles.includes("OWNER"), await body(req)),
  { inactiveClinic: true, noClinic: true },
);
