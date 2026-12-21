/**
 * Backend integration tests (ตารางที่ 6.2 TC-BE-01 … TC-BE-06 + extra RBAC/concurrency cases)
 * Runs against a live server + seeded DB:
 *   npm run db:reset && npm run dev   (another terminal)   then   npm run test:api
 * BASE_URL defaults to http://localhost:3000
 */
import { test, before } from "node:test";
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { rm } from "node:fs/promises";
import path from "node:path";
import { createHash } from "node:crypto";
import { Client } from "pg";

if (existsSync(".env.local")) process.loadEnvFile(".env.local");
const BASE = (process.env.BASE_URL ?? process.env.APP_URL ?? "http://localhost:3000") + "/api";

type Res = { status: number; body: any };
/**
 * Auth headers. The demo owner (owner@vet.local) is linked to two clinics, and a session looks at one of
 * them: requests with that token are pinned to the reception's clinic (X-Clinic-Id, as the portal does),
 * so "your pet" / "not your pet" checks run against the clinic the test data is created in.
 */
const auth = (token?: string): Record<string, string> => ({
  ...(token ? { Authorization: `Bearer ${token}` } : {}),
  ...(token && token === owner && ownerClinic ? { "X-Clinic-Id": String(ownerClinic) } : {}),
});
async function call(method: string, path: string, token?: string, payload?: unknown): Promise<Res> {
  const r = await fetch(BASE + path, {
    method,
    headers: { "Content-Type": "application/json", ...auth(token) },
    body: payload === undefined ? undefined : JSON.stringify(payload),
  });
  const text = await r.text();
  let body: any = text;
  try {
    body = JSON.parse(text);
  } catch {
    /* non-json */
  }
  return { status: r.status, body };
}
const login = async (email: string) => (await call("POST", "/auth/login", undefined, { email, password: "password123" })).body.access_token as string;

const db = new Client({ connectionString: process.env.DATABASE_URL });
let recep: string, vet: string, owner: string;
let ownerClinic: number | null = null;
let amoxId: number;

before(async () => {
  await db.connect();
  [recep, vet, owner] = await Promise.all([
    login("reception@vet.local"),
    login("vet@vet.local"),
    login("owner@vet.local"),
  ]);
  amoxId = (await db.query(`SELECT medicine_id FROM medicines WHERE code = 'MED-AMX250'`)).rows[0].medicine_id;
  ownerClinic = (await db.query(`SELECT clinic_id FROM users WHERE email = 'reception@vet.local'`)).rows[0].clinic_id;
});

/** Opens a queue ticket for a fresh pet and calls it in → IN_PROGRESS visit id */
async function inProgressVisit(): Promise<number> {
  const o = await call("POST", "/owners", recep, { full_name: "ทดสอบ ระบบ", phone: "080-000-" + Math.floor(Math.random() * 9000 + 1000) });
  const p = await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "TestPet", species: "dog" });
  const v = await call("POST", "/visits", recep, { pet_id: p.body.pet_id, chief_complaint: "ทดสอบ" });
  assert.equal(v.status, 201, JSON.stringify(v.body));
  const c = await call("PATCH", `/visits/${v.body.visit_id}/call`, vet);
  assert.equal(c.status, 200, JSON.stringify(c.body));
  return v.body.visit_id;
}

test("TC-BE-01 login with valid credentials → 200 + JWT access token", async () => {
  const r = await call("POST", "/auth/login", undefined, { email: "manager@vet.local", password: "password123" });
  assert.equal(r.status, 200);
  assert.match(r.body.access_token, /^[\w-]+\.[\w-]+\.[\w-]+$/);
  assert.ok(r.body.refresh_token);
  assert.equal(r.body.expires_in, 1800);
  const me = await call("GET", "/auth/me", r.body.access_token);
  assert.equal(me.status, 200);
  assert.deepEqual(me.body.roles, ["MANAGER"]);

  const bad = await call("POST", "/auth/login", undefined, { email: "manager@vet.local", password: "wrong" });
  assert.equal(bad.status, 401);
});

test("TC-BE-02 Owner calling the sales/dashboard endpoint → 403", async () => {
  const r = await call("GET", "/reports/dashboard", owner);
  assert.equal(r.status, 403);
  assert.equal((await call("GET", "/reports/dashboard")).status, 401, "no token → 401");
  assert.equal((await call("POST", "/stock-lots", recep, {})).status, 403, "receptionist cannot receive stock");
  assert.equal((await call("PATCH", "/visits/1/call", recep)).status, 403, "only vets call the queue");
});

test("TC-BE-03 open a new queue ticket → visits row with status WAITING", async () => {
  const pet = (await db.query(`SELECT pet_id FROM pets p WHERE NOT EXISTS (
     SELECT 1 FROM visits v WHERE v.pet_id = p.pet_id AND v.visit_date = (now() AT TIME ZONE 'Asia/Bangkok')::date
       AND v.status IN ('WAITING','IN_PROGRESS','DISPENSING')) LIMIT 1`)).rows[0];
  const r = await call("POST", "/visits", recep, { pet_id: pet.pet_id, chief_complaint: "ไอ จาม" });
  assert.equal(r.status, 201, JSON.stringify(r.body));
  assert.equal(r.body.status, "WAITING");
  assert.ok(r.body.queue_no > 0);
  const dup = await call("POST", "/visits", recep, { pet_id: pet.pet_id });
  assert.equal(dup.status, 409, "same pet cannot be queued twice in a day");
  const call1 = await call("PATCH", `/visits/${r.body.visit_id}/call`, vet);
  assert.equal(call1.body.status, "IN_PROGRESS");
});

test("TC-BE-04 FEFO: Amoxicillin x10 is taken from the lot that expires first", async () => {
  const lotsBefore = (await db.query(
    `SELECT lot_id, lot_number, qty_remaining FROM stock_lots WHERE medicine_id = $1 AND qty_remaining > 0 AND exp_date > CURRENT_DATE
      ORDER BY exp_date`, [amoxId])).rows;
  const r = await call("POST", "/stock-lots/dispense", vet, { items: [{ medicine_id: amoxId, quantity: 10 }] });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  const alloc = r.body.dispensed[0].allocations;
  assert.equal(alloc[0].lot_id, lotsBefore[0].lot_id, "first allocation must be the earliest-expiring lot");
  const firstTake = Math.min(10, lotsBefore[0].qty_remaining);
  assert.equal(alloc[0].quantity, firstTake);
  if (firstTake < 10) assert.equal(alloc[1].lot_id, lotsBefore[1].lot_id, "remainder split into the next lot");
  assert.equal(alloc.reduce((s: number, a: any) => s + a.quantity, 0), 10);
});

test("TC-BE-05 insufficient stock → 400 and nothing is deducted (rollback)", async () => {
  const sum = async () => (await db.query(`SELECT sum(qty_remaining)::int AS s FROM stock_lots`)).rows[0].s;
  const before = await sum();
  const avail = (await db.query(
    `SELECT sum(qty_remaining)::int AS s FROM stock_lots WHERE medicine_id = $1 AND exp_date > CURRENT_DATE`, [amoxId])).rows[0].s;
  // first item is valid, second exceeds stock → whole request must roll back
  const r = await call("POST", "/stock-lots/dispense", vet, {
    items: [{ medicine_id: amoxId, quantity: 1 }, { medicine_id: amoxId, quantity: avail + 1 }],
  });
  assert.equal(r.status, 400);
  assert.equal(await sum(), before, "stock unchanged after rollback");

  // same guarantee inside the treatment transaction
  const visitId = await inProgressVisit();
  const t = await call("POST", `/visits/${visitId}/treatment`, vet, {
    symptoms: "x", diagnosis: "y", prescriptions: [{ medicine_id: amoxId, quantity: 999999 }],
  });
  assert.equal(t.status, 400);
  assert.equal(await sum(), before);
  const left = (await db.query(`SELECT count(*)::int AS n FROM treatments WHERE visit_id = $1`, [visitId])).rows[0].n;
  assert.equal(left, 0, "no treatment row persisted");
  const v = (await db.query(`SELECT status FROM visits WHERE visit_id = $1`, [visitId])).rows[0];
  assert.equal(v.status, "IN_PROGRESS");
});

test("TC-BE-06 confirm treatment and pay → invoices + invoice_items complete, visit COMPLETED", async () => {
  const visitId = await inProgressVisit();
  const vaccine = (await db.query(`SELECT medicine_id FROM medicines WHERE code = 'VAC-RAB'`)).rows[0].medicine_id;
  const t = await call("POST", `/visits/${visitId}/treatment`, vet, {
    symptoms: "ซึม", diagnosis: "Mild fever", temperature_c: 39.4,
    prescriptions: [{ medicine_id: amoxId, quantity: 14, dosage: "1 เม็ด เช้า-เย็น" }],
    vaccinations: [{ medicine_id: vaccine, next_due_date: "2099-01-01" }],
  });
  assert.equal(t.status, 201, JSON.stringify(t.body));
  assert.equal(t.body.visit_status, "DISPENSING");

  const items = (await db.query(`SELECT item_type, quantity, amount FROM invoice_items WHERE invoice_id = $1 ORDER BY item_id`, [t.body.invoice_id])).rows;
  assert.deepEqual(items.map((i) => i.item_type), ["exam", "medicine", "vaccine"]);
  const inv = (await db.query(`SELECT subtotal, total FROM invoices WHERE invoice_id = $1`, [t.body.invoice_id])).rows[0];
  const sumItems = items.reduce((s, i) => s + Number(i.amount), 0);
  assert.equal(Number(inv.subtotal), sumItems);

  const pay = await call("POST", "/invoices/pay", recep, { invoice_id: t.body.invoice_id, payment_method: "cash", paid_amount: sumItems + 100 });
  assert.equal(pay.status, 200, JSON.stringify(pay.body));
  assert.equal(pay.body.status, "paid");
  assert.equal(pay.body.change, 100);
  const v = (await db.query(`SELECT status FROM visits WHERE visit_id = $1`, [visitId])).rows[0];
  assert.equal(v.status, "COMPLETED");
  assert.equal((await call("POST", "/invoices/pay", recep, { invoice_id: t.body.invoice_id, payment_method: "cash" })).status, 409);

  const pdf = await fetch(`${BASE}/invoices/${t.body.invoice_id}/pdf`, { headers: { Authorization: `Bearer ${recep}` } });
  assert.equal(pdf.status, 200);
  assert.equal(pdf.headers.get("content-type"), "application/pdf");
});

test("EXTRA boarding double-booking is rejected under concurrency", async () => {
  const cage = (await db.query(`SELECT cage_id FROM cages WHERE code = 'C-03'`)).rows[0].cage_id;
  const pets = (await db.query(`SELECT pet_id FROM pets ORDER BY pet_id LIMIT 2`)).rows;
  const d = (n: number) => new Date(Date.now() + n * 864e5).toISOString().slice(0, 10);
  const off = 40 + Math.floor(Math.random() * 900) * 4;
  const [a, b] = await Promise.all(
    pets.map((p) => call("POST", "/boardings/check-in", recep, { pet_id: p.pet_id, cage_id: cage, check_in_date: d(off), check_out_date: d(off + 3) })),
  );
  const statuses = [a.status, b.status].sort();
  assert.deepEqual(statuses, [201, 409], JSON.stringify([a.body, b.body]));
});

test("EXTRA refresh token rotation: old token works only for a short grace period, and never after sign-out", async () => {
  const l = await call("POST", "/auth/login", undefined, { email: "vet@vet.local", password: "password123" });
  const r1 = await call("POST", "/auth/refresh", undefined, { refresh_token: l.body.refresh_token });
  assert.equal(r1.status, 200);
  assert.ok(r1.body.access_token);
  const refresh = (t: string) => call("POST", "/auth/refresh", undefined, { refresh_token: t });
  const hash = createHash("sha256").update(l.body.refresh_token).digest("hex");
  const deadline = async () => (await db.query(`SELECT expires_at, expires_at <= now() + interval '2 minutes' AS short FROM refresh_tokens WHERE token_hash = $1`, [hash])).rows[0];

  // the reply was lost: the phone asks again with the token it still has
  const first = await deadline();
  assert.ok(first, "token row found");
  assert.equal(first.short, true, "replaced token ends within the grace period");
  assert.equal((await refresh(l.body.refresh_token)).status, 200, "accepted again in the grace period");
  assert.equal(+(await deadline()).expires_at, +first.expires_at, "asking again does not extend it");

  // grace over
  await db.query(`UPDATE refresh_tokens SET expires_at = now() - interval '1 second' WHERE token_hash = $1`, [hash]);
  assert.equal((await refresh(l.body.refresh_token)).status, 401);

  // signed out: no grace
  assert.equal((await call("POST", "/auth/logout", undefined, { refresh_token: r1.body.refresh_token })).status, 200);
  assert.equal((await refresh(r1.body.refresh_token)).status, 401);
});

test("EXTRA owner can only read their own pets", async () => {
  // both in the clinic the owner's requests are pinned to (the account is linked to more than one)
  const mine = (await db.query(`SELECT p.pet_id FROM pets p JOIN owners o ON o.owner_id = p.owner_id JOIN users u ON u.user_id = o.user_id
                                  WHERE u.email = 'owner@vet.local' AND o.clinic_id = $1 LIMIT 1`, [ownerClinic])).rows[0].pet_id;
  const other = (await db.query(`SELECT p.pet_id FROM pets p JOIN owners o ON o.owner_id = p.owner_id WHERE o.user_id IS NULL AND o.clinic_id = $1 LIMIT 1`, [ownerClinic])).rows[0].pet_id;
  assert.equal((await call("GET", `/pets/${mine}`, owner)).status, 200);
  assert.equal((await call("GET", `/pets/${other}`, owner)).status, 403);
});

test("AUTH register: send OTP → verify OTP (wrong code counted) → register with the ticket → OWNER account", async () => {
  const email = `reg${Date.now()}@example.com`;
  const profile = { full_name: "สมัคร ใหม่", phone: "081-234-5678", password: "Secret123", accept_privacy: true };

  const sent = await call("POST", "/auth/register/send-otp", undefined, { email });
  assert.equal(sent.status, 200, JSON.stringify(sent.body));
  assert.match(sent.body.dev_otp, /^\d{6}$/, "dev OTP returned when SMTP is not configured");
  assert.equal((await call("POST", "/auth/register/send-otp", undefined, { email })).status, 429, "resend inside the cooldown");

  // cannot register before the e-mail is verified, nor with a forged ticket
  assert.equal((await call("POST", "/auth/register", undefined, profile)).status, 401);
  assert.equal((await call("POST", "/auth/register", undefined, { ...profile, verification_token: "forged.token.x" })).status, 401);

  const wrong = sent.body.dev_otp === "000000" ? "111111" : "000000";
  const bad = await call("POST", "/auth/register/verify-otp", undefined, { email, otp: wrong });
  assert.equal(bad.status, 400);
  assert.match(bad.body.error, /เหลือ 4 ครั้ง/);
  const attempts = await db.query(`SELECT attempts FROM otp_codes WHERE email = $1`, [email]);
  assert.equal(attempts.rows[0].attempts, 1, "wrong attempt is persisted (not rolled back)");

  const ok = await call("POST", "/auth/register/verify-otp", undefined, { email, otp: sent.body.dev_otp });
  assert.equal(ok.status, 200, JSON.stringify(ok.body));
  assert.equal(ok.body.verified, true);
  assert.equal((await db.query(`SELECT 1 FROM users WHERE email = $1`, [email])).rowCount, 0, "verifying does not create the account");
  assert.equal((await call("POST", "/auth/register/verify-otp", undefined, { email, otp: sent.body.dev_otp })).status, 400, "OTP is single-use");

  const ticket = ok.body.verification_token as string;
  assert.equal((await call("POST", "/auth/register", undefined, { ...profile, password: "short", verification_token: ticket })).status, 400);
  const noConsent = await call("POST", "/auth/register", undefined, { ...profile, accept_privacy: false, verification_token: ticket });
  assert.equal(noConsent.status, 400, "the privacy notice must be accepted");
  assert.equal(noConsent.body.details?.code, "PRIVACY_REQUIRED");
  const reg = await call("POST", "/auth/register", undefined, { ...profile, verification_token: ticket });
  assert.equal(reg.status, 200, JSON.stringify(reg.body));
  const pv = await db.query(`SELECT u.privacy_version, (SELECT count(*)::int FROM consent_events e WHERE e.user_id = u.user_id AND e.kind = 'privacy' AND e.granted) AS events
                               FROM users u WHERE u.email = $1`, [email]);
  assert.ok(pv.rows[0].privacy_version, "accepted version recorded");
  assert.equal(pv.rows[0].events, 1, "consent kept as evidence");
  assert.deepEqual(reg.body.user.roles, ["OWNER"]);
  assert.equal(reg.body.user.email, email, "e-mail comes from the verified ticket");
  assert.equal(reg.body.user.owner_id, null, "the account belongs to no clinic until one links it");
  assert.equal((await call("POST", "/auth/register", undefined, { ...profile, verification_token: ticket })).status, 409, "ticket reuse");
  assert.equal((await call("POST", "/auth/register/send-otp", undefined, { email })).status, 409, "registered e-mail");

  const li = await call("POST", "/auth/login", undefined, { email, password: profile.password });
  assert.equal(li.status, 200);
  assert.equal((await call("GET", "/reports/dashboard", li.body.access_token)).status, 403);
});

