import "server-only";
import { inBackground } from "../background";
import { importPKCS8, SignJWT } from "jose";
import { query, runOutsideClinic } from "../db";

// In-app notifications (+ mobile push for owner accounts). Clinic notifications are shared by all of
// the clinic's staff; owner notifications belong to one app account. Written outside the clinic
// context because the clinic notified is often not the one making the request.

export type NewNotification = {
  kind: string;
  title: string;
  body?: string | null;
  link?: string | null;
  refType?: string;
  refId?: number;
  /** Push only (not stored): lets the app show the pet's avatar and the clinic in its banner. */
  pet?: string;
  clinic?: string;
};

export function notifyClinic(clinicId: number, n: NewNotification) {
  return runOutsideClinic(() =>
    query(
      `INSERT INTO notifications (clinic_id, kind, title, body, link, ref_type, ref_id) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [clinicId, n.kind, n.title, n.body ?? null, n.link ?? null, n.refType ?? null, n.refId ?? null],
    ),
  );
}

export async function notifyUser(userId: number, n: NewNotification) {
  await runOutsideClinic(() =>
    query(
      `INSERT INTO notifications (user_id, kind, title, body, link, ref_type, ref_id) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [userId, n.kind, n.title, n.body ?? null, n.link ?? null, n.refType ?? null, n.refId ?? null],
    ),
  );
  // push is best-effort: the in-app notification is the record
  inBackground(sendPush(userId, n), "push");
}

// ---------------------------------------------------------------------
// Push via Firebase Cloud Messaging HTTP v1 (Android + iOS through FCM).
// Off until FCM_PROJECT_ID, FCM_CLIENT_EMAIL and FCM_PRIVATE_KEY (a service account) are set.
// ---------------------------------------------------------------------
const fcmConfigured = () => !!(process.env.FCM_PROJECT_ID && process.env.FCM_CLIENT_EMAIL && process.env.FCM_PRIVATE_KEY);

let cachedToken: { value: string; exp: number } | null = null;
async function fcmAccessToken(): Promise<string> {
  if (cachedToken && cachedToken.exp > Date.now() + 60_000) return cachedToken.value;
  const key = await importPKCS8(process.env.FCM_PRIVATE_KEY!.replace(/\\n/g, "\n"), "RS256");
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/firebase.messaging" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(process.env.FCM_CLIENT_EMAIL!)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt()
    .setExpirationTime("1h")
    .sign(key);
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  const data = (await res.json()) as { access_token?: string; expires_in?: number };
  if (!res.ok || !data.access_token) throw new Error(`FCM auth failed: ${res.status}`);
  cachedToken = { value: data.access_token, exp: Date.now() + (data.expires_in ?? 3600) * 1000 };
  return cachedToken.value;
}

async function sendPush(userId: number, n: NewNotification) {
  if (!fcmConfigured()) return;
  const tokens = await runOutsideClinic(() =>
    query<{ token: string }>(
      `SELECT d.token FROM device_tokens d JOIN users u ON u.user_id = d.user_id
        WHERE d.user_id = $1 AND d.platform IN ('android','ios') AND COALESCE((u.notify_prefs->>'push')::boolean, true)`,
      [userId],
    ),
  );
  if (!tokens.length) return;
  const access = await fcmAccessToken();
  const url = `https://fcm.googleapis.com/v1/projects/${process.env.FCM_PROJECT_ID}/messages:send`;
  for (const { token } of tokens) {
    const res = await fetch(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${access}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: n.title, body: n.body ?? "" },
          data: {
            kind: n.kind,
            link: n.link ?? "",
            ref_type: n.refType ?? "",
            ref_id: n.refId != null ? String(n.refId) : "",
            pet: n.pet ?? "",
            clinic: n.clinic ?? "",
          },
        },
      }),
    });
    if (res.ok) continue;
    // Forget the token only when FCM says the token itself is dead: app uninstalled / token rotated
    // (UNREGISTERED, 404) or made for another Firebase project (SENDER_ID_MISMATCH). INVALID_ARGUMENT
    // is not enough — a mistake in our message gives it too, and would wipe every phone's token.
    const err = (await res.json().catch(() => ({}))) as { error?: { status?: string; details?: { errorCode?: string }[] } };
    const code = err.error?.details?.find((d) => d.errorCode)?.errorCode;
    if (code === "UNREGISTERED" || code === "SENDER_ID_MISMATCH" || (res.status === 404 && err.error?.status === "NOT_FOUND"))
      await runOutsideClinic(() => query(`DELETE FROM device_tokens WHERE token = $1`, [token]));
    else console.error("push send failed", res.status, err.error?.status, code);
  }
}
