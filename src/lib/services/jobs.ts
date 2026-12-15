import "server-only";
import { purgeExpiredAuthRows } from "./otp";
import { sendDueReminders } from "./ownerNotify";

/**
 * The scheduled work, run every few minutes either by the in-process timer (instrumentation.ts,
 * a long-running server) or by an external cron calling GET /api/cron/reminders (serverless hosts).
 * Safe to run twice at the same time: every reminder is claimed atomically before it is sent.
 */
export async function runScheduledJobs() {
  const started = Date.now();
  const [otp, reminders] = await Promise.allSettled([purgeExpiredAuthRows(), sendDueReminders()]);
  if (otp.status === "rejected") console.error("[cron] OTP purge failed", otp.reason);
  if (reminders.status === "rejected") console.error("[cron] reminders failed", reminders.reason);
  return {
    ok: otp.status === "fulfilled" && reminders.status === "fulfilled",
    otp_purged: otp.status === "fulfilled" ? otp.value : null,
    reminders_sent: reminders.status === "fulfilled" ? reminders.value : null,
    ms: Date.now() - started,
  };
}