/** Registers a fresh owner account through the OTP flow; returns its e-mail and session. */
async function newAccount(prefix: string, password = "Secret123") {
  const email = `${prefix}${Date.now()}${Math.floor(Math.random() * 1000)}@example.com`;
  const s = await call("POST", "/auth/register/send-otp", undefined, { email });
  const v = await call("POST", "/auth/register/verify-otp", undefined, { email, otp: s.body.dev_otp });
  const r = await call("POST", "/auth/register", undefined, {
    full_name: "ทดสอบ บัญชี",
    phone: "084-444-5555",
    password,
    verification_token: v.body.verification_token,
    accept_privacy: true,
  });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  return { email, session: r.body };
}

test("AUTH forgot password → OTP → reset revokes old refresh tokens and sets the new password", async () => {
  const { email, session } = await newAccount("fp", "Oldpass123");
  const oldRefresh = session.refresh_token as string;

  // unknown e-mail gets the same 200 response (no account enumeration) and no code
  const unknown = await call("POST", "/auth/forgot-password", undefined, { email: `nobody${Date.now()}@example.com` });
  assert.equal(unknown.status, 200);
  assert.equal(unknown.body.dev_otp, undefined);

  const f = await call("POST", "/auth/forgot-password", undefined, { email });
  assert.equal(f.status, 200);
  assert.match(f.body.dev_otp, /^\d{6}$/);

  // the password can only be changed with a ticket from verify-otp
  assert.equal((await call("POST", "/auth/reset-password", undefined, { new_password: "Newpass456" })).status, 401);
  const wrong = f.body.dev_otp === "000000" ? "111111" : "000000";
  const bad = await call("POST", "/auth/forgot-password/verify-otp", undefined, { email, otp: wrong });
  assert.equal(bad.status, 400);
  assert.match(bad.body.error, /เหลือ 4 ครั้ง/);
  const v = await call("POST", "/auth/forgot-password/verify-otp", undefined, { email, otp: f.body.dev_otp });
  assert.equal(v.status, 200, JSON.stringify(v.body));
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Oldpass123" })).status, 200, "verifying alone changes nothing");

  const reset = await call("POST", "/auth/reset-password", undefined, { reset_token: v.body.reset_token, new_password: "Newpass456" });
  assert.equal(reset.status, 200, JSON.stringify(reset.body));
  const again = await call("POST", "/auth/reset-password", undefined, { reset_token: v.body.reset_token, new_password: "Hijack999" });
  assert.equal(again.status, 401, "reset ticket is single use");
  assert.equal((await call("POST", "/auth/refresh", undefined, { refresh_token: oldRefresh })).status, 401, "old sessions revoked");
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Oldpass123" })).status, 401);
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Newpass456" })).status, 200);
});

test("AUTH OTP is burned after 5 wrong attempts", async () => {
  const email = `brute${Date.now()}@example.com`;
  const r = await call("POST", "/auth/register/send-otp", undefined, { email });
  const wrong = r.body.dev_otp === "000000" ? "111111" : "000000";
  for (let i = 0; i < 5; i++) await call("POST", "/auth/register/verify-otp", undefined, { email, otp: wrong });
  const late = await call("POST", "/auth/register/verify-otp", undefined, { email, otp: r.body.dev_otp });
  assert.equal(late.status, 400, "correct code no longer accepted");
});

test("AUTH Google endpoints: providers flag, redirect when not configured, pending/complete need a ticket", async () => {
  const p = await call("GET", "/auth/providers");
  assert.equal(p.status, 200);
  assert.equal(typeof p.body.google, "boolean");
  const g = await fetch(BASE + "/auth/google", { redirect: "manual" });
  assert.equal(g.status, 307);
  const loc = g.headers.get("location") ?? "";
  if (p.body.google) assert.match(loc, /^https:\/\/accounts\.google\.com\//);
  else assert.match(loc, /\/login\?error=google_not_configured$/);
  assert.equal((await call("GET", "/auth/google/pending")).status, 404);
  assert.equal((await call("POST", "/auth/google/complete", undefined, { full_name: "x", phone: "0812345678" })).status, 401);
  const cb = await fetch(BASE + "/auth/google/callback?code=x&state=forged", { redirect: "manual" });
  assert.match(cb.headers.get("location") ?? "", /error=google_state/, "callback without matching state cookie is rejected");
});

test("AUTH 5 wrong passwords lock the account (429, even with the right password); reset password unlocks", async () => {
  const { email } = await newAccount("lock");
  for (let i = 1; i <= 4; i++) {
    const r = await call("POST", "/auth/login", undefined, { email, password: "WrongPass1" });
    assert.equal(r.status, 401);
    assert.match(r.body.error, new RegExp(`เหลือ ${5 - i} ครั้ง`));
  }
  const fifth = await call("POST", "/auth/login", undefined, { email, password: "WrongPass1" });
  assert.equal(fifth.status, 429, "5th wrong password locks");
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Secret123" })).status, 429, "locked even with correct password");

  const f = await call("POST", "/auth/forgot-password", undefined, { email });
  const v = await call("POST", "/auth/forgot-password/verify-otp", undefined, { email, otp: f.body.dev_otp });
  const reset = await call("POST", "/auth/reset-password", undefined, { reset_token: v.body.reset_token, new_password: "Unlock789" });
  assert.equal(reset.status, 200, JSON.stringify(reset.body));
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Unlock789" })).status, 200, "reset unlocks");
  assert.equal((await db.query(`SELECT 1 FROM login_throttle WHERE email = $1`, [email])).rowCount, 0);
});

test("AUTH lockout behaves the same for unknown e-mails; concurrent guesses cannot exceed the limit", async () => {
  const ghost = `ghost${Date.now()}@example.com`;
  const results = await Promise.all(Array.from({ length: 8 }, () => call("POST", "/auth/login", undefined, { email: ghost, password: "Guess1234" })));
  const codes = results.map((r) => r.status).sort();
  assert.equal(codes.filter((c) => c === 401).length, 4, "exactly 4 plain failures");
  assert.equal(codes.filter((c) => c === 429).length, 4, "5th failure locks, the rest are rejected as locked");
});

test("AUTH a new OTP request deletes the previous code; expired codes are purged", async () => {
  const email = `otp${Date.now()}@example.com`;
  const first = await call("POST", "/auth/register/send-otp", undefined, { email });
  await db.query(`UPDATE otp_rate SET last_sent_at = now() - interval '2 minutes' WHERE email = $1`, [email]); // skip the 60 s cooldown
  const second = await call("POST", "/auth/register/send-otp", undefined, { email });
  assert.equal(second.status, 200, JSON.stringify(second.body));
  assert.equal((await db.query(`SELECT 1 FROM otp_codes WHERE email = $1`, [email])).rowCount, 1, "only the newest code is stored");
  if (first.body.dev_otp !== second.body.dev_otp) {
    assert.equal((await call("POST", "/auth/register/verify-otp", undefined, { email, otp: first.body.dev_otp })).status, 400, "old code invalid");
  }

  // expire the live code, then any OTP request runs the purge
  await db.query(`UPDATE otp_codes SET expires_at = now() - interval '1 second' WHERE email = $1`, [email]);
  await call("POST", "/auth/forgot-password", undefined, { email: `sweep${Date.now()}@example.com` });
  assert.equal((await db.query(`SELECT 1 FROM otp_codes WHERE email = $1`, [email])).rowCount, 0, "expired code deleted");
  assert.equal((await call("POST", "/auth/register/verify-otp", undefined, { email, otp: second.body.dev_otp })).status, 400);
});


// ---------------------------------------------------------------------
// Multi-clinic (SaaS): sign-up → licence gate → activation, Row-Level Security isolation, PromptPay QR
// ---------------------------------------------------------------------
const TEST_CLINIC_PREFIX = "คลินิกทดสอบอัตโนมัติ";

function goodLicence(clinicName: string) {
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });
  const y = Number(today.slice(0, 4));
  const issue = `${y - 1}-01-15`;
  const expiry = `${y + 2}-01-14`; // issue + 3 years − 1 day
  const loc = { house_no: "9/9", moo: "2", soi: null, road: "ทดสอบ", subdistrict: "สุเทพ", district: "เมืองเชียงใหม่", province: "เชียงใหม่" };
  const markers = { garuda: true, photo: true, signature: true, seal: true };
  const doc = { clinic_name: clinicName, clinic_type: "no_overnight", capacity: null, vet_class: "ชั้นหนึ่ง", vet_branch: "เวชกรรม",
    location: loc, issue_date: issue, expiry_date: expiry, issuer_name: "ปศุสัตว์จังหวัดเชียงใหม่", markers };
  return {
    ss3: { ...doc, license_no: `ชม ${Math.floor(Math.random() * 900) + 10}/${y + 542}`, licensee_name: "นาย ทดสอบ ระบบ" },
    ss4: { ...doc, license_no: `ชม ${Math.floor(Math.random() * 900) + 10}/${y + 542}`, licensee_name: "น.สพ. ทดสอบ ระบบ", vet_license_no: "1-5555/2560" },
    vet_license: { license_no: "1-5555/2560", vet_name: "ทดสอบ  ระบบ", vet_class: "ชั้นหนึ่ง", issue_date: `${y - 3}-04-01`, expiry_date: `${y + 2}-03-31` },
  };
}

async function upload(token: string, kind: string, bytes: Uint8Array<ArrayBuffer>, name: string) {
  const fd = new FormData();
  fd.set("kind", kind);
  fd.set("file", new Blob([bytes]), name);
  const r = await fetch(BASE + "/clinic/documents", { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: fd });
  return { status: r.status, body: await r.json() };
}

test("CLINIC sign-up → locked until licences pass the Gatekeeper → active; data isolated from other clinics", async () => {
  // 1) verified e-mail + clinic details → pending clinic + MANAGER session
  const email = `clinic${Date.now()}@example.com`;
  const sent = await call("POST", "/auth/register/send-otp", undefined, { email });
  const ok = await call("POST", "/auth/register/verify-otp", undefined, { email, otp: sent.body.dev_otp });
  const name = `${TEST_CLINIC_PREFIX} ${Date.now()}`;
  const reg = await call("POST", "/auth/register/clinic", undefined, {
    verification_token: ok.body.verification_token,
    clinic: { name, clinic_type: "no_overnight", phone: "053-000-000", address: "9/9 ต.สุเทพ อ.เมือง", province: "เชียงใหม่" },
    full_name: "ผู้จัดการ ทดสอบ", phone: "081-111-2222", password: "Secret123", accept_privacy: true,
  });
  assert.equal(reg.status, 200, JSON.stringify(reg.body));
  const dpa = await db.query(`SELECT c.dpa_version, c.dpa_accepted_by, u.user_id, u.privacy_version FROM users u JOIN clinics c USING (clinic_id) WHERE u.email = $1`, [email]);
  assert.ok(dpa.rows[0].dpa_version && dpa.rows[0].privacy_version, "manager accepted the notice and the clinic the processor terms");
  assert.equal(dpa.rows[0].dpa_accepted_by, dpa.rows[0].user_id);
  assert.deepEqual(reg.body.user.roles, ["MANAGER"]);
  const mgr = reg.body.access_token as string;
  const clinicId = (await db.query(`SELECT clinic_id, status FROM users JOIN clinics USING (clinic_id) WHERE users.email = $1`, [email])).rows[0];
  assert.equal(clinicId.status, "pending_license");

  // 2) everything except onboarding is locked
  const locked = await call("GET", "/owners", mgr);
  assert.equal(locked.status, 403);
  assert.equal(locked.body.details.code, "CLINIC_NOT_ACTIVE");
  assert.equal((await call("GET", "/auth/me", mgr)).body.clinic.status, "pending_license");
  assert.equal((await call("GET", "/clinic", mgr)).status, 200);

  // 3) files: content-sniffed, all three required
  const pdf = new TextEncoder().encode("%PDF-1.4\n% test licence\n");
  assert.equal((await upload(mgr, "SS3", new TextEncoder().encode("not a pdf"), "x.pdf")).status, 400, "content, not extension");
  const licence = goodLicence(name);
  assert.equal((await call("POST", "/clinic/license", mgr, licence)).status, 400, "files missing");
  for (const k of ["SS3", "SS4", "VET_LICENSE"]) assert.equal((await upload(mgr, k, pdf, `${k}.pdf`)).status, 201);

  // 4) Gatekeeper failures are recorded and keep the clinic locked
  const bad = await call("POST", "/clinic/license", mgr, {
    ...licence,
    ss4: { ...licence.ss4, vet_license_no: "1-9999/2560", license_no: "กทม 1/2568" },
    vet_license: { ...licence.vet_license, expiry_date: "2020-01-01" },
  });
  assert.equal(bad.status, 200, JSON.stringify(bad.body));
  assert.equal(bad.body.result.passed, false);
  const gate = Object.fromEntries(bad.body.result.gate.map((g: any) => [g.id, g.ok]));
  assert.deepEqual(gate, { G1: false, G2: true, G3: false });
  assert.ok(bad.body.result.rules.some((r: any) => r.id === "R1b" && !r.ok), "Bangkok-style number for a Chiang Mai clinic");
  assert.equal(bad.body.clinic.status, "pending_license");

  // 5) correct data → activated, name taken from สส.๔
  const good = await call("POST", "/clinic/license", mgr, licence);
  assert.equal(good.body.result.passed, true, JSON.stringify(good.body.result.rules.filter((r: any) => !r.ok)));
  assert.equal(good.body.clinic.status, "active");
  assert.equal((await db.query(`SELECT count(*)::int n FROM clinic_license_checks WHERE clinic_id = $1`, [clinicId.clinic_id])).rows[0].n, 2);
  const open = await call("GET", "/owners", mgr);
  assert.equal(open.status, 200);
  assert.equal(open.body.length, 0, "a new clinic sees none of clinic #1's owners");

  // 6) isolation both ways (enforced by PostgreSQL RLS, not by the route code)
  const o = await call("POST", "/owners", mgr, { full_name: "เจ้าของ คลินิกสอง", phone: "089-999-0000" });
  assert.equal(o.status, 201);
  const mgr1 = await login("manager@vet.local");
  assert.equal((await call("GET", `/owners/${o.body.owner_id}`, mgr1)).status, 404, "clinic #1 cannot read clinic #2's owner");
  assert.equal((await call("GET", `/owners?q=${encodeURIComponent("คลินิกสอง")}`, recep)).body.length, 0);
  const pet1 = (await db.query(`SELECT pet_id FROM pets WHERE clinic_id = 1 LIMIT 1`)).rows[0].pet_id;
  assert.equal((await call("GET", `/pets/${pet1}`, mgr)).status, 404, "clinic #2 cannot read clinic #1's pet");
  const cross = await call("POST", "/pets", mgr, { owner_id: (await db.query(`SELECT owner_id FROM owners WHERE clinic_id = 1 LIMIT 1`)).rows[0].owner_id, name: "ข้ามคลินิก", species: "dog" });
  assert.ok(cross.status >= 400, `cannot attach a pet to another clinic's owner (got ${cross.status})`);
  assert.equal((await call("GET", "/users", mgr)).body.length, 1, "staff list shows only this clinic's accounts");
  assert.equal((await call("GET", "/users", mgr1)).body.some((u: any) => u.email === email), false);

  // 7) PromptPay QR for a pending bill
  const pet = await call("POST", "/pets", mgr, { owner_id: o.body.owner_id, name: "คิวอาร์", species: "cat" });
  assert.equal(pet.status, 201, JSON.stringify(pet.body));
  const inv = (await db.query(
    `INSERT INTO invoices (clinic_id, owner_id, subtotal, total) VALUES ($1, $2, 350, 350) RETURNING invoice_id`,
    [clinicId.clinic_id, o.body.owner_id],
  )).rows[0].invoice_id;
  await db.query(`INSERT INTO invoice_items (clinic_id, invoice_id, item_type, description, quantity, unit_price, amount) VALUES ($1,$2,'other','ค่าบริการ',1,350,350)`, [clinicId.clinic_id, inv]);
  const noPp = await call("GET", `/invoices/${inv}/qr`, mgr);
  assert.equal(noPp.status, 400);
  assert.equal(noPp.body.details.code, "NO_PROMPTPAY");
  assert.equal((await call("PATCH", "/clinic", mgr, { phone: "053-000-000", address: "x", province: "เชียงใหม่", promptpay_id: "12345" })).status, 400);
  assert.equal((await call("PATCH", "/clinic", mgr, { phone: "053-000-000", address: "x", province: "เชียงใหม่", promptpay_id: "081-234-5678" })).status, 200);
  const qr = await call("GET", `/invoices/${inv}/qr?discount=50`, mgr);
  assert.equal(qr.status, 200, JSON.stringify(qr.body));
  assert.equal(qr.body.amount, 300);
  assert.match(qr.body.payload, /^000201010212.*0016A00000067701011101130066812345678.*5303764.*5406300\.00.*5802TH6304[0-9A-F]{4}$/);
  assert.match(qr.body.svg, /^<svg/);
  assert.equal((await call("GET", `/invoices/${inv}/qr`, mgr1)).status, 404, "other clinic cannot build a QR for this bill");
});

