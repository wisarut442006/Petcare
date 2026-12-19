-- =====================================================================
-- 017 — Profile photo of a pet owner's account (owner portal / app)
-- Idempotent: safe to run again.
--
-- The photo belongs to the owner's account and is shown only to the owner:
--   * one row per user; no clinic_id
--   * closed to the clinic role (petcare_tenant): no grant, RLS on with no policy
--   * deleted with the account (ON DELETE CASCADE)
-- =====================================================================

CREATE TABLE IF NOT EXISTS user_avatars (
  user_id    INT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
  mime       VARCHAR(40) NOT NULL,
  data       BYTEA NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE user_avatars ENABLE ROW LEVEL SECURITY;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
    REVOKE ALL ON user_avatars FROM petcare_tenant;
  END IF;
END $$;
