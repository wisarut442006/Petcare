// Usage: npm run db:migrate — applies the db/migrations/*.sql files not applied yet (recorded in schema_migrations)
import { existsSync } from "node:fs";
import { Client } from "pg";
import { runMigrations } from "./runMigrations";

if (existsSync(".env.local")) process.loadEnvFile(".env.local");
else if (existsSync(".env")) process.loadEnvFile(".env");

async function main() {
  const client = new Client({ connectionString: process.env.DATABASE_URL });
  await client.connect();
  try {
    await runMigrations(client);
  } finally {
    await client.end();
  }
}
main().catch((e) => {
  console.error(e);
  process.exit(1);
});
