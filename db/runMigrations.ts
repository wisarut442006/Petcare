// Shared by db/migrate.ts and db/seed.ts: applies db/migrations/*.sql in name order and records each
// file in schema_migrations, so later runs apply only new files.
// A database from before this table existed (tables present, nothing recorded) gets every file once
// more — they are written to be re-runnable — and is then recorded as up to date.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Client } from "pg";

const DIR = join(__dirname, "migrations");

export async function runMigrations(client: Client, log: (msg: string) => void = console.log) {
  await client.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
    filename   VARCHAR(200) PRIMARY KEY,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT now()
  )`);
  const done = new Set((await client.query<{ filename: string }>(`SELECT filename FROM schema_migrations`)).rows.map((r) => r.filename));
  const files = readdirSync(DIR).filter((n) => n.endsWith(".sql")).sort();
  let applied = 0;
  for (const f of files) {
    if (done.has(f)) continue;
    const sql = readFileSync(join(DIR, f), "utf8");
    await client.query("BEGIN");
    try {
      await client.query(sql.charCodeAt(0) === 0xfeff ? sql.slice(1) : sql);
      await client.query(`INSERT INTO schema_migrations (filename) VALUES ($1)`, [f]);
      await client.query("COMMIT");
    } catch (e) {
      await client.query("ROLLBACK");
      throw new Error(`migration ${f} failed: ${(e as Error).message}`, { cause: e });
    }
    log(`✓ ${f}`);
    applied++;
  }
  if (!applied) log("✓ database is up to date");
  return applied;
}
