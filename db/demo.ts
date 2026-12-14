// Usage: npm run db:demo   (after `npm run db:reset`, with the dev server running)
// Plays real flows through the API so requests, referrals and notifications are created by the app itself:
//   * the owner asks for appointments at both clinics → staff confirm one at another time, one stays pending
//   * the owner transfers ข้าวปั้น's history from clinic 1 → clinic 2 claims the code and accepts it
//   * clinic 1 issues a referral for มะลิ → waits in the owner's inbox
const BASE = (process.env.BASE_URL ?? "http://localhost:3000") + "/api";

async function call(method: string, path: string, token?: string, payload?: unknown) {
  const r = await fetch(BASE + path, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: payload === undefined ? undefined : JSON.stringify(payload),
  });
  const body = await r.json().catch(() => null);
  if (!r.ok) throw new Error(`${method} ${path} → ${r.status} ${JSON.stringify(body)}`);
  return body;
}
const login = async (email: string) => (await call("POST", "/auth/login", undefined, { email, password: "password123" })).access_token as string;
const bkk = (days: number, hm: string) => `${new Date(Date.now() + days * 864e5).toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" })}T${hm}`;

async function main() {
  await fetch(BASE + "/auth/me").catch(() => {
    throw new Error(`dev server not reachable at ${BASE} — start it with npm run dev`);
  });
  const [recep1, recep2] = await Promise.all([login("reception@vet.local"), login("c2-reception@vet.local")]);
  let own = await login("owner@vet.local");

  // --- clinic 1 (the owner's default clinic) ---
  own = (await call("POST", "/auth/switch-clinic", own, { clinic_id: 1 })).access_token;
  const p1 = await call("GET", "/portal", own);
  const khaopan = p1.pets.find((p: any) => p.name === "ข้าวปั้น");
  const mali = p1.pets.find((p: any) => p.name === "มะลิ");
  await call("POST", "/appointments", own, { pet_id: mali.pet_id, appointment_at: bkk(3, "14:00"), type: "vaccine", reason: "วัคซีนรวมแมวเลยกำหนด อยากมาฉีดค่ะ" });
  console.log("✓ owner asked clinic 1 for an appointment (pending — see คำขอนัดหมาย)");

  // path A: the owner transfers ข้าวปั้น's history out of clinic 1
  const refA = await call("POST", "/portal/referrals", own, { pet_id: khaopan.pet_id, clinic_id: 1 });
  console.log(`✓ owner issued referral ${refA.code} for ข้าวปั้น`);
  // path B: clinic 1 issues a referral for มะลิ (shows in the owner's inbox, still pending)
  const refB = await call("POST", "/referrals", recep1, { pet_id: mali.pet_id });
  console.log(`✓ clinic 1 issued referral ${refB.code} for มะลิ (pending)`);

  // clinic 2 receives ข้าวปั้น: claim the code, accept as a new patient record
  await call("POST", "/referrals/claim", recep2, { code: refA.code });
  await call("POST", `/referrals/${refA.referral_id}/accept`, recep2, { create_new: true });
  console.log("✓ clinic 2 claimed and accepted ข้าวปั้น's history (imported, read-only)");

  // --- clinic 2 ---
  own = (await call("POST", "/auth/switch-clinic", own, { clinic_id: 2 })).access_token;
  const p2 = await call("GET", "/portal", own);
  const mochi = p2.pets.find((p: any) => p.name === "โมจิ");
  const a1 = await call("POST", "/appointments", own, { pet_id: mochi.pet_id, appointment_at: bkk(5, "10:00"), type: "checkup", reason: "ติดตามน้ำหนัก" });
  await call("POST", `/appointments/${a1.appointment_id}/review`, recep2, { action: "confirm", appointment_at: bkk(5, "11:30") });
  console.log("✓ owner asked clinic 2; staff confirmed it at another time (owner notified)");
  await call("POST", "/appointments", own, { pet_id: mochi.pet_id, appointment_at: bkk(9, "16:00"), type: "grooming", reason: "ตัดเล็บ อาบน้ำ" });
  console.log("✓ owner asked clinic 2 for another appointment (pending)");

  // the owner looks at clinic 1 by default
  await call("POST", "/auth/switch-clinic", own, { clinic_id: 1 });
  console.log("✓ demo flows done");
}

main().catch((e) => {
  console.error(e.message ?? e);
  process.exit(1);
});
