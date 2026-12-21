-- =====================================================================
-- 018 — An owner-recorded appointment can name a clinic that IS in the system
-- Idempotent: safe to run again.
--
-- When the clinic name the owner types matches a clinic in the system, the appointment keeps that
-- clinic's id (and, when the owner's pet has a record at that clinic, that record's pet_key).
-- Still owner-only: the row stays in external_appointments (no grant to petcare_tenant, RLS on with
-- no policy, 013), nothing is written to the clinic's own tables and the clinic is never told.
-- =====================================================================

ALTER TABLE external_appointments ADD COLUMN IF NOT EXISTS clinic_id INT REFERENCES clinics(clinic_id) ON DELETE SET NULL;
