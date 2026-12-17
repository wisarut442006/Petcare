-- =====================================================================
-- 015 — PDPA: acceptance of the privacy notice, consent to AI slip reading, clinic data-processing terms
-- Idempotent: safe to run again.
--
--   users.privacy_version / privacy_accepted_at   which version of the privacy notice (src/lib/privacy.ts)
--                                                 the account accepted, and when. NULL = not yet: the app
--                                                 asks before anything else at the next visit.
--   users.ai_scan_consent_at                      consent to send slip photos to the AI provider (abroad);
--                                                 NULL = not given / withdrawn → no scan, typing still works
--   clinics.dpa_version / dpa_accepted_at / _by   the clinic accepted that PetCare processes its patients'
--                                                 data on its behalf (data processor terms in the notice)
--   consent_events                                every grant / withdrawal, kept as evidence (PDPA s.19)
-- =====================================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS privacy_version VARCHAR(20);
ALTER TABLE users ADD COLUMN IF NOT EXISTS privacy_accepted_at TIMESTAMPTZ;
ALTER TABLE users ADD COLUMN IF NOT EXISTS ai_scan_consent_at TIMESTAMPTZ;

ALTER TABLE clinics ADD COLUMN IF NOT EXISTS dpa_version VARCHAR(20);
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS dpa_accepted_at TIMESTAMPTZ;
ALTER TABLE clinics ADD COLUMN IF NOT EXISTS dpa_accepted_by INT REFERENCES users(user_id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS consent_events (
  event_id   SERIAL PRIMARY KEY,
  user_id    INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  kind       VARCHAR(20) NOT NULL CHECK (kind IN ('privacy', 'ai_scan', 'clinic_dpa')),
  version    VARCHAR(20),
  granted    BOOLEAN NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_consent_events_user ON consent_events(user_id, created_at);

-- account-level records: closed to the clinic role, as in 013 / 014
ALTER TABLE consent_events ENABLE ROW LEVEL SECURITY;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
    REVOKE ALL ON consent_events FROM petcare_tenant;
    REVOKE ALL ON SEQUENCE consent_events_event_id_seq FROM petcare_tenant;
  END IF;
END $$;
