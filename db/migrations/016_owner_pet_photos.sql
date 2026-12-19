-- =====================================================================
-- 016 — Pet profile photos the owner sets in the owner portal / app
-- Idempotent: safe to run again.
--
-- The owner's photo of their pet belongs to the owner's app account, never to a clinic:
--   * keyed by user + pet key (p<pets.pet_id> | h<home_pets.home_pet_id>, as in 014); no clinic_id
--   * closed to the clinic role (petcare_tenant): no grant, RLS on with no policy
--   * one photo per record; records the owner linked as the same animal show one of them
-- A clinic's own photo of a patient stays in pet_photos (009) and is never shown to the owner.
-- =====================================================================

CREATE TABLE IF NOT EXISTS owner_pet_photos (
  user_id    INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  pet_key    VARCHAR(20) NOT NULL CHECK (pet_key ~ '^[ph][0-9]+$'),
  mime       VARCHAR(40) NOT NULL,
  data       BYTEA NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, pet_key)
);

ALTER TABLE owner_pet_photos ENABLE ROW LEVEL SECURITY;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
    REVOKE ALL ON owner_pet_photos FROM petcare_tenant;
  END IF;
END $$;
