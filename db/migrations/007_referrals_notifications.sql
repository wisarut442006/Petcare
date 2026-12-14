-- =====================================================================
-- 007 — Referrals (ใบส่งตัว / ย้ายประวัติ), notifications, device tokens
-- Idempotent: safe to run again.
--
-- A referral is a COPY of a pet's history, frozen when it is issued (snapshot JSONB). It is issued
--  * by the pet owner from the app/portal (issued_via = 'owner'), or
--  * by the clinic that holds the record (issued_via = 'clinic'); then it also lands in the owner's app.
-- It carries an 8-character code (Crockford base32, shown XXXX-XXXX), valid 30 days, claimable once.
-- The receiving clinic enters the code (or scans the QR on the PDF) → status stays 'pending' with
-- claimed_clinic_id set → staff accept (link to a pet / create one) or reject.
-- The source clinic keeps its own records untouched and never sees which clinic claimed the code.
--
-- Referrals span clinics, so the app reads and writes them outside the clinic context with explicit
-- filters (src/lib/services/referrals.ts). RLS is still on as a safety net for clinic-scoped queries.
-- =====================================================================

CREATE TABLE IF NOT EXISTS referrals (
  referral_id       SERIAL PRIMARY KEY,
  code              CHAR(8) NOT NULL UNIQUE,               -- stored without the dash
  issued_via        VARCHAR(10) NOT NULL CHECK (issued_via IN ('owner', 'clinic')),
  source_clinic_id  INT NOT NULL REFERENCES clinics(clinic_id),
  source_pet_id     INT NOT NULL,
  source_owner_id   INT NOT NULL,
  owner_user_id     INT REFERENCES users(user_id) ON DELETE SET NULL,  -- the owner's app account, if linked
  issued_by         INT REFERENCES users(user_id) ON DELETE SET NULL,
  pet_name          VARCHAR(100) NOT NULL,
  species           VARCHAR(30) NOT NULL,
  owner_name        VARCHAR(150) NOT NULL,
  snapshot          JSONB NOT NULL,
  snapshot_sha256   CHAR(64) NOT NULL,
  status            VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'expired')),
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at        TIMESTAMPTZ NOT NULL DEFAULT now() + interval '30 days',
  claimed_clinic_id INT REFERENCES clinics(clinic_id),
  claimed_at        TIMESTAMPTZ,
  claimed_by        INT REFERENCES users(user_id) ON DELETE SET NULL,
  target_pet_id     INT,                                   -- the receiving clinic's pet (validated in code)
  decided_at        TIMESTAMPTZ,
  decided_by        INT REFERENCES users(user_id) ON DELETE SET NULL,
  reject_reason     TEXT,
  CHECK (claimed_clinic_id IS NULL OR claimed_clinic_id <> source_clinic_id),
  CHECK (status <> 'accepted' OR (claimed_clinic_id IS NOT NULL AND target_pet_id IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS idx_referrals_source ON referrals(source_clinic_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_referrals_claimed ON referrals(claimed_clinic_id, status) WHERE claimed_clinic_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_referrals_owner ON referrals(owner_user_id, created_at DESC) WHERE owner_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_referrals_target ON referrals(claimed_clinic_id, target_pet_id) WHERE status = 'accepted';
CREATE INDEX IF NOT EXISTS idx_referrals_pending_expiry ON referrals(expires_at) WHERE status = 'pending';

ALTER TABLE referrals ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON referrals;
CREATE POLICY tenant_isolation ON referrals
  USING (source_clinic_id = app_clinic_id() OR claimed_clinic_id = app_clinic_id())
  WITH CHECK (source_clinic_id = app_clinic_id() OR claimed_clinic_id = app_clinic_id());

-- Audit log: every step of a referral (issued, sent_to_owner, claimed, accepted, rejected, expired, verified)
CREATE TABLE IF NOT EXISTS referral_events (
  event_id    SERIAL PRIMARY KEY,
  referral_id INT NOT NULL REFERENCES referrals(referral_id) ON DELETE CASCADE,
  event       VARCHAR(20) NOT NULL,
  clinic_id   INT REFERENCES clinics(clinic_id),        -- the clinic acting (NULL: owner / system / public)
  user_id     INT REFERENCES users(user_id) ON DELETE SET NULL,
  detail      JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_referral_events_ref ON referral_events(referral_id, created_at);
ALTER TABLE referral_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON referral_events;
CREATE POLICY tenant_isolation ON referral_events USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());

-- Code entry attempts at the receiving clinic (rate limit against guessing)
CREATE TABLE IF NOT EXISTS referral_code_attempts (
  attempt_id   SERIAL PRIMARY KEY,
  clinic_id    INT NOT NULL REFERENCES clinics(clinic_id) ON DELETE CASCADE,
  user_id      INT REFERENCES users(user_id) ON DELETE SET NULL,
  ok           BOOLEAN NOT NULL,
  attempted_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_referral_attempts ON referral_code_attempts(clinic_id, attempted_at DESC);
ALTER TABLE referral_code_attempts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON referral_code_attempts;
CREATE POLICY tenant_isolation ON referral_code_attempts USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());

-- ---------------------------------------------------------------------
-- In-app notifications. Clinic notifications (clinic_id set) are shared by the clinic's staff;
-- owner notifications (user_id set, clinic_id NULL) belong to one app account.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notifications (
  notification_id SERIAL PRIMARY KEY,
  clinic_id       INT REFERENCES clinics(clinic_id) ON DELETE CASCADE,
  user_id         INT REFERENCES users(user_id) ON DELETE CASCADE,
  kind            VARCHAR(30) NOT NULL,
  title           VARCHAR(200) NOT NULL,
  body            TEXT,
  link            VARCHAR(200),
  ref_type        VARCHAR(20),
  ref_id          INT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  read_at         TIMESTAMPTZ,
  CHECK ((clinic_id IS NULL) <> (user_id IS NULL))
);
CREATE INDEX IF NOT EXISTS idx_notifications_clinic ON notifications(clinic_id, created_at DESC) WHERE clinic_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id, created_at DESC) WHERE user_id IS NOT NULL;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON notifications;
CREATE POLICY tenant_isolation ON notifications USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());

-- Mobile push tokens (FCM for Android, APNs via FCM for iOS). Sending is wired up with the Flutter app.
CREATE TABLE IF NOT EXISTS device_tokens (
  token        VARCHAR(512) PRIMARY KEY,
  user_id      INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  platform     VARCHAR(10) NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_device_tokens_user ON device_tokens(user_id);
-- accounts span clinics: only ever touched outside the clinic context
ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON device_tokens;
CREATE POLICY tenant_isolation ON device_tokens USING (false) WITH CHECK (false);

GRANT SELECT, INSERT, UPDATE, DELETE ON referrals, referral_events, referral_code_attempts, notifications, device_tokens TO petcare_tenant;
GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO petcare_tenant;