test("OWNER account belongs to no clinic; linked at the counter (or by e-mail) to many clinics, each kept separate", async () => {
  const { email, session } = await newAccount("link");
  const tok0 = session.access_token as string;
  const me0 = await call("GET", "/auth/me", tok0);
  assert.equal(me0.status, 200, JSON.stringify(me0.body));
  assert.equal(me0.body.clinic, null);
  assert.deepEqual(me0.body.clinics, []);
  const p0 = await call("GET", "/portal", tok0);
  assert.equal(p0.status, 200);
  assert.equal(p0.body.owner, null, "portal: not linked yet");
  const blocked = await call("GET", "/appointments", tok0);
  assert.equal(blocked.status, 403);
  assert.equal(blocked.body.details.code, "NO_CLINIC");
  assert.equal((await db.query(`SELECT clinic_id FROM users WHERE email = $1`, [email])).rows[0].clinic_id, null);

  // clinic #1: the counter records the same e-mail → linked automatically
  const o1 = await call("POST", "/owners", recep, { full_name: "ผูก อัตโนมัติ", phone: "084-444-5555", email: email.toUpperCase() });
  assert.equal(o1.status, 201, JSON.stringify(o1.body));
  assert.equal(o1.body.has_portal, true, "same verified e-mail → linked");
  const pet1 = (await call("POST", "/pets", recep, { owner_id: o1.body.owner_id, name: "คลินิกหนึ่ง", species: "dog" })).body.pet_id;

  // clinic #2 (active): links at the counter; the shared test phone matches several accounts → needs the e-mail
  const c2 = (await db.query(`INSERT INTO clinics (name, status, activated_at) VALUES ($1, 'active', now()) RETURNING clinic_id`, [`${TEST_CLINIC_PREFIX} link`])).rows[0].clinic_id;
  const m2email = `mgr2${Date.now()}@example.com`;
  const m2 = (await db.query(
    `INSERT INTO users (clinic_id, email, password_hash, full_name) SELECT $1, $2, password_hash, 'ผู้จัดการ สอง' FROM users WHERE email = 'manager@vet.local' RETURNING user_id`,
    [c2, m2email],
  )).rows[0].user_id;
  await db.query(`INSERT INTO user_roles (user_id, role_id) SELECT $1, role_id FROM roles WHERE code = 'MANAGER'`, [m2]);
  const mgr2 = await login(m2email);
  const o2 = await call("POST", "/owners", mgr2, { full_name: "ผูก ที่เคาน์เตอร์", phone: "084-444-5555" });
  assert.equal(o2.body.has_portal, false);
  const pet2 = (await call("POST", "/pets", mgr2, { owner_id: o2.body.owner_id, name: "คลินิกสอง", species: "cat" })).body.pet_id;
  assert.equal((await call("POST", `/owners/${o2.body.owner_id}/account`, mgr2, { email: "nobody@example.com" })).status, 404);
  assert.equal((await call("POST", `/owners/${o2.body.owner_id}/account`, mgr2, { phone: "084-444-5555" })).status, 409, "phone shared by several accounts");
  const linked = await call("POST", `/owners/${o2.body.owner_id}/account`, mgr2, { email });
  assert.equal(linked.status, 200, JSON.stringify(linked.body));
  assert.equal(linked.body.email, email);
  const o2b = await call("POST", "/owners", mgr2, { full_name: "ซ้ำ", phone: "080-000-0000" });
  assert.equal((await call("POST", `/owners/${o2b.body.owner_id}/account`, mgr2, { email })).status, 409, "one owners record per clinic per account");
  assert.equal((await call("GET", `/owners/${o2.body.owner_id}`, mgr2)).body.account.email, email);

  // the owner sees both clinics and switches between them; each clinic's data stays separate
  const tok = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const me = await call("GET", "/auth/me", tok);
  assert.deepEqual(me.body.clinics.map((c: any) => c.clinic_id).sort(), [1, c2].sort());
  const at1 = await call("POST", "/auth/switch-clinic", tok, { clinic_id: 1 });
  assert.equal(at1.status, 200, JSON.stringify(at1.body));
  assert.equal((await call("GET", `/pets/${pet2}`, at1.body.access_token)).status, 404, "clinic #2's pet is not visible while viewing clinic #1");
  const at2 = await call("POST", "/auth/switch-clinic", at1.body.access_token, { clinic_id: c2 });
  assert.equal((await call("POST", "/auth/switch-clinic", tok, { clinic_id: 999999 })).status, 403, "not linked");
  const again = await call("POST", "/auth/login", undefined, { email, password: "Secret123" });
  assert.equal((await call("GET", "/auth/me", again.body.access_token)).body.clinic.clinic_id, c2, "remembers the clinic looked at last");

  // the portal shows every linked clinic at once: pets and bills labelled with their clinic
  const all = await call("GET", "/portal", at2.body.access_token);
  assert.equal(all.status, 200, JSON.stringify(all.body));
  assert.deepEqual(all.body.pets.map((p: any) => [p.pet_id, p.clinic_id]).sort(), [[pet1, 1], [pet2, c2]].sort());
  assert.ok(all.body.pets.every((p: any) => p.clinic_name));
  assert.deepEqual(all.body.clinics.map((c: any) => c.clinic_id).sort(), [1, c2].sort());
  assert.ok(all.body.clinics.every((c: any) => c.hn));

  // one request may name a linked clinic (X-Clinic-Id / ?as_clinic=) without moving the session there
  const pinned = async (path: string, clinic: number, method = "GET", body?: unknown) => {
    const r = await fetch(BASE + path, { method, headers: { Authorization: `Bearer ${at2.body.access_token}`, "X-Clinic-Id": String(clinic), "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
    return { status: r.status, body: await r.json().catch(() => null), cookie: r.headers.get("set-cookie") };
  };
  const p1 = await pinned(`/pets/${pet1}`, 1);
  assert.equal(p1.status, 200, "clinic #1's pet read while the session looks at clinic #2");
  assert.ok(!p1.cookie?.includes("access_token="), "the session is not moved");
  assert.equal((await call("GET", `/pets/${pet1}`, at2.body.access_token)).status, 404, "without the header: the session's clinic");
  assert.equal((await pinned(`/pets/${pet1}`, 999999)).status, 403, "not a linked clinic");
  assert.equal((await fetch(`${BASE}/pets/${pet1}?as_clinic=1`, { headers: { Authorization: `Bearer ${at2.body.access_token}` } })).status, 200);
  const booked = await pinned("/appointments", 1, "POST", { pet_id: pet1, appointment_at: new Date(Date.now() + 4 * 864e5).toLocaleString("sv-SE", { timeZone: "Asia/Bangkok" }).replace(" ", "T").slice(0, 16), type: "checkup" });
  assert.equal(booked.status, 201, JSON.stringify(booked.body));
  assert.equal((await db.query(`SELECT clinic_id FROM appointments WHERE appointment_id = $1`, [booked.body.appointment_id])).rows[0].clinic_id, 1, "booked at the clinic named");
  // staff cannot use it to reach another clinic
  const st = await fetch(`${BASE}/pets/${pet2}`, { headers: { Authorization: `Bearer ${recep}`, "X-Clinic-Id": String(c2) } });
  assert.equal(st.status, 404, "staff stay in their own clinic");

  // unlink at clinic #2 → only clinic #1 left
  assert.equal((await call("DELETE", `/owners/${o2.body.owner_id}/account`, mgr2)).status, 200);
  const after = await call("POST", "/auth/login", undefined, { email, password: "Secret123" });
  const meAfter = await call("GET", "/auth/me", after.body.access_token);
  assert.deepEqual(meAfter.body.clinics.map((c: any) => c.clinic_id), [1]);
  assert.equal(meAfter.body.clinic.clinic_id, 1);
});

test("PATIENTS owners list returns pet counts; owner detail returns every pet with stats", async () => {
  const list = await call("GET", "/owners", recep);
  assert.equal(list.status, 200);
  const o = list.body.find((x: any) => x.pet_count > 1) ?? list.body[0];
  assert.equal(typeof o.pet_count, "number");
  assert.equal(o.pets, undefined, "list no longer ships every pet");
  const d = await call("GET", `/owners/${o.owner_id}`, recep);
  assert.equal(d.status, 200);
  assert.equal(d.body.pets.length, o.pet_count);
  assert.ok("lifetime_paid" in d.body.stats && "next_vaccine_due" in (d.body.pets[0] ?? { next_vaccine_due: null }));
});


// ---------------------------------------------------------------------
// MEDICAL records phase 1: triage, SOAP, structured Rx, medical images
// ---------------------------------------------------------------------
const createdKeys: string[] = [];
const createdFileIds: number[] = [];

async function uploadMedical(token: string, fields: Record<string, string>, bytes: Uint8Array<ArrayBuffer>, name: string) {
  const fd = new FormData();
  for (const [k, v] of Object.entries(fields)) fd.set(k, v);
  fd.set("file", new Blob([bytes]), name);
  const r = await fetch(BASE + "/medical-files", { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: fd });
  const body = await r.json();
  if (r.status === 201) {
    createdFileIds.push(body.file_id);
    const k = (await db.query(`SELECT storage_key, thumb_key FROM medical_files WHERE file_id = $1`, [body.file_id])).rows[0];
    createdKeys.push(k.storage_key, ...(k.thumb_key ? [k.thumb_key] : []));
  }
  return { status: r.status, body };
}

test("MEDICAL triage → vitals flagged by species, prefilled into the treatment; SOAP + structured Rx saved; internal note hidden from owners", async () => {
  const nurseTok = recep; // receptionist may also triage (front-desk assistant)
  const visitId = await inProgressVisit();
  const bad = await call("PUT", `/visits/${visitId}/triage`, nurseTok, { temperature_c: 60 });
  assert.equal(bad.status, 400, "impossible temperature rejected");
  const t = await call("PUT", `/visits/${visitId}/triage`, nurseTok, {
    weight_kg: 12.5, temperature_c: 40.1, heart_rate: 120, respiratory_rate: 24, chief_complaint: "อาเจียน", hpi: "อาเจียน 3 ครั้งตั้งแต่เมื่อคืน",
  });
  assert.equal(t.status, 200, JSON.stringify(t.body));
  assert.deepEqual(t.body.flags.map((f: any) => [f.field, f.level]), [["temperature_c", "high"]], "dog 40.1°C is high; HR/RR normal");
  const petId = (await db.query(`SELECT pet_id FROM visits WHERE visit_id = $1`, [visitId])).rows[0].pet_id;
  assert.equal(Number((await db.query(`SELECT weight_kg FROM pets WHERE pet_id = $1`, [petId])).rows[0].weight_kg), 12.5, "pet weight updated");

  const tr = await call("POST", `/visits/${visitId}/treatment`, vet, {
    symptoms: "อาเจียน", diagnosis: "Acute gastroenteritis", differential_diagnoses: ["Dietary indiscretion", "Foreign body"],
    advice: "งดอาหาร 12 ชม.", internal_note: "เจ้าของงบจำกัด",
    prescriptions: [{ medicine_id: amoxId, quantity: 14, dose_amount: 0.5, dose_unit: "tab", route: "PO", frequency: "BID", timing: "AFTER_MEAL", duration_days: 7 }],
  });
  assert.equal(tr.status, 201, JSON.stringify(tr.body));
  const row = (await db.query(`SELECT * FROM treatments WHERE visit_id = $1`, [visitId])).rows[0];
  assert.equal(Number(row.temperature_c), 40.1, "vitals default to the triage values");
  assert.equal(row.respiratory_rate, 24);
  assert.equal(row.hpi, "อาเจียน 3 ครั้งตั้งแต่เมื่อคืน");
  assert.deepEqual(row.differential_diagnoses, ["Dietary indiscretion", "Foreign body"]);
  const rx = (await db.query(`SELECT * FROM prescriptions WHERE treatment_id = $1`, [row.treatment_id])).rows[0];
  assert.equal(rx.route, "PO");
  assert.equal(rx.frequency, "BID");
  assert.equal(rx.duration_days, 7);
  assert.match(rx.dosage, /ครั้งละ 0\.5 เม็ด/);

  const staffView = await call("GET", `/pets/${petId}`, vet);
  const h = staffView.body.history.find((x: any) => x.visit_id === visitId);
  assert.equal(h.internal_note, "เจ้าของงบจำกัด", "staff see the internal note");
  // "repeat last prescription" in the OPD rebuilds rows from these structured fields
  const prx = h.prescriptions[0];
  assert.equal(prx.medicine_id, amoxId);
  assert.equal(Number(prx.dose_amount), 0.5);
  assert.equal(prx.dose_unit, "tab");
  assert.equal(prx.timing, "AFTER_MEAL");
  assert.equal(prx.duration_days, 7);
  assert.equal(Number(h.weight_kg), 12.5, "weight of that visit, for the weight-changed warning");
  // owner view never carries clinical working notes (checked on the owner's own pet)
  const ownerId = (await call("GET", "/auth/me", owner)).body.owner_id;
  const ownPet = (await db.query(`SELECT pet_id FROM pets WHERE owner_id = $1 ORDER BY pet_id LIMIT 1`, [ownerId])).rows[0];
  const ownerView = await call("GET", `/pets/${ownPet.pet_id}`, owner);
  assert.equal(ownerView.status, 200);
  for (const hh of ownerView.body.history) {
    for (const k of ["internal_note", "hpi", "differential_diagnoses"]) assert.ok(!(k in hh), `owner history has no ${k}`);
    for (const p of hh.prescriptions) assert.ok(!("medicine_id" in p), "owner prescriptions have no staff-only fields");
  }

  const after = await call("PUT", `/visits/${visitId}/triage`, nurseTok, { weight_kg: 12 });
  assert.equal(after.status, 409, "triage is closed once the visit left the exam room");
});

test("MEDICAL files: upload strips EXIF, makes a thumbnail, rejects non-images; RLS isolates clinics; soft delete hides; owners cannot list", async () => {
  const sharp = (await import("sharp")).default;
  const visitId = await inProgressVisit();
  const petId = (await db.query(`SELECT pet_id FROM visits WHERE visit_id = $1`, [visitId])).rows[0].pet_id;
  const jpeg = new Uint8Array(
    await sharp({ create: { width: 900, height: 600, channels: 3, background: "#0d9488" } })
      .withExif({ IFD0: { Copyright: "SECRET-EXIF-MARKER" } })
      .jpeg()
      .toBuffer(),
  );
  assert.ok(Buffer.from(jpeg).includes("SECRET-EXIF-MARKER"), "fixture carries EXIF");

  const fake = await uploadMedical(vet, { pet_id: String(petId), category: "lab" }, new Uint8Array(Buffer.from("<script>alert(1)</script>")), "x.jpg");
  assert.equal(fake.status, 400, "content sniffing rejects non-image bytes");
  const badCat = await uploadMedical(vet, { pet_id: String(petId), category: "selfie" }, jpeg, "a.jpg");
  assert.equal(badCat.status, 400);
  assert.equal((await uploadMedical(owner, { pet_id: String(petId), category: "lab" }, jpeg, "a.jpg")).status, 403, "owners cannot upload");

  // direct upload: staff only; a key made for somebody else (or outside incoming/) is refused
  assert.equal((await call("POST", "/medical-files/upload-url", owner)).status, 403);
  const signed = await call("POST", "/medical-files/upload-url", vet);
  assert.equal(signed.status, 200, JSON.stringify(signed.body));
  const byKey = async (key: string) => {
    const fd = new FormData();
    for (const [k, v] of Object.entries({ pet_id: String(petId), category: "lab", upload_key: key, file_name: "big.jpg" })) fd.set(k, v);
    const r = await fetch(BASE + "/medical-files", { method: "POST", headers: { Authorization: `Bearer ${vet}` }, body: fd });
    return { status: r.status, body: await r.json() };
  };
  for (const k of ["incoming/999-999-00000000-0000-4000-8000-000000000000", "medical/2026/12/x.jpg", "incoming/../medical/x.jpg"])
    assert.equal((await byKey(k)).status, 400, `foreign key ${k}`);
  if (signed.body.url) {
    // STORAGE_DRIVER=supabase only (the local disk has no direct upload)
    assert.equal((await fetch(signed.body.url, { method: "PUT", headers: { "Content-Type": "image/jpeg" }, body: jpeg })).status, 200);
    const viaKey = await byKey(signed.body.upload_key);
    assert.equal(viaKey.status, 201, JSON.stringify(viaKey.body));
    createdFileIds.push(viaKey.body.file_id);
    assert.equal(viaKey.body.width, 900);
    assert.equal((await byKey(signed.body.upload_key)).status, 400, "a key works once");
    await db.query(`UPDATE medical_files SET deleted_at = now() WHERE file_id = $1`, [viaKey.body.file_id]);
  }

  const up = await uploadMedical(vet, { pet_id: String(petId), visit_id: String(visitId), category: "imaging", label: "X-ray ช่องท้อง" }, jpeg, "xray.jpg");
  assert.equal(up.status, 201, JSON.stringify(up.body));
  assert.equal(up.body.width, 900);
  assert.equal(up.body.has_thumb, true);
  const key = (await db.query(`SELECT storage_key FROM medical_files WHERE file_id = $1`, [up.body.file_id])).rows[0].storage_key;
  assert.match(key, /^medical\/\d{4}\/\d{2}\/[0-9a-f-]{36}\.jpg$/, "key has no clinic / pet / name in it");

  const get = await fetch(`${BASE}/medical-files/${up.body.file_id}`, { headers: { Authorization: `Bearer ${recep}` } });
  assert.equal(get.status, 200);
  assert.equal(get.headers.get("content-type"), "image/jpeg");
  assert.equal(get.headers.get("x-content-type-options"), "nosniff");
  const served = Buffer.from(await get.arrayBuffer());
  assert.ok(!served.includes("SECRET-EXIF-MARKER"), "EXIF removed");
  assert.equal((await sharp(served).metadata()).exif, undefined);
  const thumb = await fetch(`${BASE}/medical-files/${up.body.file_id}?variant=thumb`, { headers: { Authorization: `Bearer ${recep}` } });
  assert.equal(thumb.headers.get("content-type"), "image/webp");
  assert.ok((await sharp(Buffer.from(await thumb.arrayBuffer())).metadata()).width! <= 480);

  const list = await call("GET", `/medical-files?pet_id=${petId}&category=imaging`, recep);
  assert.deepEqual(list.body.map((f: any) => f.file_id), [up.body.file_id]);
  assert.equal((await call("GET", `/medical-files?pet_id=${petId}&category=lab`, recep)).body.length, 0);
  assert.equal((await call("GET", `/medical-files?pet_id=${petId}`, owner)).status, 403, "owner app comes in phase 4");

  // another clinic's staff cannot see or fetch it (RLS)
  const other = (await db.query(`INSERT INTO clinics (name, status) VALUES ($1, 'active') RETURNING clinic_id`, [`${TEST_CLINIC_PREFIX} media`])).rows[0].clinic_id;
  const email = `media-${Date.now()}@example.com`;
  const u = (await db.query(
    `INSERT INTO users (clinic_id, email, password_hash, full_name, email_verified_at)
     SELECT $1, $2, password_hash, 'ทดสอบ คลินิกอื่น', now() FROM users WHERE email = 'vet@vet.local' RETURNING user_id`, [other, email])).rows[0].user_id;
  await db.query(`INSERT INTO user_roles (user_id, role_id) SELECT $1, role_id FROM roles WHERE code = 'VET'`, [u]);
  const otherTok = await login(email);
  assert.ok(otherTok, "other clinic vet can log in");
  const peek = await fetch(`${BASE}/medical-files/${up.body.file_id}`, { headers: { Authorization: `Bearer ${otherTok}` } });
  assert.equal(peek.status, 404, "other clinic gets 404");
  assert.equal((await call("GET", `/medical-files?pet_id=${petId}`, otherTok)).body.length, 0);
  assert.equal((await uploadMedical(otherTok, { pet_id: String(petId), category: "lab" }, jpeg, "a.jpg")).status, 404, "cannot attach to another clinic's pet");

  // soft delete: reason required, vet/manager only, then hidden
  assert.equal((await call("DELETE", `/medical-files/${up.body.file_id}`, recep, { reason: "x" })).status, 403);
  assert.equal((await call("DELETE", `/medical-files/${up.body.file_id}`, vet, {})).status, 400);
  assert.equal((await call("DELETE", `/medical-files/${up.body.file_id}`, vet, { reason: "อัปโหลดผิดตัว" })).status, 200);
  assert.equal((await call("GET", `/medical-files?pet_id=${petId}`, recep)).body.length, 0);
  assert.equal((await fetch(`${BASE}/medical-files/${up.body.file_id}`, { headers: { Authorization: `Bearer ${recep}` } })).status, 404);
  const kept = (await db.query(`SELECT deleted_at, delete_reason FROM medical_files WHERE file_id = $1`, [up.body.file_id])).rows[0];
  assert.ok(kept.deleted_at, "row kept for the record");
  assert.equal(kept.delete_reason, "อัปโหลดผิดตัว");
});


test("DOSE presets: per-species rows saved/validated; dose = weight × mg/kg, capped and rounded to quarter tablets", async () => {
  const { presetDose, allergyHit } = await import("../src/lib/medical");
  const amox = { species: "dog", dose_mg_per_kg: 10, max_dose_mg: 500 };
  assert.deepEqual(presetDose(10.4, amox, 250, "tab"), { mg: 104, capped: false, amount: 0.5, unit: "tab", givenMg: 125, deviation: 125 / 104 - 1 });
  const big = presetDose(60, amox, 250, "tab")!;
  assert.equal(big.capped, true);
  assert.equal(big.amount, 2, "600 mg capped to 500 mg = 2 tablets");
  assert.equal(presetDose(null, amox, 250, "tab"), null, "no weight → no dose");
  assert.equal(presetDose(4, { species: "cat", dose_mg_per_kg: 0.05 }, 1, "tab")!.amount, 0.25, "never below the smallest step");
  assert.equal(presetDose(5, { species: "dog", dose_mg_per_kg: 10 }, null, "tab")!.amount, null, "tablets need the strength");
  assert.equal(allergyHit("แพ้ amoxicillin (ผื่น)", "Amoxicillin 250 mg"), true);
  assert.equal(allergyHit("แพ้ไก่", "Amoxicillin 250 mg"), false);

  const mgr = await login("manager@vet.local");
  const code = `TEST-DOSE-${Date.now()}`;
  const med = await call("POST", "/medicines", mgr, { code, name: "Testcillin 100 mg", category: "medicine", unit: "เม็ด", strength_mg: 100 });
  assert.equal(med.status, 201, JSON.stringify(med.body));
  try {
    const path = `/medicines/${med.body.medicine_id}/presets`;
    assert.equal((await call("PUT", path, recep, { presets: [] })).status, 403, "receptionist cannot set doses");
    assert.equal((await call("PUT", path, vet, { presets: [{ species: "fish", dose_mg_per_kg: 1 }] })).status, 400);
    assert.equal((await call("PUT", path, vet, { presets: [{ species: "dog", dose_mg_per_kg: 1 }, { species: "dog", dose_mg_per_kg: 2 }] })).status, 400, "duplicate species");
    assert.equal((await call("PUT", path, vet, { presets: [{ species: "dog" }] })).status, 400, "mg/kg required");
    assert.equal((await call("PUT", path, vet, { presets: [{ species: "dog", dose_mg_per_kg: 5, frequency: "HOURLY" }] })).status, 400);
    const ok = await call("PUT", path, vet, { presets: [
      { species: "dog", dose_mg_per_kg: 10, max_dose_mg: 400, route: "PO", frequency: "BID", timing: "AFTER_MEAL", duration_days: 7, note: "บดผสมอาหาร" },
      { species: "cat", dose_mg_per_kg: 5, frequency: "SID" },
    ] });
    assert.equal(ok.status, 200, JSON.stringify(ok.body));
    assert.deepEqual(ok.body.map((p: any) => p.species), ["cat", "dog"]);
    // replacing drops species left out
    assert.equal((await call("PUT", path, vet, { presets: [{ species: "dog", dose_mg_per_kg: 12 }] })).status, 200);
    const listed = (await call("GET", `/medicines?q=${code}`, vet)).body[0];
    assert.deepEqual(listed.presets.map((p: any) => [p.species, Number(p.dose_mg_per_kg)]), [["dog", 12]]);
    const vac = (await db.query(`SELECT medicine_id FROM medicines WHERE category = 'vaccine' LIMIT 1`)).rows[0].medicine_id;
    assert.equal((await call("PUT", `/medicines/${vac}/presets`, vet, { presets: [{ species: "dog", dose_mg_per_kg: 1 }] })).status, 400, "vaccines have no mg/kg dose");
  } finally {
    await db.query(`DELETE FROM medicines WHERE medicine_id = $1`, [med.body.medicine_id]);
  }
});

test("CLINIC logo: optional; manager uploads (re-encoded to WebP), public image, shown via /auth/me; removing falls back", async () => {
  const sharp = (await import("sharp")).default;
  const png = await sharp({ create: { width: 800, height: 600, channels: 4, background: { r: 0, g: 128, b: 128, alpha: 1 } } }).png().toBuffer();
  const put = async (token: string, bytes: Uint8Array, name: string) => {
    const fd = new FormData();
    fd.set("file", new Blob([new Uint8Array(bytes)]), name);
    const r = await fetch(BASE + "/clinic/logo", { method: "PUT", headers: { Authorization: `Bearer ${token}` }, body: fd });
    return { status: r.status, body: await r.json() };
  };
  const mgr = await login("manager@vet.local");
  assert.equal((await call("GET", "/auth/me", mgr)).body.clinic.logo_version, null, "no logo by default → Pawbean logo");
  assert.equal((await put(recep, png, "logo.png")).status, 403, "manager only");
  assert.equal((await put(mgr, new TextEncoder().encode("%PDF-1.4"), "logo.png")).status, 400, "not an image");
  const ok = await put(mgr, png, "logo.png");
  assert.equal(ok.status, 200, JSON.stringify(ok.body));
  const me = await call("GET", "/auth/me", mgr);
  assert.equal(me.body.clinic.logo_version, ok.body.logo_version);
  const img = await fetch(`${BASE}/clinics/1/logo?v=${ok.body.logo_version}`);
  assert.equal(img.status, 200);
  assert.equal(img.headers.get("content-type"), "image/webp");
  const meta = await sharp(Buffer.from(await img.arrayBuffer())).metadata();
  assert.ok(meta.width! <= 512 && meta.height! <= 512, "resized for the header slot");
  assert.equal((await call("DELETE", "/clinic/logo", mgr)).status, 200);
  assert.equal((await fetch(`${BASE}/clinics/1/logo`)).status, 404);
  assert.equal((await call("GET", "/auth/me", mgr)).body.clinic.logo_version, null);
});

const createdReferralIds: number[] = [];

test("REFERRAL owner transfers from the app (path A) / clinic issues (path B); receiving clinic claims by code, accepts or rejects", async () => {
  const sharp = (await import("sharp")).default;
  const uniq = String(Date.now()).slice(-7);
  const phone = `09${uniq.slice(0, 1)}-${uniq.slice(1, 4)}-${uniq.slice(4)}`;
  const chip = `900${uniq}12345`.slice(0, 15);

  // the owner's app account, linked to clinic #1 by e-mail; one pet with history there
  const { email } = await newAccount("ref");
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const o1 = await call("POST", "/owners", recep, { full_name: "เจ้าของ ย้ายประวัติ", phone, email });
  assert.equal(o1.body.has_portal, true);
  const pet = await call("POST", "/pets", recep, { owner_id: o1.body.owner_id, name: "ส้มโอ", species: "cat", microchip: chip, allergies: "แพ้ Penicillin", notes: "NOTE-INTERNAL" });
  assert.equal(pet.status, 201, JSON.stringify(pet.body));
  const petId = pet.body.pet_id;
  const vetId = (await db.query(`SELECT user_id FROM users WHERE email = 'vet@vet.local'`)).rows[0].user_id;
  const visit = (await db.query(
    `INSERT INTO visits (clinic_id, pet_id, queue_no, status, chief_complaint) VALUES (1, $1, $2, 'COMPLETED', 'ไม่กินอาหาร') RETURNING visit_id`,
    [petId, 9000 + Math.floor(Math.random() * 900000)],
  )).rows[0].visit_id;
  await db.query(
    `INSERT INTO treatments (clinic_id, visit_id, vet_id, symptoms, diagnosis, plan, advice, hpi, internal_note)
     VALUES (1, $1, $2, 'ซึม ไม่กินอาหาร 2 วัน', 'Gastritis', 'ให้น้ำเกลือ', 'ให้อาหารอ่อน', 'HPI-SECRET', 'INTERNAL-SECRET')`,
    [visit, vetId],
  );
  await db.query(`INSERT INTO vaccinations (clinic_id, pet_id, vaccine_name, vaccinated_at) VALUES (1, $1, 'FVRCP', CURRENT_DATE)`, [petId]);
  const img = new Uint8Array(await sharp({ create: { width: 400, height: 300, channels: 3, background: "#7c3aed" } }).jpeg().toBuffer());
  const shown = await uploadMedical(vet, { pet_id: String(petId), category: "lab", label: "CBC" }, img, "cbc.jpg");
  const hidden = await uploadMedical(vet, { pet_id: String(petId), category: "lab", label: "HIDDEN" }, img, "hidden.jpg");
  assert.equal(shown.status, 201);
  assert.equal((await call("PATCH", `/medical-files/${shown.body.file_id}`, vet, { owner_visible: true })).body.owner_visible, true);

  // owner sees records across clinics, shared images only
  const rec = await call("GET", "/portal/records", own);
  assert.equal(rec.status, 200, JSON.stringify(rec.body));
  const c1 = rec.body.clinics.find((c: any) => c.clinic_id === 1);
  const rp = c1.pets.find((p: any) => p.pet_id === petId);
  assert.equal(rp.visits[0].advice, "ให้อาหารอ่อน");
  assert.ok(!("internal_note" in rp.visits[0]) && !("hpi" in rp.visits[0]));
  assert.deepEqual(rp.files.map((f: any) => f.file_id), [shown.body.file_id]);
  const ft = await fetch(`${BASE}/portal/files/${shown.body.file_id}?clinic_id=1&variant=thumb`, { headers: { Authorization: `Bearer ${own}` } });
  assert.equal(ft.status, 200);
  assert.equal((await fetch(`${BASE}/portal/files/${hidden.body.file_id}?clinic_id=1`, { headers: { Authorization: `Bearer ${own}` } })).status, 404);
  assert.equal((await call("GET", `/portal/files?clinic_id=999999`, own)).status, 403, "not linked to that clinic");

  // receiving clinic #2 (active) with its own copy of the same cat (same microchip, same owner phone)
  const c2 = (await db.query(`INSERT INTO clinics (name, status, activated_at) VALUES ($1, 'active', now()) RETURNING clinic_id`, [`${TEST_CLINIC_PREFIX} ref`])).rows[0].clinic_id;
  const m2email = `refmgr${Date.now()}@example.com`;
  const m2 = (await db.query(
    `INSERT INTO users (clinic_id, email, password_hash, full_name) SELECT $1, $2, password_hash, 'ผู้จัดการ รับ' FROM users WHERE email = 'manager@vet.local' RETURNING user_id`,
    [c2, m2email],
  )).rows[0].user_id;
  await db.query(`INSERT INTO user_roles (user_id, role_id) SELECT $1, role_id FROM roles WHERE code = 'MANAGER'`, [m2]);
  const mgr2 = await login(m2email);
  const o2 = await call("POST", "/owners", mgr2, { full_name: "เจ้าของ ที่คลินิกสอง", phone });
  const p2 = await call("POST", "/pets", mgr2, { owner_id: o2.body.owner_id, name: "ส้มโอ", species: "cat", microchip: chip });
  assert.equal(p2.status, 201, JSON.stringify(p2.body));

  // --- path A: the owner issues from the app; the source clinic is notified, nothing to approve
  assert.equal((await call("POST", "/portal/referrals", own, { pet_id: p2.body.pet_id, clinic_id: 1 })).status, 404, "not the owner's pet there");
  const a = await call("POST", "/portal/referrals", own, { pet_id: petId, clinic_id: 1 });
  assert.equal(a.status, 201, JSON.stringify(a.body));
  createdReferralIds.push(a.body.referral_id);
  assert.match(a.body.code, /^[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}$/);
  assert.match(a.body.verify_url, new RegExp(`/verify/${a.body.code}$`));
  const n1 = await call("GET", "/notifications", recep);
  assert.ok(n1.body.items.some((n: any) => n.kind === "referral_out" && n.ref_id === a.body.referral_id), "source clinic told");
  assert.equal((await call("GET", "/portal/referrals", own)).body[0].status, "pending");

  // snapshot = what the owner can see: no internal notes, no HPI, no pet notes, only shared images, no storage keys
  const snap = (await call("GET", `/referrals/${a.body.referral_id}`, own)).body.snapshot;
  const text = JSON.stringify(snap);
  for (const secret of ["INTERNAL-SECRET", "HPI-SECRET", "NOTE-INTERNAL", "HIDDEN", "storage_key", "medical/"]) assert.ok(!text.includes(secret), `snapshot leaks ${secret}`);
  assert.equal(snap.pet.allergies, "แพ้ Penicillin");
  assert.equal(snap.visits[0].diagnosis, "Gastritis");
  assert.equal(snap.files.length, 1);

  const pdf = await fetch(`${BASE}/referrals/${a.body.referral_id}/pdf`, { headers: { Authorization: `Bearer ${own}` } });
  assert.equal(pdf.status, 200);
  assert.equal(pdf.headers.get("content-type"), "application/pdf");
  assert.equal(Buffer.from(await pdf.arrayBuffer()).subarray(0, 5).toString(), "%PDF-");
  assert.equal((await call("GET", `/referrals/${a.body.referral_id}/pdf`, mgr2)).status, 404, "other clinics cannot read it before claiming");

  const ver = await call("GET", `/referrals/verify/${a.body.code}`);
  assert.equal(ver.body.valid, true);
  assert.equal(ver.body.pet_name, "ส้มโอ");
  assert.equal(ver.body.status, "pending");
  assert.equal((await call("GET", "/referrals/verify/AAAA-AAAA")).body.valid, false);

  // --- receiving clinic enters the code (any case / dash; look-alike O→0 handled)
  assert.equal((await call("POST", "/referrals/claim", recep, { code: a.body.code })).status, 400, "own clinic's referral");
  assert.equal((await call("POST", "/referrals/claim", mgr2, { code: "ZZZZ-ZZZZ" })).status, 404);
  const cl = await call("POST", "/referrals/claim", mgr2, { code: a.body.code.toLowerCase().replace("-", " ") });
  assert.equal(cl.status, 200, JSON.stringify(cl.body));
  assert.equal(cl.body.referral_id, a.body.referral_id);
  assert.equal((await call("POST", "/referrals/claim", mgr2, { code: a.body.code })).body.already, true);
  const n2 = await call("GET", "/notifications", mgr2);
  assert.ok(n2.body.items.some((n: any) => n.kind === "referral_incoming" && n.ref_id === a.body.referral_id), "receiving clinic told");

  const d = await call("GET", `/referrals/${a.body.referral_id}`, mgr2);
  assert.equal(d.body.direction, "in");
  assert.equal(d.body.source_clinic_name.length > 0, true);
  assert.equal(d.body.suggestions[0].pet_id, p2.body.pet_id);
  assert.equal(d.body.suggestions[0].reason, "microchip", "microchip match first");

  // source clinic never learns where it went
  const out = (await call("GET", "/referrals?dir=out", recep)).body.find((r: any) => r.referral_id === a.body.referral_id);
  assert.ok(out && !("claimed_clinic_name" in out) && !("claimed_clinic_id" in out));
  const srcDetail = (await call("GET", `/referrals/${a.body.referral_id}`, recep)).body;
  assert.ok(!JSON.stringify(srcDetail).includes(`${TEST_CLINIC_PREFIX} ref`), "source detail has no receiving clinic");
  assert.ok(!("snapshot" in srcDetail));

  const fl = await fetch(`${BASE}/referrals/${a.body.referral_id}/files/1?variant=thumb`, { headers: { Authorization: `Bearer ${mgr2}` } });
  assert.equal(fl.status, 200);
  assert.equal(fl.headers.get("content-type"), "image/webp");

  // accept → linked, read-only "รับมาจาก…", owner told, source shows "transferred"
  const acc = await call("POST", `/referrals/${a.body.referral_id}/accept`, mgr2, { pet_id: p2.body.pet_id });
  assert.equal(acc.status, 200, JSON.stringify(acc.body));
  assert.equal((await call("POST", `/referrals/${a.body.referral_id}/accept`, mgr2, { pet_id: p2.body.pet_id })).status, 409, "only once");
  const imp = await call("GET", `/pets/${p2.body.pet_id}/imported`, mgr2);
  assert.equal(imp.body.length, 1);
  assert.equal(imp.body[0].snapshot.visits[0].diagnosis, "Gastritis");
  assert.equal((await call("GET", `/pets/${p2.body.pet_id}/imported`, recep)).status, 404, "clinic #1 cannot see clinic #2's pet");
  assert.equal((await call("GET", "/referrals?dir=out", recep)).body.find((r: any) => r.referral_id === a.body.referral_id).status, "transferred");
  const ownN = await call("GET", "/notifications", own);
  assert.ok(ownN.body.items.some((n: any) => n.kind === "referral_accepted"));
  const ownList = (await call("GET", "/portal/referrals", own)).body.find((r: any) => r.referral_id === a.body.referral_id);
  assert.equal(ownList.status, "accepted");
  assert.equal(ownList.claimed_clinic_name, `${TEST_CLINIC_PREFIX} ref`, "the owner sees where it went");

  // same unchanged history again → blocked as a double import
  const again = await call("POST", "/portal/referrals", own, { pet_id: petId, clinic_id: 1 });
  createdReferralIds.push(again.body.referral_id);
  assert.equal((await call("POST", "/referrals/claim", mgr2, { code: again.body.code })).status, 409, "same set already imported");

  // --- path B: clinic #1 issues; it lands in the owner's app; clinic #2 rejects with a reason
  const b = await call("POST", "/referrals", recep, { pet_id: petId });
  assert.equal(b.status, 201, JSON.stringify(b.body));
  createdReferralIds.push(b.body.referral_id);
  await db.query(`INSERT INTO vaccinations (clinic_id, pet_id, vaccine_name, vaccinated_at) VALUES (1, $1, 'Rabies', CURRENT_DATE)`, [petId]);
  assert.equal((await call("POST", "/referrals", owner, { pet_id: petId })).status, 403, "owners use /portal/referrals");
  const ownN2 = await call("GET", "/notifications", own);
  assert.ok(ownN2.body.items.some((n: any) => n.kind === "referral_received" && n.ref_id === b.body.referral_id), "lands in the owner's app");
  assert.equal((await call("GET", "/portal/referrals", own)).body.find((r: any) => r.referral_id === b.body.referral_id).issued_via, "clinic");
  // a snapshot is frozen at issue: the vaccine added afterwards is not in it
  assert.equal((await call("GET", `/referrals/${b.body.referral_id}`, own)).body.snapshot.vaccinations.length, 1);
  const cb = await call("POST", "/referrals/claim", mgr2, { code: b.body.code });
  assert.equal(cb.status, 409, "path B with the same history is also a double import");
  await db.query(`UPDATE referrals SET snapshot_sha256 = md5(random()::text) || md5(random()::text) WHERE referral_id = $1`, [b.body.referral_id]);
  assert.equal((await call("POST", "/referrals/claim", mgr2, { code: b.body.code })).status, 200);
  const rej = await call("POST", `/referrals/${b.body.referral_id}/reject`, mgr2, { reason: "ไม่ใช่สัตว์ตัวนี้" });
  assert.equal(rej.status, 200, JSON.stringify(rej.body));
  assert.ok((await call("GET", "/notifications", own)).body.items.some((n: any) => n.kind === "referral_rejected"));
  assert.equal((await call("GET", "/portal/referrals", own)).body.find((r: any) => r.referral_id === b.body.referral_id).reject_reason, "ไม่ใช่สัตว์ตัวนี้");

  // --- expiry: 30 days, then it shows as expired and cannot be claimed
  const e = await call("POST", "/referrals", recep, { pet_id: petId });
  createdReferralIds.push(e.body.referral_id);
  const days = (await db.query(`SELECT round(extract(epoch FROM expires_at - created_at) / 86400)::int AS d FROM referrals WHERE referral_id = $1`, [e.body.referral_id])).rows[0].d;
  assert.equal(days, 30);
  await db.query(`UPDATE referrals SET expires_at = now() - interval '1 minute' WHERE referral_id = $1`, [e.body.referral_id]);
  assert.equal((await call("GET", `/referrals/verify/${e.body.code}`)).body.status, "expired");
  assert.equal((await call("POST", "/referrals/claim", mgr2, { code: e.body.code })).status, 410);
  const events = (await db.query(`SELECT event FROM referral_events WHERE referral_id = $1 ORDER BY event_id`, [a.body.referral_id])).rows.map((r) => r.event);
  assert.deepEqual(events.filter((x) => x !== "verified"), ["issued", "claimed", "accepted"], "audit log");

  // --- notifications: mark all read
  assert.equal((await call("POST", "/notifications", own, {})).status, 200);
  assert.equal((await call("GET", "/notifications", own)).body.unread, 0);

  // --- guessing codes is rate-limited per user
  let limited = false;
  for (let i = 0; i < 12 && !limited; i++) limited = (await call("POST", "/referrals/claim", mgr2, { code: `ZZZZ-ZZ${String(i).padStart(2, "0")}` })).status === 429;
  assert.ok(limited, "429 after repeated wrong codes");
});

test("OWNER APP settings, password change, appointment notifications both ways, reminders, cancel from the app", async () => {
  const { email } = await newAccount("app");
  let own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ แอป", phone: `08${String(Date.now()).slice(-8)}`, email });
  assert.equal(o.body.has_portal, true);
  const pet = (await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "แอปเปิ้ล", species: "dog" })).body.pet_id;
  own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const kinds = async (tok: string) => (await call("GET", "/notifications", tok)).body.items as any[];
  const bkk = (ms: number) => new Date(Date.now() + ms).toLocaleString("sv-SE", { timeZone: "Asia/Bangkok" }).replace(" ", "T").slice(0, 16);

  // settings: defaults, validation, profile edit
  const s0 = await call("GET", "/portal/settings", own);
  assert.equal(s0.status, 200, JSON.stringify(s0.body));
  assert.deepEqual(s0.body.prefs, { appointment_updates: true, appointment_reminder: true, reminder_hours: 24, vaccine_reminder: true, push: true, email: true });
  assert.equal(s0.body.profile.has_password, true);
  assert.equal(s0.body.clinics[0].clinic_id, 1);
  assert.equal((await call("PATCH", "/portal/settings", own, { prefs: { reminder_hours: 5 } })).status, 400);
  assert.equal((await call("PATCH", "/portal/settings", own, { prefs: { push: "yes" } })).status, 400);
  assert.equal((await call("PATCH", "/portal/settings", own, { phone: "abc" })).status, 400);
  const s1 = await call("PATCH", "/portal/settings", own, { full_name: "ชื่อ ใหม่", phone: "081-222-3333", prefs: { reminder_hours: 3, vaccine_reminder: false } });
  assert.equal(s1.status, 200);
  assert.equal(s1.body.profile.full_name, "ชื่อ ใหม่");
  assert.equal(s1.body.prefs.reminder_hours, 3);
  assert.equal(s1.body.prefs.vaccine_reminder, false);
  assert.equal(s1.body.prefs.appointment_updates, true, "other settings kept");
  assert.equal((await call("GET", "/portal/settings", recep)).status, 403, "owners only");

  // password: wrong current → 400; change signs out other devices
  assert.equal((await call("POST", "/auth/change-password", own, { current_password: "nope", new_password: "NewPass123" })).status, 400);
  const oldRefresh = (await call("POST", "/auth/login", undefined, { email, password: "Secret123" })).body.refresh_token;
  const ch = await call("POST", "/auth/change-password", own, { current_password: "Secret123", new_password: "NewPass123" });
  assert.equal(ch.status, 200, JSON.stringify(ch.body));
  own = ch.body.access_token;
  assert.equal((await call("POST", "/auth/refresh", undefined, { refresh_token: oldRefresh })).status, 401, "other sessions revoked");
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "NewPass123" })).status, 200);

  // owner requests → clinic told; clinic confirms → owner told
  const req1 = await call("POST", "/appointments", own, { pet_id: pet, appointment_at: bkk(3 * 864e5), type: "checkup" });
  assert.equal(req1.status, 201, JSON.stringify(req1.body));
  assert.equal(req1.body.status, "pending");
  assert.ok((await kinds(recep)).some((n) => n.kind === "appointment_request" && n.ref_id === req1.body.appointment_id));
  assert.equal((await call("PATCH", `/appointments/${req1.body.appointment_id}/status`, recep, { status: "confirmed" })).status, 200);
  assert.ok((await kinds(own)).some((n) => n.kind === "appointment_confirmed" && n.ref_id === req1.body.appointment_id));

  // reminders: 3 h lead → an appointment in 2 h is reminded once; one in 5 h is not yet
  const soon = await call("POST", "/appointments", recep, { pet_id: pet, appointment_at: bkk(2 * 36e5), type: "followup" });
  const later = await call("POST", "/appointments", recep, { pet_id: pet, appointment_at: bkk(5 * 36e5), type: "followup" });
  assert.equal(soon.status, 201, JSON.stringify(soon.body));
  let n = await kinds(own);
  assert.ok(n.some((x) => x.kind === "appointment_created" && x.ref_id === soon.body.appointment_id), "staff booking → owner told");
  assert.equal(n.filter((x) => x.kind === "appointment_reminder" && x.ref_id === soon.body.appointment_id).length, 1);
  assert.ok(!n.some((x) => x.kind === "appointment_reminder" && x.ref_id === later.body.appointment_id), "outside the 3 h lead");
  n = await kinds(own);
  assert.equal(n.filter((x) => x.kind === "appointment_reminder" && x.ref_id === soon.body.appointment_id).length, 1, "sent once");

  // vaccine reminder follows the setting
  const vac = (await db.query(
    `INSERT INTO vaccinations (clinic_id, pet_id, vaccine_name, vaccinated_at, next_due_date) VALUES (1, $1, 'DHPPi', CURRENT_DATE - 300, CURRENT_DATE + 3) RETURNING vaccine_record_id`,
    [pet],
  )).rows[0].vaccine_record_id;
  assert.ok(!(await kinds(own)).some((x) => x.kind === "vaccine_due"), "vaccine reminders off");
  await call("PATCH", "/portal/settings", own, { prefs: { vaccine_reminder: true } });
  assert.ok((await kinds(own)).some((x) => x.kind === "vaccine_due" && x.ref_id === vac));

  // owner cancels from the app → clinic told; only own, only upcoming, only once
  const cx = await call("POST", `/portal/appointments/${req1.body.appointment_id}/cancel`, own, { reason: "ติดธุระ" });
  assert.equal(cx.status, 200, JSON.stringify(cx.body));
  assert.equal(cx.body.status, "cancelled");
  assert.ok((await kinds(recep)).some((x) => x.kind === "appointment_owner_cancelled" && x.ref_id === req1.body.appointment_id && x.body.includes("ติดธุระ")));
  assert.equal((await call("POST", `/portal/appointments/${req1.body.appointment_id}/cancel`, own, {})).status, 409);
  const others = (await db.query(`SELECT a.appointment_id FROM appointments a JOIN pets p ON p.pet_id = a.pet_id WHERE p.owner_id <> $1 AND a.clinic_id = 1 LIMIT 1`, [o.body.owner_id])).rows[0];
  if (others) assert.equal((await call("POST", `/portal/appointments/${others.appointment_id}/cancel`, own, {})).status, 404);

  // updates switched off → a clinic cancellation is not sent
  await call("PATCH", "/portal/settings", own, { prefs: { appointment_updates: false } });
  assert.equal((await call("PATCH", `/appointments/${later.body.appointment_id}/status`, recep, { status: "cancelled" })).status, 200);
  assert.ok(!(await kinds(own)).some((x) => x.kind === "appointment_cancelled" && x.ref_id === later.body.appointment_id));
});

