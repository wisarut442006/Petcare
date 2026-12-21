import { timingSafeEqual } from "node:crypto";
import { NextResponse } from "next/server";
import { runScheduledJobs } from "@/lib/services/jobs";

/**
 * GET|POST /api/cron/reminders — run the scheduled work once (OTP clean-up, appointment and vaccine
 * reminders). For hosts where the server does not stay up (e.g. Vercel): call it every 5–15 minutes
 * from the host's cron or a free external cron service.
 * Auth: header "Authorization: Bearer <CRON_SECRET>" (what Vercel Cron sends) or "?key=<CRON_SECRET>"
 * for cron services that can only call a URL. Off (404) until CRON_SECRET is set.
 * → { ok, otp_purged, reminders_sent, uploads_purged, ms }
 */
async function handle(req: Request) {
  const secret = process.env.CRON_SECRET;
  if (!secret) return NextResponse.json({ error: "cron endpoint is not enabled (set CRON_SECRET)" }, { status: 404 });
  const header = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  const given = header || new URL(req.url).searchParams.get("key") || "";
  const a = Buffer.from(given);
  const b = Buffer.from(secret);
  if (a.length !== b.length || !timingSafeEqual(a, b)) return NextResponse.json({ error: "unauthorized" }, { status: 401 });

  const result = await runScheduledJobs();
  return NextResponse.json(result, { status: result.ok ? 200 : 500, headers: { "Cache-Control": "no-store" } });
}

export const GET = handle;
export const POST = handle;
