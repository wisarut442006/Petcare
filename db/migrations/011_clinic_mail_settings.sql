-- =====================================================================
-- 011 — Per-clinic e-mail settings (set by the manager in Settings → อีเมลแจ้งเตือน)
-- Idempotent: safe to run again.
--
-- The sending service itself (SMTP or a Resend / Brevo API key) is set once for the whole system
-- in the server environment; each clinic only chooses how its e-mails look and which go out.
--  * mail_sender_name: display name of the sender (default: the clinic's name)
--  * mail_reply_to:    where owners' replies go (default: none → no-reply)
--  * mail_*:           which e-mails are sent (in-app notifications are not affected)
--  * vaccine_remind_days: how many days before the due date vaccine reminders go out (in-app + e-mail)
-- =====================================================================

ALTER TABLE clinics ADD COLUMN IF NOT EXISTS mail_sender_name VARCHAR(100);
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS mail_reply_to VARCHAR(150);
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS mail_receipts BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS mail_appointment_reminders BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS mail_vaccine_reminders BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS vaccine_remind_days INT NOT NULL DEFAULT 7;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'clinics_vaccine_remind_days_range') THEN
    ALTER TABLE clinics ADD CONSTRAINT clinics_vaccine_remind_days_range CHECK (vaccine_remind_days BETWEEN 1 AND 60);
  END IF;
END $$;