test("APP push device tokens + mobile Google sign-in endpoint", async () => {
  const { session } = await newAccount("dev");
  const tok = session.access_token as string;
  const token = `fcm-test-${Date.now()}-${"x".repeat(40)}`;
  assert.equal((await call("POST", "/devices", tok, { token, platform: "symbian" })).status, 400);
  assert.equal((await call("POST", "/devices", tok, { token, platform: "android" })).status, 200);
  assert.equal((await call("POST", "/devices", tok, { token, platform: "android" })).status, 200, "idempotent");
  assert.equal((await db.query(`SELECT count(*)::int n FROM device_tokens WHERE token = $1`, [token])).rows[0].n, 1);
  assert.equal((await call("DELETE", "/devices", tok, { token })).status, 200);
  assert.equal((await db.query(`SELECT count(*)::int n FROM device_tokens WHERE token = $1`, [token])).rows[0].n, 0);
  assert.equal((await call("POST", "/devices", undefined, { token, platform: "ios" })).status, 401);

  const g = await call("POST", "/auth/google/token", undefined, { id_token: "not-a-jwt" });
  assert.ok([401, 503].includes(g.status), `bad Google token rejected (got ${g.status})`);
  const t = await call("POST", "/auth/google/complete", undefined, { signup_ticket: "bogus", full_name: "x", phone: "0812345678" });
  assert.equal(t.status, 401, "body ticket is verified too");

  // linking Google to a signed-in account
  assert.equal((await call("POST", "/auth/google/link", undefined, { id_token: "x" })).status, 401, "sign-in required");
  const none = await call("POST", "/auth/google/link", tok, {});
  assert.ok([400, 503].includes(none.status), `id_token required (got ${none.status})`);
  const l = await call("POST", "/auth/google/link", tok, { id_token: "not-a-jwt" });
  assert.ok([401, 503].includes(l.status), `bad Google token rejected (got ${l.status})`);
});

