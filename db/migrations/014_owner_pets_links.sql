-- =====================================================================
-- 014 — Owner app: pets the owner adds themselves, and "the same pet" links across records
-- Idempotent: safe to run again.
--
-- A pet owner sees one animal that may have several records: one per clinic in the system (pets,
-- each clinic's own row) plus, now, one they added themselves at home (home_pets). The owner links
-- the records that are the same animal, so the app can show them together (one weight chart, one
-- history). Records are named by a "pet key":  p<pets.pet_id>  or  h<home_pets.home_pet_id>.
--
-- Everything here belongs to the owner's app account (users.user_id), never to a clinic:
--   * no clinic_id; the clinic role (petcare_tenant) has no access, and RLS is on with no policy
--   * a clinic never learns that its pet is linked to another clinic's or to a home record
-- Same rules as the outside-clinic tables of 013.
-- =====================================================================

CREATE TABLE IF NOT EXISTS home_pets (
  home_pet_id SERIAL PRIMARY KEY,
  user_id     INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  name        VARCHAR(100) NOT NULL CHECK (btrim(name) <> ''),
  species     VARCHAR(10) NOT NULL CHECK (species IN ('dog','cat','rabbit','bird','other')),
  breed       VARCHAR(100),
  sex         VARCHAR(10) NOT NULL DEFAULT 'unknown' CHECK (sex IN ('male','female','unknown')),
  neutered    BOOLEAN NOT NULL DEFAULT false,
  birth_date  DATE,
  color       VARCHAR(100),
  note        TEXT,
  is_deceased BOOLEAN NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_home_pets_user ON home_pets(user_id);

-- weights the owner weighs at home, for a home record (clinic records keep theirs in pet_weights, 009)
CREATE TABLE IF NOT EXISTS home_pet_weights (
  weight_id   SERIAL PRIMARY KEY,
  home_pet_id INT NOT NULL REFERENCES home_pets(home_pet_id) ON DELETE CASCADE,
  weight_kg   NUMERIC(6,2) NOT NULL CHECK (weight_kg > 0 AND weight_kg < 1000),
  measured_on DATE NOT NULL,
  note        VARCHAR(200),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_home_pet_weights_pet ON home_pet_weights(home_pet_id, measured_on);

-- "these two records are the same animal". Groups are the connected sets of these edges.
-- via: owner = linked by hand · match = owner said yes to a suggestion · referral = history moved
-- with a referral the receiving clinic accepted
CREATE TABLE IF NOT EXISTS pet_links (
  user_id    INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  key_a      VARCHAR(20) NOT NULL CHECK (key_a ~ '^[ph][0-9]+$'),
  key_b      VARCHAR(20) NOT NULL CHECK (key_b ~ '^[ph][0-9]+$'),
  via        VARCHAR(10) NOT NULL CHECK (via IN ('owner','match','referral')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, key_a, key_b),
  CHECK (key_a < key_b)
);

-- "not the same animal": a name match the owner turned down is not suggested again
CREATE TABLE IF NOT EXISTS pet_match_dismissals (
  user_id    INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  key_a      VARCHAR(20) NOT NULL CHECK (key_a ~ '^[ph][0-9]+$'),
  key_b      VARCHAR(20) NOT NULL CHECK (key_b ~ '^[ph][0-9]+$'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, key_a, key_b),
  CHECK (key_a < key_b)
);

-- outside-clinic appointments / vaccines may name which of the owner's pets they are about
ALTER TABLE external_appointments ADD COLUMN IF NOT EXISTS pet_key VARCHAR(20) CHECK (pet_key ~ '^[ph][0-9]+$');
ALTER TABLE external_vaccinations ADD COLUMN IF NOT EXISTS pet_key VARCHAR(20) CHECK (pet_key ~ '^[ph][0-9]+$');

-- referrals accepted before this migration: the source and the receiving record are the same animal
-- when both belong to the same owner account
INSERT INTO pet_links (user_id, key_a, key_b, via)
SELECT DISTINCT os.user_id, least('p' || r.source_pet_id, 'p' || r.target_pet_id), greatest('p' || r.source_pet_id, 'p' || r.target_pet_id), 'referral'
  FROM referrals r
  JOIN pets ps ON ps.pet_id = r.source_pet_id JOIN owners os ON os.owner_id = ps.owner_id
  JOIN pets pt ON pt.pet_id = r.target_pet_id JOIN owners ot ON ot.owner_id = pt.owner_id
 WHERE r.status = 'accepted' AND os.user_id IS NOT NULL AND os.user_id = ot.user_id
ON CONFLICT DO NOTHING;

-- closed to clinics: no grant (002's default privileges gave one) and RLS with no policy
DO $$
DECLARE t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['home_pets', 'home_pet_weights', 'pet_links', 'pet_match_dismissals'] LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', t);
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
      EXECUTE format('REVOKE ALL ON %I FROM petcare_tenant', t);
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'petcare_tenant') THEN
    REVOKE ALL ON SEQUENCE home_pets_home_pet_id_seq, home_pet_weights_weight_id_seq FROM petcare_tenant;
  END IF;
END $$;
