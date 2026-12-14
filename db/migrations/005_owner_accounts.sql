-- =====================================================================
-- 005 — Pet-owner accounts are not tied to one clinic
-- Idempotent: safe to run again.
--
--  * an OWNER account (users row with only the OWNER role) has users.clinic_id = NULL
--  * it is linked to each clinic through that clinic's own owners record (owners.user_id);
--    one account can be linked to many clinics, at most one owners record per clinic
--  * linking is confirmed at the clinic counter (staff) or automatic when the clinic already
--    recorded the same, OTP-verified e-mail
--  * each clinic keeps its own pet record and history (RLS unchanged); the same animal at two
--    clinics is two pets rows, to be tied by pets.global_patient_id (referral, Phase 3)
--  * users.portal_clinic_id = the clinic the owner last looked at in the portal
-- =====================================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS portal_clinic_id INT REFERENCES clinics(clinic_id);

-- the account may live outside the clinic now
ALTER TABLE owners DROP CONSTRAINT IF EXISTS owners_user_id_same_clinic;

-- one owners record per clinic per account (was: one per account overall)
ALTER TABLE owners DROP CONSTRAINT IF EXISTS owners_user_id_key;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'owners_clinic_user_key') THEN
    ALTER TABLE owners ADD CONSTRAINT owners_clinic_user_key UNIQUE (clinic_id, user_id);
  END IF;
END $$;
CREATE INDEX IF NOT EXISTS idx_owners_user ON owners(user_id) WHERE user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_owners_email ON owners(lower(email)) WHERE email IS NOT NULL;

-- existing owner-only accounts leave their clinic (remembered as the portal's current clinic)
UPDATE users u SET portal_clinic_id = u.clinic_id, clinic_id = NULL
 WHERE u.clinic_id IS NOT NULL
   AND EXISTS (SELECT 1 FROM user_roles ur JOIN roles r ON r.role_id = ur.role_id WHERE ur.user_id = u.user_id AND r.code = 'OWNER')
   AND NOT EXISTS (SELECT 1 FROM user_roles ur JOIN roles r ON r.role_id = ur.role_id WHERE ur.user_id = u.user_id AND r.code <> 'OWNER');