test.after(async () => {
  // remove clinics created by these tests (and everything in them); clinic #1 / demo data stay
  // medical files uploaded by the tests: rows and stored objects
  if (createdFileIds.length) await db.query(`DELETE FROM medical_files WHERE file_id = ANY($1)`, [createdFileIds]);
  const mediaRoot = process.env.MEDIA_DIR ?? path.join(process.cwd(), ".media");
  for (const k of createdKeys) await rm(path.join(mediaRoot, k), { force: true });
  const ids = (await db.query(`SELECT clinic_id FROM clinics WHERE name LIKE $1`, [`${TEST_CLINIC_PREFIX}%`])).rows.map((r) => r.clinic_id);
  // referrals issued by these tests (clinic #1's notifications about them too)
  await db.query(`DELETE FROM notifications WHERE ref_type = 'referral' AND ref_id = ANY($1)`, [createdReferralIds]);
  await db.query(`DELETE FROM referrals WHERE referral_id = ANY($1) OR source_clinic_id = ANY($2) OR claimed_clinic_id = ANY($2)`, [createdReferralIds, ids]);
  if (ids.length) {
    for (const t of ["medicine_dose_presets", "medical_files", "invoice_items", "invoices", "boarding_logs", "boardings", "stock_movements", "vaccinations", "prescriptions", "treatments",
                     "visits", "appointments", "pets", "owners", "stock_lots", "medicines", "services", "cages", "clinic_documents", "clinic_license_checks"])
      await db.query(`DELETE FROM ${t} WHERE clinic_id = ANY($1)`, [ids]);
    await db.query(`UPDATE users SET portal_clinic_id = NULL WHERE portal_clinic_id = ANY($1)`, [ids]);
    await db.query(`DELETE FROM users WHERE clinic_id = ANY($1)`, [ids]);
    await db.query(`DELETE FROM clinics WHERE clinic_id = ANY($1)`, [ids]);
  }
  await db.end();
});

