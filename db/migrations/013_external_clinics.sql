-- =====================================================================
-- 013 — Owner app: appointments and vaccines at clinics OUTSIDE the system
-- Idempotent: safe to run again.
--
-- The owner records these themselves (typed in, or read from a photo of the appointment slip).
-- They belong to the owner's app account (users.user_id), never to a clinic:
--   * no clinic_id, no link to pets / appointments / vaccinations of any clinic
--   * the clinic role (petcare_tenant) has no access at all, and RLS is on with no policy, so even a
--     grant added by mistake later returns no rows. Only owner-account code (run outside the clinic
--     context, filtered by user_id) reads them.
-- =====================================================================

-- a photo of an appointment slip (one photo may hold several slips → several appointments)
CREATE TABLE IF NOT EXISTS external_slips (
  slip_id    SERIAL PRIMARY KEY,
  user_id    INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  mime       VARCHAR(40) NOT NULL,
  data       BYTEA NOT NULL,                       -- re-encoded, metadata stripped
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ext_slips_user ON external_slips(user_id);

CREATE TABLE IF NOT EXISTS external_appointments (
  ext_appt_id       SERIAL PRIMARY KEY,
  user_id           INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  clinic_name       VARCHAR(150) NOT NULL CHECK (btrim(clinic_name) <> ''),
  clinic_phone      VARCHAR(30),
  clinic_hn         VARCHAR(50),                   -- the pet's HN at that clinic (as on the slip)
  pet_name          VARCHAR(100) NOT NULL CHECK (btrim(pet_name) <> ''),
  species           VARCHAR(10) CHECK (species IN ('dog','cat','rabbit','bird','other')),
  appointment_date  DATE NOT NULL,
  appointment_time  TIME,                          -- slips often have no time
  type              VARCHAR(20) NOT NULL CHECK (type IN ('checkup','vaccine','followup','surgery','grooming')),
  vaccines          TEXT[] NOT NULL DEFAULT '{}',  -- optional detail when type = vaccine
  note              TEXT,
  status            VARCHAR(12) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','done','missed','cancelled')),
  slip_id           INT REFERENCES external_slips(slip_id) ON DELETE SET NULL,
  reminded_at       TIMESTAMPTZ,                   -- reminder before the appointment sent
  followup_asked_at TIMESTAMPTZ,                   -- "did you go?" asked after the date
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ext_appt_user ON external_appointments(user_id, appointment_date);
CREATE INDEX IF NOT EXISTS idx_ext_appt_due ON external_appointments(appointment_date) WHERE status = 'scheduled';

CREATE TABLE IF NOT EXISTS external_vaccinations (
  ext_vacc_id   SERIAL PRIMARY KEY,
  user_id       INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  ext_appt_id   INT REFERENCES external_appointments(ext_appt_id) ON DELETE SET NULL,
  clinic_name   VARCHAR(150) NOT NULL CHECK (btrim(clinic_name) <> ''),
  pet_name      VARCHAR(100) NOT NULL CHECK (btrim(pet_name) <> ''),
  species       VARCHAR(10) CHECK (species IN ('dog','cat','rabbit','bird','other')),
  vaccine_name  VARCHAR(150) NOT NULL CHECK (btrim(vaccine_name) <> ''),
  vaccinated_at DATE NOT NULL,
  next_due_date DATE,
  note          TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (next_due_date IS NULL OR next_due_date > vaccinated_at)
);
CREATE INDEX IF NOT EXISTS idx_ext_vacc_user ON external_vaccinations(user_id, vaccinated_at);

-- closed to clinics: no grant (002's default privileges gave one) and RLS with no policy
DO $$
DECLARE t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['external_slips', 'external_appointments', 'external_vaccinations'] LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
      EXECUTE format('REVOKE ALL ON %I FROM petcare_tenant', t);
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
    REVOKE ALL ON SEQUENCE external_slips_slip_id_seq, external_appointments_ext_appt_id_seq, external_vaccinations_ext_vacc_id_seq FROM petcare_tenant;
  END IF;
END $$;
