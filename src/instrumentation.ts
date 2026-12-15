// Runs once when the Next.js server starts.
export async function register() {
  if (process.env.NEXT_RUNTIME !== "nodejs") return;
  // In-process timer for a long-running server (npm run dev / next start). On a serverless host the
  // process does not stay up, so an external cron calls GET /api/cron/reminders instead; set
  // INTERNAL_CRON=off there (or keep both: each reminder is claimed once, never sent twice).
  if (process.env.INTERNAL_CRON === "off") return;
  const { runScheduledJobs } = await import("./lib/services/jobs");
  const tick = () =>
    runScheduledJobs()
      .then((r) => {
        if (r.otp_purged) console.log(`[auth] purged ${r.otp_purged} expired OTP code(s)`);
        if (r.reminders_sent) console.log(`[notify] sent ${r.reminders_sent} reminder(s)`);
      })
      .catch((e) => console.error("[cron] failed", e));
  tick();
  setInterval(tick, 5 * 60 * 1000).unref(); // OTP clean-up + appointment / vaccine reminders every 5 minutes
}