test("PET PHOTO + WEIGHTS owner uploads a photo, sees clinic weights, records home weights (doses keep the clinic weight)", async () => {
  const { email } = await newAccount("wt");
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ น้ำหนัก", phone: `08${String(Date.now()).slice(-8)}`, email });
  const pet = (await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "โมจิ", species: "cat", weight_kg: 5 })).body.pet_id;
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);

  // clinic weight from triage
  const v = await call("POST", "/visits", recep, { pet_id: pet, chief_complaint: "ตรวจสุขภาพ" });
  assert.equal(v.status, 201, JSON.stringify(v.body));
  assert.equal((await call("PUT", `/visits/${v.body.visit_id}/triage`, recep, { weight_kg: 5.5 })).status, 200);

  // owner records a home weight; validation; other owners and staff cannot add
  assert.equal((await call("POST", `/pets/${pet}/weights`, own, { weight_kg: 0 })).status, 400);
  assert.equal((await call("POST", `/pets/${pet}/weights`, own, { weight_kg: 5, measured_on: "2999-01-01" })).status, 400);
  assert.equal((await call("POST", `/pets/${pet}/weights`, owner, { weight_kg: 5 })).status, 403, "not your pet");
  assert.equal((await call("POST", `/pets/${pet}/weights`, recep, { weight_kg: 5 })).status, 403, "owners only");
  const w = await call("POST", `/pets/${pet}/weights`, own, { weight_kg: 5.237, note: "ชั่งที่บ้าน" });
  assert.equal(w.status, 201, JSON.stringify(w.body));
  assert.equal(Number(w.body.weight_kg), 5.24);

  const h = await call("GET", `/pets/${pet}/weights`, own);
  assert.equal(h.status, 200, JSON.stringify(h.body));
  assert.deepEqual(h.body.map((p: any) => [p.source, p.weight_kg]), [["clinic", 5.5], ["owner", 5.24]]);
  assert.equal(h.body[1].mine, true);
  assert.equal((await call("GET", `/pets/${pet}/weights`, vet)).body.length, 2, "staff see home weights too");
  assert.equal((await call("GET", `/pets/${pet}/weights`, owner)).status, 403);
  assert.equal(Number((await call("GET", `/pets/${pet}`, recep)).body.weight_kg), 5.5, "home weight does not change the dosing weight");
  assert.equal((await call("DELETE", `/pets/${pet}/weights/${w.body.weight_id}`, owner)).status, 403);
  assert.equal((await call("DELETE", `/pets/${pet}/weights/${w.body.weight_id}`, own)).status, 200);
  assert.equal((await call("GET", `/pets/${pet}/weights`, own)).body.length, 1);

  // photos (migration 016): the owner's photo lives with the owner's account, the clinic's with the clinic —
  // neither ever sees the other's. Any image → square 640 webp.
  const sharp = (await import("sharp")).default;
  const png = await sharp({ create: { width: 900, height: 600, channels: 3, background: "#e8a060" } }).png().toBuffer();
  const key = `p${pet}`;
  const put = async (path: string, tok: string, bytes: Uint8Array, name = "cat.png") => {
    const fd = new FormData();
    fd.set("file", new Blob([new Uint8Array(bytes)]), name);
    const r = await fetch(`${BASE}${path}`, { method: "PUT", headers: auth(tok), body: fd });
    return { status: r.status, body: await r.json() };
  };
  const ownerPath = `/portal/pets/${key}/photo`;
  assert.equal((await put(ownerPath, own, Buffer.from("not an image"), "x.png")).status, 400);
  assert.notEqual((await put(ownerPath, owner, png)).status, 200, "not your pet");
  assert.equal((await put(ownerPath, recep, png)).status, 403, "owners only");
  assert.equal((await put(`/pets/${pet}/photo`, own, png)).status, 403, "the clinic photo route is staff only");
  const up = await put(ownerPath, own, png);
  assert.equal(up.status, 200, JSON.stringify(up.body));
  assert.ok(up.body.photo_version > 0);
  const img = await fetch(`${BASE}${ownerPath}`, { headers: auth(own) });
  assert.equal(img.headers.get("content-type"), "image/webp");
  const meta = await sharp(Buffer.from(await img.arrayBuffer())).metadata();
  assert.deepEqual([meta.width, meta.height], [640, 640]);
  assert.notEqual((await fetch(`${BASE}${ownerPath}`, { headers: auth(owner) })).status, 200, "another owner cannot read it");
  assert.equal(String((await call("GET", `/pets/${pet}`, own)).body.photo_version), String(up.body.photo_version));
  assert.ok((await call("GET", "/portal", own)).body.pets.some((p: any) => p.pet_id === pet && p.photo_key && p.photo_version), "portal list carries the owner's photo");

  // the clinic never sees the owner's photo; its own photo is never shown to the owner
  assert.equal((await call("GET", `/pets/${pet}`, recep)).body.photo_version, null, "clinic does not see the owner's photo");
  assert.equal((await fetch(`${BASE}/pets/${pet}/photo`, { headers: auth(vet) })).status, 404);
  const clinicUp = await put(`/pets/${pet}/photo`, recep, png);
  assert.equal(clinicUp.status, 200, JSON.stringify(clinicUp.body));
  assert.equal((await fetch(`${BASE}/pets/${pet}/photo`, { headers: auth(own) })).status, 403, "owner cannot fetch the clinic photo");
  assert.equal(String((await call("GET", `/pets/${pet}`, own)).body.photo_version), String(up.body.photo_version), "owner still sees their own");
  assert.equal((await call("DELETE", ownerPath, own)).status, 200);
  assert.equal((await call("GET", `/pets/${pet}`, own)).body.photo_version, null, "no fallback to the clinic photo");
  assert.equal((await call("DELETE", `/pets/${pet}/photo`, recep)).status, 200);
});

test("OWNER AVATAR the account's own profile photo: owners only, private, in /auth/me + settings, removable", async () => {
  const { email } = await newAccount("av");
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const sharp = (await import("sharp")).default;
  const png = await sharp({ create: { width: 500, height: 800, channels: 3, background: "#5080d0" } }).png().toBuffer();
  const put = async (tok: string, bytes: Uint8Array, name = "me.png") => {
    const fd = new FormData();
    fd.set("file", new Blob([new Uint8Array(bytes)]), name);
    const r = await fetch(`${BASE}/portal/avatar`, { method: "PUT", headers: auth(tok), body: fd });
    return { status: r.status, body: await r.json() };
  };

  assert.equal((await call("GET", "/auth/me", own)).body.avatar_version, null);
  assert.equal((await fetch(`${BASE}/portal/avatar`, { headers: auth(own) })).status, 404);
  assert.equal((await put(own, Buffer.from("not an image"), "x.png")).status, 400);
  assert.equal((await put(recep, png)).status, 403, "owners only");

  const up = await put(own, png);
  assert.equal(up.status, 200, JSON.stringify(up.body));
  assert.ok(Number(up.body.avatar_version) > 0);
  assert.equal(String((await call("GET", "/auth/me", own)).body.avatar_version), String(up.body.avatar_version));
  assert.equal(String((await call("GET", "/portal/settings", own)).body.profile.avatar_version), String(up.body.avatar_version));
  const img = await fetch(`${BASE}/portal/avatar`, { headers: auth(own) });
  assert.equal(img.headers.get("content-type"), "image/webp");
  const meta = await sharp(Buffer.from(await img.arrayBuffer())).metadata();
  assert.deepEqual([meta.width, meta.height], [640, 640]);
  // the route takes no id: every owner reads only their own
  assert.notEqual(String((await call("GET", "/auth/me", owner)).body.avatar_version), String(up.body.avatar_version));

  assert.equal((await call("DELETE", "/portal/avatar", own)).status, 200);
  assert.equal((await call("GET", "/auth/me", own)).body.avatar_version, null);
  assert.equal((await fetch(`${BASE}/portal/avatar`, { headers: auth(own) })).status, 404);
});

