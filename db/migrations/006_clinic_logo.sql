-- =====================================================================
-- 006 — Clinic logo (optional). Shown instead of the PetCare logo in the staff app and in the
-- owner portal while that clinic is selected. Kept out of the clinics row so SELECT * stays small.
-- Idempotent: safe to run again.
-- =====================================================================
CREATE TABLE IF NOT EXISTS clinic_logos (
  clinic_id  INT PRIMARY KEY DEFAULT app_clinic_id() REFERENCES clinics(clinic_id) ON DELETE CASCADE,
  mime       VARCHAR(40) NOT NULL,           -- image/webp after processing
  data       BYTEA NOT NULL,                 -- ≤ 512×512, metadata stripped
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE clinic_logos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON clinic_logos;
CREATE POLICY tenant_isolation ON clinic_logos USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());
GRANT SELECT, INSERT, UPDATE, DELETE ON clinic_logos TO petcare_tenant;
