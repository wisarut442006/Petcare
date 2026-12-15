-- =====================================================================
-- 010 — Vaccine programme per species + e-mail to owners
-- Idempotent: safe to run again.
--
--  * vaccine_protocols: one row per vaccine (medicines.category = 'vaccine') × species.
--    primary_doses doses, primary_interval_days apart, then a booster every booster_interval_days
--    (NULL = no booster). The OPD reads it to fill "dose no." from the pet's history and to
--    compute the next due date; the vet can still change both.
--  * invoices.emailed_at / emailed_to: last time the receipt PDF was e-mailed to the owner.
--  * appointments.reminder_emailed_at / vaccinations.due_emailed_at are not needed: e-mail goes
--    out together with the in-app reminder, which is already sent once (reminded_at / due_reminded_at).
-- =====================================================================

CREATE TABLE IF NOT EXISTS vaccine_protocols (
  protocol_id           SERIAL PRIMARY KEY,
  clinic_id             INT NOT NULL DEFAULT app_clinic_id() REFERENCES clinics(clinic_id),
  medicine_id           INT NOT NULL REFERENCES medicines(medicine_id) ON DELETE CASCADE,
  species               VARCHAR(10) NOT NULL CHECK (species IN ('dog','cat','rabbit','bird','other')),
  min_age_weeks         INT CHECK (min_age_weeks BETWEEN 0 AND 520),           -- earliest age for dose 1
  primary_doses         INT NOT NULL DEFAULT 1 CHECK (primary_doses BETWEEN 1 AND 6),
  primary_interval_days INT CHECK (primary_interval_days BETWEEN 7 AND 365),   -- between primary doses
  booster_interval_days INT CHECK (booster_interval_days BETWEEN 30 AND 1095), -- after the series; NULL = none
  note                  VARCHAR(200),
  updated_by            INT REFERENCES users(user_id),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (primary_doses = 1 OR primary_interval_days IS NOT NULL)
);

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'vaccine_protocols_one_per_species') THEN
    ALTER TABLE vaccine_protocols ADD CONSTRAINT vaccine_protocols_one_per_species UNIQUE (clinic_id, medicine_id, species);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'vaccine_protocols_medicine_id_same_clinic') THEN
    ALTER TABLE vaccine_protocols ADD CONSTRAINT vaccine_protocols_medicine_id_same_clinic
      FOREIGN KEY (clinic_id, medicine_id) REFERENCES medicines (clinic_id, medicine_id) ON DELETE CASCADE;
  END IF;
END $$;

ALTER TABLE vaccine_protocols ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation ON vaccine_protocols;
CREATE POLICY tenant_isolation ON vaccine_protocols USING (clinic_id = app_clinic_id()) WITH CHECK (clinic_id = app_clinic_id());
GRANT SELECT, INSERT, UPDATE, DELETE ON vaccine_protocols TO petcare_tenant;
GRANT USAGE, SELECT ON SEQUENCE vaccine_protocols_protocol_id_seq TO petcare_tenant;

ALTER TABLE invoices ADD COLUMN IF NOT EXISTS emailed_at TIMESTAMPTZ;
ALTER TABLE invoices ADD COLUMN IF NOT EXISTS emailed_to VARCHAR(150);