test("APPOINTMENT REQUESTS staff see owner requests, confirm as asked, change time and confirm, or decline — owner told each time", async () => {
  const { email } = await newAccount("rq");
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ ขอนัด", phone: `08${String(Date.now()).slice(-8)}`, email });
  const pet = (await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "ขอนัด", species: "cat" })).body.pet_id;
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const bkk = (days: number, hm: string) => `${new Date(Date.now() + days * 864e5).toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" })}T${hm}`;
  const ask = async (days: number, hm: string) => {
    const r = await call("POST", "/appointments", own, { pet_id: pet, appointment_at: bkk(days, hm), type: "checkup", reason: "ไอ" });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.status, "pending");
    return r.body.appointment_id as number;
  };
  const ownerKinds = async () => ((await call("GET", "/notifications", own)).body.items as any[]);
  const [a1, a2, a3] = [await ask(20, "10:00"), await ask(21, "11:00"), await ask(22, "13:00")];

  // the staff notification opens the request directly
  const staffN = (await call("GET", "/notifications", recep)).body.items as any[];
  assert.ok(staffN.some((n) => n.kind === "appointment_request" && n.link === `/appointments?request=${a1}`));

  // list: pending only, any date, oldest request first, with clash hints; staff only
  const list = await call("GET", "/appointments/requests", recep);
  assert.equal(list.status, 200, JSON.stringify(list.body));
  const mine = list.body.filter((r: any) => [a1, a2, a3].includes(r.appointment_id)).map((r: any) => r.appointment_id);
  assert.deepEqual(mine, [a1, a2, a3]);
  assert.equal(typeof list.body[0].overlapping, "number");
  assert.equal((await call("GET", "/appointments/requests", own)).status, 403);
  assert.equal((await call("POST", `/appointments/${a1}/review`, own, { action: "confirm" })).status, 403, "owners cannot confirm");

  // 1) confirm as asked
  const c1 = await call("POST", `/appointments/${a1}/review`, recep, { action: "confirm" });
  assert.equal(c1.status, 200, JSON.stringify(c1.body));
  assert.equal(c1.body.status, "confirmed");
  assert.equal(c1.body.rescheduled, false);
  assert.equal((await call("POST", `/appointments/${a1}/review`, recep, { action: "reject" })).status, 409, "answered once");

  // 2) change the time → confirmed at once, owner told the new and old time
  assert.equal((await call("POST", `/appointments/${a2}/review`, recep, { action: "confirm", appointment_at: bkk(-1, "10:00") })).status, 400, "not in the past");
  const c2 = await call("POST", `/appointments/${a2}/review`, recep, { action: "confirm", appointment_at: bkk(21, "15:30"), type: "followup", duration_min: 45 });
  assert.equal(c2.status, 200, JSON.stringify(c2.body));
  assert.equal(c2.body.status, "confirmed");
  assert.equal(c2.body.rescheduled, true);
  assert.equal(c2.body.type, "followup");
  assert.equal(c2.body.duration_min, 45);
  const moved = (await ownerKinds()).find((n) => n.kind === "appointment_rescheduled" && n.ref_id === a2);
  assert.ok(moved, "owner told about the new time");
  assert.match(moved.body, /15:30/);
  assert.match(moved.body, /เปลี่ยนจาก/);

  // 3) decline with a reason
  const r3 = await call("POST", `/appointments/${a3}/review`, recep, { action: "reject", reason: "วันนั้นคลินิกปิด" });
  assert.equal(r3.status, 200, JSON.stringify(r3.body));
  assert.equal(r3.body.status, "cancelled");
  assert.equal(r3.body.cancel_reason, "วันนั้นคลินิกปิด");
  const n = await ownerKinds();
  assert.ok(n.some((x) => x.kind === "appointment_confirmed" && x.ref_id === a1));
  assert.ok(n.some((x) => x.kind === "appointment_rejected" && x.ref_id === a3 && /คลินิกปิด/.test(x.body)));
  const left = (await call("GET", "/appointments/requests", recep)).body.map((r: any) => r.appointment_id);
  assert.ok(![a1, a2, a3].some((id) => left.includes(id)), "answered requests leave the list");
});

test("EXTERNAL CLINICS owner records outside appointments (clinic name required), one list with every clinic, clinics never see them, slip photo, reminders, outcome → own vaccine history", async () => {
  const bkk = (ms: number) => new Date(Date.now() + ms).toLocaleString("sv-SE", { timeZone: "Asia/Bangkok" }).replace(" ", "T").slice(0, 16);
  const day = (ms: number) => bkk(ms).slice(0, 10);

  // an account linked to no clinic can already use it
  const { email } = await newAccount("ext");
  let own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const other = (await newAccount("ext2")).session.access_token as string;
  const petName = `อั่งเปา${Date.now() % 100000}`;
  const base = { clinic_name: "โรงพยาบาลสัตว์แสนสุข", clinic_phone: "054-073883", clinic_hn: "671322-1", pet_name: petName, species: "cat", appointment_date: day(10 * 864e5), type: "vaccine", vaccines: ["ลิวโตสไปโรซิส"] };

  assert.equal((await call("POST", "/portal/external-appointments", own, { ...base, clinic_name: "  " })).status, 400, "clinic name required");
  assert.equal((await call("POST", "/portal/external-appointments", own, { ...base, pet_name: "" })).status, 400, "pet name required");
  assert.equal((await call("POST", "/portal/external-appointments", own, { ...base, appointment_date: "2027-02-30" })).status, 400, "not a real date");
  assert.equal((await call("POST", "/portal/external-appointments", own, { ...base, appointment_time: "25:00" })).status, 400);
  assert.equal((await call("POST", "/portal/external-appointments", recep, base)).status, 403, "owners only");
  const a = await call("POST", "/portal/external-appointments", own, base);
  assert.equal(a.status, 201, JSON.stringify(a.body));
  assert.equal(a.body.status, "scheduled");
  assert.deepEqual(a.body.vaccines, ["ลิวโตสไปโรซิส"]);
  const checkup = await call("POST", "/portal/external-appointments", own, { ...base, type: "checkup", vaccines: ["x"], appointment_time: "14:30" });
  assert.deepEqual(checkup.body.vaccines, [], "vaccine detail only for vaccine appointments");
  assert.equal(checkup.body.appointment_time, "14:30");

  // linked to clinic 1 → one list with the clinic's appointments and the outside ones, each labelled
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ ภายนอก", phone: `08${String(Date.now()).slice(-8)}`, email });
  assert.equal(o.body.has_portal, true);
  const pet = (await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "ติ่งติ่ง", species: "cat" })).body.pet_id;
  own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const inClinic = await call("POST", "/appointments", recep, { pet_id: pet, appointment_at: bkk(5 * 864e5), type: "checkup" });
  assert.equal(inClinic.status, 201, JSON.stringify(inClinic.body));
  const u = await call("GET", "/portal/appointments", own);
  assert.equal(u.status, 200, JSON.stringify(u.body));
  const cl = u.body.items.find((i: any) => i.source === "clinic" && i.id === inClinic.body.appointment_id);
  const ex = u.body.items.find((i: any) => i.source === "external" && i.id === a.body.ext_appt_id);
  assert.equal(cl.clinic_id, 1);
  assert.ok(cl.clinic_name);
  assert.equal(ex.clinic_name, "โรงพยาบาลสัตว์แสนสุข");
  assert.equal(ex.clinic_id, null);
  assert.ok(u.body.items.indexOf(cl) < u.body.items.indexOf(ex), "sorted by date across sources");
  assert.ok(u.body.suggest.clinics.some((c: any) => c.clinic_name === "โรงพยาบาลสัตว์แสนสุข" && c.clinic_phone === "054-073883"));
  assert.ok(u.body.suggest.pets.some((p: any) => p.name === "ติ่งติ่ง") && u.body.suggest.pets.some((p: any) => p.name === petName));
  assert.equal(typeof u.body.scan_available, "boolean");

  // cancel a clinic appointment from the combined list (clinic_id given); not a linked clinic → 403
  assert.equal((await call("POST", `/portal/appointments/${inClinic.body.appointment_id}/cancel`, own, { clinic_id: 999999 })).status, 403);
  const cx = await call("POST", `/portal/appointments/${inClinic.body.appointment_id}/cancel`, own, { clinic_id: 1, reason: "ไปคลินิกอื่น" });
  assert.equal(cx.status, 200, JSON.stringify(cx.body));

  // clinics never see them: no staff route, and the clinic database role has no access to the tables
  assert.equal((await call("GET", "/portal/external-appointments", recep)).status, 403);
  assert.ok(!(await call("GET", "/appointments", recep)).body.some((x: any) => x.pet_name === petName));
  await db.query("BEGIN");
  await db.query(`SELECT set_config('role', 'petcare_tenant', true), set_config('app.clinic_id', '1', true)`);
  await assert.rejects(db.query(`SELECT 1 FROM external_appointments`), /permission denied/);
  await db.query("ROLLBACK");
  for (const t of ["external_slips", "external_vaccinations"]) {
    const cols = (await db.query(`SELECT 1 FROM information_schema.columns WHERE table_name = $1 AND column_name = 'clinic_id'`, [t])).rowCount;
    assert.equal(cols, 0, `${t} belongs to no clinic`);
  }

  // a clinic name that is in the system (spaces/case ignored) → linked to that clinic and to the
  // pet's record there; still the owner's only (018)
  const clinic1 = (await db.query(`SELECT name FROM clinics WHERE clinic_id = 1`)).rows[0].name as string;
  assert.ok(u.body.suggest.system_clinics.some((c: any) => c.clinic_id === 1 && c.clinic_name === clinic1), "clinics in the system suggested");
  const typed = ` ${clinic1.toUpperCase().replace(/ /g, "  ")} `;
  const linked = await call("POST", "/portal/external-appointments", own, { ...base, clinic_name: typed, pet_name: "ติ่งติ่ง", pet_key: null });
  assert.equal(linked.status, 201, JSON.stringify(linked.body));
  assert.equal(linked.body.linked_clinic_id, 1);
  assert.equal(linked.body.clinic_name, clinic1, "the clinic's own name");
  assert.equal(linked.body.pet_key, `p${pet}`, "the pet's record at that clinic");
  const lu = (await call("GET", "/portal/appointments", own)).body.items.find((i: any) => i.source === "external" && i.id === linked.body.ext_appt_id);
  assert.equal(lu.linked_clinic_id, 1);
  assert.equal(lu.clinic_id, null, "not a clinic appointment");
  const ov = await call("GET", `/portal/pets/p${pet}`, own);
  assert.equal(ov.status, 200, JSON.stringify(ov.body));
  assert.ok(ov.body.appointments.some((x: any) => x.ext_appt_id === linked.body.ext_appt_id && x.linked_clinic_id === 1), "on the pet's page");
  assert.equal((await db.query(`SELECT 1 FROM appointments WHERE pet_id = $1`, [pet])).rowCount, 1, "nothing written to the clinic");
  const unlinked = await call("PUT", `/portal/external-appointments/${linked.body.ext_appt_id}`, own, { ...base, pet_name: "ติ่งติ่ง" });
  assert.equal(unlinked.body.linked_clinic_id, null, "renamed to an outside clinic → link dropped");
  await call("DELETE", `/portal/external-appointments/${linked.body.ext_appt_id}`, own);

  // another owner cannot read, change or delete them
  assert.equal((await call("GET", `/portal/external-appointments/${a.body.ext_appt_id}`, other)).status, 404);
  assert.equal((await call("PUT", `/portal/external-appointments/${a.body.ext_appt_id}`, other, base)).status, 404);
  assert.equal((await call("DELETE", `/portal/external-appointments/${a.body.ext_appt_id}`, other)).status, 404);
  assert.ok(!(await call("GET", "/portal/appointments", other)).body.items.length);

  // edit (full replace), status kept
  const ed = await call("PUT", `/portal/external-appointments/${a.body.ext_appt_id}`, own, { ...base, vaccines: ["ลิวโตสไปโรซิส", "วัคซีนรวมแมว"], note: "งดอาบน้ำ 1 สัปดาห์" });
  assert.equal(ed.status, 200, JSON.stringify(ed.body));
  assert.equal(ed.body.vaccines.length, 2);
  assert.equal(ed.body.status, "scheduled");

  // slip photo: re-encoded JPEG without metadata, own only, attachable; not an image → 400
  const sharp = (await import("sharp")).default;
  const jpg = await sharp({ create: { width: 1200, height: 1600, channels: 3, background: "#bfdbfe" } }).jpeg().withMetadata({ exif: { IFD0: { Copyright: "gps" } } }).toBuffer();
  const upload = async (token: string, bytes: Uint8Array) => {
    const fd = new FormData();
    fd.set("file", new Blob([new Uint8Array(bytes)]), "slip.jpg");
    const r = await fetch(BASE + "/portal/external-slips", { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: fd });
    return { status: r.status, body: await r.json() };
  };
  assert.equal((await upload(own, new TextEncoder().encode("%PDF-1.4"))).status, 400);
  const sl = await upload(own, jpg);
  assert.equal(sl.status, 201, JSON.stringify(sl.body));
  const got = await fetch(`${BASE}/portal/external-slips/${sl.body.slip_id}`, { headers: { Authorization: `Bearer ${own}` } });
  assert.equal(got.headers.get("content-type"), "image/jpeg");
  assert.equal((await sharp(Buffer.from(await got.arrayBuffer())).metadata()).exif, undefined, "metadata stripped");
  assert.equal((await fetch(`${BASE}/portal/external-slips/${sl.body.slip_id}`, { headers: { Authorization: `Bearer ${other}` } })).status, 404);
  assert.equal((await call("POST", "/portal/external-appointments", other, { ...base, slip_id: sl.body.slip_id })).status, 404, "someone else's slip");
  const withSlip = await call("POST", "/portal/external-appointments", own, { ...base, slip_id: sl.body.slip_id });
  assert.equal(withSlip.body.slip_id, sl.body.slip_id);
  if (!process.env.ANTHROPIC_API_KEY && !u.body.scan_available)
    assert.equal((await call("POST", `/portal/external-slips/${sl.body.slip_id}/scan`, own, {})).status, 503, "scan off without a key");
  assert.equal((await call("POST", `/portal/external-slips/${sl.body.slip_id}/scan`, other, {})).status, u.body.scan_available ? 404 : 503);

  // reminder before (within the 24 h lead), labelled as an outside clinic, sent once; "did you go?" after the date
  const soonAt = bkk(2 * 36e5);
  const soon = await call("POST", "/portal/external-appointments", own, { ...base, appointment_date: soonAt.slice(0, 10), appointment_time: soonAt.slice(11, 16) });
  const past = await call("POST", "/portal/external-appointments", own, { ...base, appointment_date: day(-2 * 864e5) });
  let n = (await call("GET", "/notifications", own)).body.items as any[];
  const rem = n.filter((x) => x.kind === "appointment_reminder" && x.ref_type === "external_appointment" && x.ref_id === soon.body.ext_appt_id);
  assert.equal(rem.length, 1, JSON.stringify(n.slice(0, 5)));
  assert.match(rem[0].title, /โรงพยาบาลสัตว์แสนสุข \(คลินิกภายนอก\)/);
  assert.equal(rem[0].clinic_name, "โรงพยาบาลสัตว์แสนสุข", "the app shows and filters by these");
  assert.equal(rem[0].pet_name, base.pet_name);
  assert.ok(!n.some((x) => x.ref_type === "external_appointment" && x.ref_id === a.body.ext_appt_id), "10 days away: not yet");
  assert.ok(n.some((x) => x.kind === "external_followup" && x.ref_id === past.body.ext_appt_id));
  n = (await call("GET", "/notifications", own)).body.items as any[];
  assert.equal(n.filter((x) => x.ref_type === "external_appointment" && x.ref_id === soon.body.ext_appt_id).length, 1, "sent once");

  // outcome: went → done + the vaccines go to the owner's own outside-clinic history (answering again replaces)
  assert.equal((await call("POST", `/portal/external-appointments/${past.body.ext_appt_id}/outcome`, own, {})).status, 400);
  assert.equal((await call("POST", `/portal/external-appointments/${past.body.ext_appt_id}/outcome`, own, { attended: true, vaccines: [{ vaccine_name: "x", next_due_date: day(-3 * 864e5) }] })).status, 400, "next dose before the shot");
  assert.equal((await call("POST", `/portal/external-appointments/${past.body.ext_appt_id}/outcome`, other, { attended: false })).status, 404);
  const oc = await call("POST", `/portal/external-appointments/${past.body.ext_appt_id}/outcome`, own, {
    attended: true,
    vaccines: [{ vaccine_name: "ลิวโตสไปโรซิส", next_due_date: day(360 * 864e5) }, { vaccine_name: "วัคซีนรวมแมว" }],
  });
  assert.equal(oc.status, 200, JSON.stringify(oc.body));
  assert.equal(oc.body.vaccinations.length, 2);
  const again = await call("POST", `/portal/external-appointments/${past.body.ext_appt_id}/outcome`, own, { attended: true, vaccines: [{ vaccine_name: "ลิวโตสไปโรซิส" }] });
  assert.equal(again.body.vaccinations.length, 1);
  const rec = await call("GET", "/portal/records", own);
  const ev = rec.body.external_vaccinations.filter((v: any) => v.ext_appt_id === past.body.ext_appt_id);
  assert.equal(ev.length, 1);
  assert.equal(ev[0].clinic_name, "โรงพยาบาลสัตว์แสนสุข");
  assert.equal((await db.query(`SELECT count(*)::int AS n FROM vaccinations WHERE pet_id = $1`, [pet])).rows[0].n, 0, "nothing written to the clinic's vaccinations");
  assert.equal((await call("GET", `/portal/external-appointments/${past.body.ext_appt_id}`, own)).body.status, "done");
  assert.equal((await call("POST", `/portal/external-appointments/${checkup.body.ext_appt_id}/outcome`, own, { attended: false })).body.status, "missed");

  // outside vaccine added directly; delete own only
  assert.equal((await call("POST", "/portal/external-vaccinations", own, { pet_name: petName, vaccine_name: "พิษสุนัขบ้า", vaccinated_at: day(-30 * 864e5) })).status, 400, "clinic name required");
  const vx = await call("POST", "/portal/external-vaccinations", own, { clinic_name: "คลินิกเก่า", pet_name: petName, vaccine_name: "พิษสุนัขบ้า", vaccinated_at: day(-30 * 864e5) });
  assert.equal(vx.status, 201, JSON.stringify(vx.body));
  assert.equal((await call("DELETE", `/portal/external-vaccinations/${vx.body.ext_vacc_id}`, other)).status, 404);
  assert.equal((await call("DELETE", `/portal/external-vaccinations/${vx.body.ext_vacc_id}`, own)).status, 200);

  // delete an appointment
  assert.equal((await call("DELETE", `/portal/external-appointments/${a.body.ext_appt_id}`, own)).status, 200);
  assert.equal((await call("GET", `/portal/external-appointments/${a.body.ext_appt_id}`, own)).status, 404);
});

