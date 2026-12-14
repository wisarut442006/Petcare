-- =====================================================================
-- 009 — Pet profile photo + weights the owner records at home
-- Idempotent: safe to run again.
--
--  * pet_photos: one photo per pet record (webp ≤ 640, metadata stripped); set by the owner in the
--    portal / app or by staff. Private: served only to the pet's owner and the clinic's staff.
--  * pet_weights: weights the owner weighs at home. Clinic weights stay where they are
--    (visits.weight_kg / treatments.weight_kg) and are merged in by GET /api/pets/:id/weights.
--    A home weight never changes pets.weight_kg (the clinic's weight is used for doses).
-- =====================================================================

CREATE TABLE IF NOT EXISTS pet_photos (
  pet_id     INT PRIMARY KEY REFERENCES pets(pet_id) ON DELETE CASCADE,
  clinic_id  INT NOT NULL DEFAULT app_clinic_id() REFERENCES clinics(clinic_id) ON DELETE CASCADE,
  mime       VARCHAR(40) NOT NULL,
  data       BYTEA NOT NULL,
  updated_by INT REFERENCES users(user_id),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE pet_photos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON pet_photos;
CREATE POLICY tenant_isolation ON pet_photos USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());
GRANT SELECT, INSERT, UPDATE, DELETE ON pet_photos TO petcare_tenant;

CREATE TABLE IF NOT EXISTS pet_weights (
  weight_id   SERIAL PRIMARY KEY,
  clinic_id   INT NOT NULL DEFAULT app_clinic_id() REFERENCES clinics(clinic_id) ON DELETE CASCADE,
  pet_id      INT NOT NULL REFERENCES pets(pet_id) ON DELETE CASCADE,
  weight_kg   NUMERIC(6,2) NOT NULL CHECK (weight_kg > 0 AND weight_kg < 1000),
  measured_on DATE NOT NULL,
  note        VARCHAR(200),
  recorded_by INT REFERENCES users(user_id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_pet_weights_pet ON pet_weights(pet_id, measured_on);
ALTER TABLE pet_weights ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON pet_weights;
CREATE POLICY tenant_isolation ON pet_weights USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());
GRANT SELECT, INSERT, UPDATE, DELETE ON pet_weights TO petcare_tenant;
GRANT USAGE, SELECT ON SEQUENCE pet_weights_weight_id_seq TO petcare_tenant;
