// Usage: npm run db:setup — prepare a NEW, EMPTY production database (e.g. Supabase): tables only, no demo data.
// Target: PROD_DATABASE_URL (kept apart from DATABASE_URL so the local demo database is never touched).
//   * empty database → schema.sql + every migration, then:
//       - removes the placeholder clinic #1 that migration 002 creates for old single-clinic installs
//       - adds the base roles (OWNER, RECEPTIONIST, VET, MANAGER; NURSE comes from 003)
//       - Supabase: closes the auto-generated Data API to its anon / authenticated roles (the app
//         connects directly; nothing should be readable with the public anon key)
//   * database already set up by this script (schema_migrations present) → applies new migrations only
//   * anything else (tables but no schema_migrations) → stops without changing anything
// Clinics then sign up through /register/clinic; staff and owners are created in the app.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { Client } from "pg";
import { runMigrations } from "./runMigrations";

if (existsSync(".env.local")) process.loadEnvFile(".env.local");
else if (existsSync(".env")) process.loadEnvFile(".env");

const ROLES: [string, string, string][] = [
  ["OWNER", "เจ้าของสัตว์", "ดูโปรไฟล์สัตว์เลี้ยงของตนเอง ประวัติการรักษา/วัคซีน และจองนัดหมาย"],
  ["RECEPTIONIST", "พนักงานต้อนรับ", "ทะเบียน คิวตรวจ รับฝากเลี้ยง และการเงิน"],
  ["VET", "สัตวแพทย์", "ตรวจรักษา สั่งยา บันทึกวัคซีน และนัดติดตาม"],
  ["MANAGER", "ผู้จัดการ / ผู้ดูแลระบบ", "จัดการผู้ใช้ สต็อกยา และรายงาน"],
];

async function main() {
  const url = process.env.PROD_DATABASE_URL;
  if (!url) throw new Error("PROD_DATABASE_URL is not set (put the Supabase connection string in .env.local)");
  if (url === process.env.DATABASE_URL) throw new Error("PROD_DATABASE_URL is the same as DATABASE_URL — refusing to run on the local database");
  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    const where = (await client.query<{ db: string; host: string | null; v: string }>(
      `SELECT current_database() AS db, inet_server_addr()::text AS host, split_part(version(), ' ', 2) AS v`,
    )).rows[0];
    console.log(`→ connected: database "${where.db}" (PostgreSQL ${where.v})`);

    const tables = (await client.query<{ t: string }>(`SELECT tablename AS t FROM pg_tables WHERE schemaname = 'public'`)).rows.map((r) => r.t);
    if (tables.includes("schema_migrations")) {
      console.log("→ already set up — applying new migrations only");
      await runMigrations(client);
      return;
    }
    if (tables.length) throw new Error(`the database is not empty (${tables.length} tables in public: ${tables.slice(0, 8).join(", ")}…) — stopping without changes`);

    console.log("→ applying schema.sql");
    const schema = readFileSync(join(__dirname, "schema.sql"), "utf8");
    await client.query(schema.charCodeAt(0) === 0xfeff ? schema.slice(1) : schema);
    await runMigrations(client, (m) => console.log(`→ ${m}`));

    await client.query("BEGIN");
    // placeholder clinic #1 (and its demo licence record) from 002 — not a real clinic
    await client.query(`DELETE FROM clinic_license_checks WHERE clinic_id = 1`);
    await client.query(`DELETE FROM clinics WHERE clinic_id = 1 AND NOT EXISTS (SELECT 1 FROM users WHERE clinic_id = 1)`);
    await client.query(`SELECT setval('clinics_clinic_id_seq', 1, false)`); // the first real clinic gets id 1
    for (const r of ROLES)
      await client.query(`INSERT INTO roles (code, name_th, description) VALUES ($1,$2,$3) ON CONFLICT (code) DO NOTHING`, r);
    await client.query("COMMIT");
    console.log("→ removed placeholder clinic, added roles");

    // Supabase exposes the public schema through its Data API to these roles: take all access away
    const sbRoles = (await client.query<{ r: string }>(`SELECT rolname AS r FROM pg_roles WHERE rolname IN ('anon','authenticated')`)).rows.map((x) => x.r);
    for (const r of sbRoles) {
      await client.query(`REVOKE ALL ON ALL TABLES IN SCHEMA public FROM ${r}`);
      await client.query(`REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM ${r}`);
      await client.query(`REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM ${r}`);
      await client.query(`ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM ${r}`);
      await client.query(`ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM ${r}`);
      await client.query(`ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM ${r}`);
    }
    if (sbRoles.length) console.log(`→ Supabase: revoked Data API access for ${sbRoles.join(", ")}`);

    const counts = (await client.query<{ tables: number; roles: number; clinics: number }>(
      `SELECT (SELECT count(*) FROM pg_tables WHERE schemaname = 'public')::int AS tables,
              (SELECT count(*) FROM roles)::int AS roles, (SELECT count(*) FROM clinics)::int AS clinics`,
    )).rows[0];
    console.log(`✓ done: ${counts.tables} tables, ${counts.roles} roles, ${counts.clinics} clinics — sign up the first clinic at /register/clinic`);
  } finally {
    await client.end();
  }
}
main().catch((e) => {
  console.error(e);
  process.exit(1);
});