test("OWNER PETS add a pet at home, clinic registers the same name → owner confirms, combined weights/records, unlink, privacy", async () => {
  const { email } = await newAccount("hp");
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });

  // not linked to any clinic yet: can still add a pet and weigh it
  assert.equal((await call("POST", "/portal/pets", own, { name: "โมจิ", species: "fish" })).status, 400);
  const h = await call("POST", "/portal/pets", own, { name: "โมจิ", species: "cat", breed: "เปอร์เซีย", sex: "female" });
  assert.equal(h.status, 201, JSON.stringify(h.body));
  const hk = h.body.pet.key as string;
  assert.match(hk, /^h\d+$/);
  assert.equal((await call("POST", `/portal/pets/${hk}/weights`, own, { weight_kg: 4.2, measured_on: today })).status, 201);
  const dog = (await call("POST", "/portal/pets", own, { name: "โมจิ", species: "dog" })).body.pet.key;
  assert.deepEqual((await call("GET", "/portal/pets", own)).body.suggestions, [], "same name, other species → no suggestion");

  // the clinic registers the owner (same e-mail → linked) and a cat with the same name
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ โมจิ", phone: `08${String(Date.now()).slice(-8)}`, email });
  assert.equal(o.body.has_portal, true);
  const p = await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: " โมจิ", species: "cat", weight_kg: 4.5 });
  assert.equal(p.status, 201, JSON.stringify(p.body));
  const pk = `p${p.body.pet_id}`;
  assert.ok(!("suggestions" in p.body) && !JSON.stringify(p.body).includes(hk), "the clinic learns nothing about the owner's pets");
  const v = await call("POST", "/visits", recep, { pet_id: p.body.pet_id, chief_complaint: "ตรวจสุขภาพ" });
  assert.equal((await call("PUT", `/visits/${v.body.visit_id}/triage`, recep, { weight_kg: 4.6 })).status, 200);

  // the OWNER is asked (notification + suggestion), not the clinic
  const n = await call("GET", "/notifications", own);
  assert.ok(n.body.items.some((x: any) => x.kind === "pet_match" && x.link === "/portal/pets?match=1"), JSON.stringify(n.body.items));
  const s = await call("GET", "/portal/pets", own);
  assert.deepEqual(s.body.suggestions.map((x: any) => [x.a, x.b].sort()), [[hk, pk].sort()]);

  // someone else cannot link, read or weigh these
  assert.equal((await call("POST", "/portal/pet-links", owner, { keys: [hk, pk] })).status, 404);
  assert.equal((await call("GET", `/portal/pets/${hk}`, owner)).status, 404);
  assert.equal((await call("POST", `/portal/pets/${pk}/weights`, owner, { weight_kg: 1 })).status, 404);
  assert.equal((await call("POST", "/portal/pet-links", own, { keys: [hk, dog] })).status, 400, "different species");

  // yes → one animal: combined weights from the clinic and from home
  const l = await call("POST", "/portal/pet-links", own, { keys: [hk, pk], via: "match" });
  assert.equal(l.status, 200, JSON.stringify(l.body));
  assert.deepEqual([...l.body.keys].sort(), [hk, pk].sort());
  const after = (await call("GET", "/portal/pets", own)).body;
  assert.equal(after.suggestions.length, 0);
  assert.equal(after.groups.length, 2, "the cat (2 records) and the dog");
  const w = await call("GET", `/portal/pets/${pk}/weights`, own);
  assert.equal(w.status, 200, JSON.stringify(w.body));
  assert.deepEqual(w.body.map((x: any) => [x.source, x.weight_kg]).sort(), [["clinic", 4.6], ["owner", 4.2]]);
  assert.ok(w.body.some((x: any) => x.source === "clinic" && x.place !== "ที่บ้าน"));
  // the clinic still sees only its own
  const staff = await call("GET", `/pets/${p.body.pet_id}/weights`, vet);
  assert.deepEqual(staff.body.map((x: any) => x.weight_kg), [4.6], "home record's weights never reach the clinic");
  const leaked = await db.query(`SELECT count(*)::int AS n FROM pet_weights WHERE pet_id = $1`, [p.body.pet_id]);
  assert.equal(leaked.rows[0].n, 0, "nothing copied into the clinic's tables");

  // outside-clinic appointment tied to the pet shows on its page; someone else's pet cannot be named
  const theirs = (await db.query(`SELECT p.pet_id FROM pets p JOIN owners o ON o.owner_id = p.owner_id WHERE o.user_id IS NULL LIMIT 1`)).rows[0].pet_id;
  const extBody = { clinic_name: "รพ.สัตว์ข้างนอก", pet_name: "โมจิ", species: "cat", appointment_date: today, type: "vaccine", vaccines: ["วัคซีนรวมแมว"] };
  assert.equal((await call("POST", "/portal/external-appointments", own, { ...extBody, pet_key: `p${theirs}` })).status, 404);
  assert.equal((await call("POST", "/portal/external-appointments", own, { ...extBody, pet_key: "x1" })).status, 400);
  const ea = await call("POST", "/portal/external-appointments", own, { ...extBody, pet_key: hk });
  assert.equal(ea.status, 201, JSON.stringify(ea.body));
  assert.equal(ea.body.pet_key, hk);
  const ov = await call("GET", `/portal/pets/${pk}`, own);
  assert.equal(ov.status, 200, JSON.stringify(ov.body));
  assert.ok(ov.body.appointments.some((a: any) => a.external && a.ext_appt_id === ea.body.ext_appt_id));
  assert.ok(ov.body.visits.some((x: any) => x.visit_id === v.body.visit_id && x.clinic_name));
  // went → the vaccine is recorded against the same pet
  const done = await call("POST", `/portal/external-appointments/${ea.body.ext_appt_id}/outcome`, own, { attended: true, vaccines: [{ vaccine_name: "วัคซีนรวมแมว" }] });
  assert.equal(done.status, 200, JSON.stringify(done.body));
  assert.equal(done.body.vaccinations[0].pet_key, hk);
  assert.ok((await call("GET", `/portal/pets/${hk}`, own)).body.vaccinations.some((x: any) => x.external && x.vaccine_name === "วัคซีนรวมแมว"));

  // only pets the owner added can be edited / deleted here
  assert.equal((await call("PUT", `/portal/pets/${pk}`, own, { name: "x", species: "cat" })).status, 400);
  assert.equal((await call("PUT", `/portal/pets/${hk}`, own, { name: "โมจิจัง", species: "cat" })).body.name, "โมจิจัง");

  // not the same after all → separate, and not suggested again
  assert.equal((await call("DELETE", `/portal/pet-links/${pk}`, own)).status, 200);
  const split = (await call("GET", "/portal/pets", own)).body;
  assert.equal(split.groups.length, 3);
  await call("PUT", `/portal/pets/${hk}`, own, { name: "โมจิ", species: "cat" });
  assert.equal((await call("GET", "/portal/pets", own)).body.suggestions.length, 0, "turned down → not asked again");

  // deleting the home pet keeps the outside record, untied
  assert.equal((await call("DELETE", `/portal/pets/${hk}`, own)).status, 200);
  assert.equal((await call("GET", `/portal/external-appointments/${ea.body.ext_appt_id}`, own)).body.pet_key, null);
  assert.equal((await call("GET", `/portal/pets/${hk}`, own)).status, 404);
});

test("OWNER PETS a declined suggestion: dismiss is remembered; staff cannot use the owner routes", async () => {
  const { email } = await newAccount("hd");
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  const h = (await call("POST", "/portal/pets", own, { name: "ข้าวตู", species: "dog" })).body.pet.key;
  const o = await call("POST", "/owners", recep, { full_name: "เจ้าของ ข้าวตู", phone: `08${String(Date.now()).slice(-8)}`, email });
  const p = await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "ข้าวตู", species: "dog" });
  const pk = `p${p.body.pet_id}`;
  assert.equal((await call("GET", "/portal/pets", own)).body.suggestions.length, 1);
  assert.equal((await call("POST", "/portal/pet-links/dismiss", own, { a: h, b: pk })).status, 200);
  assert.equal((await call("GET", "/portal/pets", own)).body.suggestions.length, 0);
  // the owner can still link them by hand later
  assert.equal((await call("POST", "/portal/pet-links", own, { keys: [pk, h] })).status, 200);
  assert.equal((await call("GET", "/portal/pets", own)).body.groups.length, 1);
  assert.equal((await call("GET", "/portal/pets", recep)).status, 403);
  assert.equal((await call("GET", `/portal/pets/${pk}`, vet)).status, 403);
});

test("PDPA consent: accounts from before the notice are asked first; AI slip reading needs its own consent, can be withdrawn", async () => {
  const { email } = await newAccount("pdpa");
  const own = await call("POST", "/auth/login", undefined, { email, password: "Secret123" }).then((r) => r.body.access_token as string);
  assert.equal((await call("GET", "/auth/me", own)).body.privacy_ok, true, "accepted at sign-up");

  // an account from before the notice (or after it changed) → privacy_ok false until accepted
  await db.query(`UPDATE users SET privacy_version = NULL WHERE email = $1`, [email]);
  const me = (await call("GET", "/auth/me", own)).body;
  assert.equal(me.privacy_ok, false);
  assert.equal(me.ai_scan_consent, false);
  assert.equal((await call("POST", "/auth/consent", own, { privacy: false })).status, 400);
  assert.equal((await call("POST", "/auth/consent", own, {})).status, 400);
  const ok = await call("POST", "/auth/consent", own, { privacy: true });
  assert.equal(ok.status, 200, JSON.stringify(ok.body));
  assert.equal(ok.body.privacy_ok, true);

  // AI slip reading: refused without consent (when the scan is set up), consent and withdrawal are recorded
  const sharp = (await import("sharp")).default;
  const jpg = await sharp({ create: { width: 300, height: 200, channels: 3, background: "#ffffff" } }).jpeg().toBuffer();
  const fd = new FormData();
  fd.set("file", new Blob([new Uint8Array(jpg)]), "slip.jpg");
  const up = await fetch(`${BASE}/portal/external-slips`, { method: "POST", headers: auth(own), body: fd }).then(async (r) => ({ status: r.status, body: await r.json() }));
  assert.equal(up.status, 201, JSON.stringify(up.body));
  const scan = await call("POST", `/portal/external-slips/${up.body.slip_id}/scan`, own, {});
  const available = (await call("GET", "/portal/appointments", own)).body.scan_available;
  if (available) {
    assert.equal(scan.status, 403, "no consent → the photo is not sent");
    assert.equal(scan.body.details?.code, "AI_CONSENT_REQUIRED");
  } else assert.equal(scan.status, 503);
  assert.equal((await call("POST", "/auth/consent", own, { ai_scan: "yes" })).status, 400);
  assert.equal((await call("POST", "/auth/consent", own, { ai_scan: true })).body.ai_scan_consent, true);
  assert.equal((await call("POST", "/auth/consent", own, { ai_scan: false })).body.ai_scan_consent, false);
  const ev = await db.query(`SELECT kind, granted FROM consent_events e JOIN users u USING (user_id) WHERE u.email = $1 ORDER BY event_id`, [email]);
  assert.deepEqual(ev.rows.map((r: any) => `${r.kind}:${r.granted}`), ["privacy:true", "privacy:true", "ai_scan:true", "ai_scan:false"]);

  // staff accounts accept the notice too, but AI slip consent is for pet owners only
  assert.equal((await call("POST", "/auth/consent", vet, { ai_scan: true })).status, 403);
  assert.equal((await call("GET", "/auth/consent", vet)).status, 200);
});

test("ACCOUNT DELETE owner deletes their account: own data gone, clinic records kept, staff refused", async () => {
  const { email, session } = await newAccount("bye");
  const tok = session.access_token as string;
  const uid = (await db.query(`SELECT user_id FROM users WHERE email = $1`, [email])).rows[0].user_id as number;

  // linked to the reception's clinic, with a clinic pet + a weight the owner recorded there
  const o = await call("POST", "/owners", recep, { full_name: "ลบ บัญชี", phone: "084-444-5555", email });
  assert.equal(o.body.has_portal, true);
  const petId = (await call("POST", "/pets", recep, { owner_id: o.body.owner_id, name: "คงอยู่", species: "dog" })).body.pet_id;
  await db.query(`INSERT INTO pet_weights (clinic_id, pet_id, weight_kg, measured_on, recorded_by) VALUES ($1, $2, 5, CURRENT_DATE, $3)`, [ownerClinic, petId, uid]);
  // things that are the owner's alone
  assert.equal((await call("POST", "/portal/pets", tok, { name: "บ้าน", species: "cat" })).status, 201);
  assert.equal((await call("POST", "/devices", tok, { token: `fcm-bye-${uid}-${"x".repeat(40)}`, platform: "android" })).status, 200);

  assert.equal((await call("DELETE", "/auth/me", tok, {})).status, 400, "needs confirm");
  assert.equal((await call("DELETE", "/auth/me", recep, { confirm: true })).status, 403, "staff cannot self-delete");
  const del = await call("DELETE", "/auth/me", tok, { confirm: true });
  assert.equal(del.status, 200, JSON.stringify(del.body));

  assert.equal((await db.query(`SELECT 1 FROM users WHERE user_id = $1`, [uid])).rowCount, 0);
  assert.equal((await db.query(`SELECT 1 FROM home_pets WHERE user_id = $1`, [uid])).rowCount, 0);
  assert.equal((await db.query(`SELECT 1 FROM device_tokens WHERE user_id = $1`, [uid])).rowCount, 0);
  // the clinic keeps its client, pet and weight, without the app link
  assert.equal((await db.query(`SELECT user_id FROM owners WHERE owner_id = $1`, [o.body.owner_id])).rows[0].user_id, null);
  assert.equal((await db.query(`SELECT 1 FROM pets WHERE pet_id = $1`, [petId])).rowCount, 1);
  assert.equal((await db.query(`SELECT recorded_by FROM pet_weights WHERE pet_id = $1`, [petId])).rows[0].recorded_by, null);
  // the old session is dead and the e-mail can sign up again
  assert.equal((await call("GET", "/auth/me", tok)).status, 401);
  assert.equal((await call("POST", "/auth/login", undefined, { email, password: "Secret123" })).status, 401);
});
