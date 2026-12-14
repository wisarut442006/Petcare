import "server-only";
import { forbidden, notFound } from "../api";
import { query, queryOne, runAsClinic } from "../db";
import { ownerLinks, type OwnerLink } from "./session";

// What a pet owner can see of their pets' medical records, at every clinic their account is linked
// to. Each clinic is read inside its own context (RLS) and only through that clinic's owners record.

/** The owner's link to a clinic (default: the clinic the session is looking at). */
export async function ownerLink(userId: number, clinicId: number | null): Promise<OwnerLink> {
  const links = await ownerLinks(userId);
  const link = links.find((l) => l.clinic_id === clinicId);
  if (!link) throw forbidden("บัญชีนี้ไม่ได้ผูกกับคลินิกนี้");
  return link;
}

/** Throws unless the pet belongs to the owner's record at that clinic. Runs inside the clinic. */
export async function assertOwnPet(link: OwnerLink, petId: number) {
  const pet = await runAsClinic(link.clinic_id, () => queryOne(`SELECT pet_id FROM pets WHERE pet_id = $1 AND owner_id = $2`, [petId, link.owner_id]));
  if (!pet) throw notFound("ไม่พบสัตว์เลี้ยง");
}

const FILE_COLS = `f.file_id, f.pet_id, f.visit_id, f.category, f.label, f.caption, f.taken_at, f.mime, (f.thumb_key IS NOT NULL) AS has_thumb`;

/** Images / results the clinic chose to show the owner. */
export function ownerFiles(link: OwnerLink, petId: number | null) {
  return runAsClinic(link.clinic_id, () =>
    query(
      `SELECT ${FILE_COLS} FROM medical_files f JOIN pets p ON p.pet_id = f.pet_id
        WHERE p.owner_id = $1 AND f.owner_visible AND f.deleted_at IS NULL AND ($2::int IS NULL OR f.pet_id = $2)
        ORDER BY f.taken_at DESC, f.file_id DESC`,
      [link.owner_id, petId],
    ),
  );
}

export function ownerFile(link: OwnerLink, fileId: number) {
  return runAsClinic(link.clinic_id, () =>
    queryOne<{ file_id: number; storage_key: string; thumb_key: string | null; mime: string; original_name: string | null }>(
      `SELECT f.file_id, f.storage_key, f.thumb_key, f.mime, f.original_name FROM medical_files f JOIN pets p ON p.pet_id = f.pet_id
        WHERE f.file_id = $1 AND p.owner_id = $2 AND f.owner_visible AND f.deleted_at IS NULL`,
      [fileId, link.owner_id],
    ),
  );
}

/** Every linked clinic → the owner's pets with treatment history, vaccines and shared images. */
export async function combinedRecords(userId: number) {
  const links = await ownerLinks(userId);
  return Promise.all(
    links.map((link) =>
      runAsClinic(link.clinic_id, async () => {
        const pets = await query<any>(
          `SELECT pet_id, name, species, breed, sex, neutered, birth_date, weight_kg, microchip, allergies, is_deceased
             FROM pets WHERE owner_id = $1 ORDER BY pet_id`,
          [link.owner_id],
        );
        const ids = pets.map((p) => p.pet_id);
        const [visits, vaccinations, files] = await Promise.all([
          query<any>(
            `SELECT v.pet_id, v.visit_id, v.visit_date, v.chief_complaint, d.full_name AS doctor_name,
                    t.symptoms, t.examination, t.diagnosis, t.procedures, t.plan, t.advice,
                    t.weight_kg, t.temperature_c, t.heart_rate, t.respiratory_rate,
                    COALESCE((SELECT json_agg(json_build_object('name', m.name, 'quantity', pr.quantity, 'unit', m.unit, 'dosage', pr.dosage)
                                              ORDER BY pr.prescription_id)
                                FROM prescriptions pr JOIN medicines m ON m.medicine_id = pr.medicine_id
                               WHERE pr.treatment_id = t.treatment_id), '[]') AS prescriptions
               FROM visits v JOIN treatments t ON t.visit_id = v.visit_id
               LEFT JOIN users d ON d.user_id = COALESCE(t.vet_id, v.doctor_id)
              WHERE v.pet_id = ANY($1) AND v.status <> 'CANCELLED'
              ORDER BY v.visit_date DESC, v.visit_id DESC`,
            [ids],
          ),
          query<any>(
            `SELECT pet_id, vaccine_record_id, vaccine_name, dose_no, vaccinated_at, next_due_date
               FROM vaccinations WHERE pet_id = ANY($1) ORDER BY vaccinated_at DESC`,
            [ids],
          ),
          ownerFiles(link, null),
        ]);
        return {
          clinic_id: link.clinic_id,
          clinic_name: link.clinic_name,
          province: link.province,
          hn: link.hn,
          pets: pets.map((p) => ({
            ...p,
            visits: visits.filter((v) => v.pet_id === p.pet_id),
            vaccinations: vaccinations.filter((v) => v.pet_id === p.pet_id),
            files: (files as any[]).filter((f) => f.pet_id === p.pet_id),
          })),
        };
      }),
    ),
  );
}
