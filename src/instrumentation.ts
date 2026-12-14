// Runs once when the Next.js server starts.
export async function register() {
  if (process.env.NEXT_RUNTIME !== "nodejs") return;
  const { purgeExpiredAuthRows } = await import("./lib/services/otp");
  const sweep = () =>
    purgeExpiredAuthRows()
      .then((n) => n && console.log(`[auth] purged ${n} expired OTP code(s)`))
      .catch((e) => console.error("[auth] OTP purge failed", e));
  sweep();
  setInterval(sweep, 5 * 60 * 1000).unref(); // delete expired OTP codes every 5 minutes

  // owner-app reminders: appointments (24 h / 3 h before) and vaccines due soon
  const { sendDueReminders } = await import("./lib/services/ownerNotify");
  const remind = () =>
    sendDueReminders()
      .then((n) => n && console.log(`[notify] sent ${n} reminder(s)`))
      .catch((e) => console.error("[notify] reminders failed", e));
  remind();
  setInterval(remind, 5 * 60 * 1000).unref();
}
