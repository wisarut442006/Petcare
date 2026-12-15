-- Demo vaccine programmes per species (used by db:reset; safe to re-run).
-- EXAMPLE values for the demo only — every clinic must set its own programme from current guidelines.
INSERT INTO vaccine_protocols (clinic_id, medicine_id, species, min_age_weeks, primary_doses, primary_interval_days, booster_interval_days, note)
SELECT m.clinic_id, m.medicine_id, d.species, d.age, d.doses, d.gap, d.booster, d.note
  FROM (VALUES
    ('VAC-DHPPL', 'dog', 6,  3, 21,   365, 'เริ่ม 6–8 สัปดาห์ ห่างกัน 3–4 สัปดาห์'),
    ('VAC-RAB',   'dog', 12, 2, 28,   365, 'เข็มกระตุ้นทุกปี'),
    ('VAC-RAB',   'cat', 12, 2, 28,   365, 'เข็มกระตุ้นทุกปี'),
    ('VAC-FVRCP', 'cat', 8,  3, 21,   365, 'เริ่ม 8 สัปดาห์ ห่างกัน 3–4 สัปดาห์')
  ) AS d(code, species, age, doses, gap, booster, note)
  JOIN medicines m ON m.code = d.code
ON CONFLICT (clinic_id, medicine_id, species) DO UPDATE SET min_age_weeks = EXCLUDED.min_age_weeks, primary_doses = EXCLUDED.primary_doses,
  primary_interval_days = EXCLUDED.primary_interval_days, booster_interval_days = EXCLUDED.booster_interval_days, note = EXCLUDED.note;
