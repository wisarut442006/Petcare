-- =====================================================================
-- 008 — Owner app: notification settings, appointment / vaccine reminders
-- Idempotent: safe to run again.
-- =====================================================================

-- per-account notification settings (missing keys = defaults in src/lib/services/ownerNotify.ts)
ALTER TABLE users ADD COLUMN IF NOT EXISTS notify_prefs JSONB NOT NULL DEFAULT '{}'::jsonb;

-- reminder sent (so each appointment / due vaccine is reminded once)
ALTER TABLE appointments ADD COLUMN IF NOT EXISTS reminded_at TIMESTAMPTZ;
ALTER TABLE appointments ADD COLUMN IF NOT EXISTS cancel_reason TEXT;
ALTER TABLE vaccinations ADD COLUMN IF NOT EXISTS due_reminded_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_appt_reminder ON appointments(appointment_at) WHERE reminded_at IS NULL AND status IN ('pending', 'confirmed');
CREATE INDEX IF NOT EXISTS idx_vacc_due_reminder ON vaccinations(next_due_date) WHERE due_reminded_at IS NULL AND next_due_date IS NOT NULL;
