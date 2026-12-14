import { route } from "@/lib/api";
import { query, queryOne } from "@/lib/db";
import { ownerLinks } from "@/lib/services/session";

// GET /api/portal — Pet Owner Portal for the clinic the owner is looking at: my pets, appointments,
// vaccines, bills; plus every linked clinic (to switch). Not linked yet → clinics: [] and no data.
export const GET = route(["OWNER"], async ({ user }) => {
  const clinics = await ownerLinks(user.userId);
  if (!user.ownerId) return { clinic_id: null, clinics, owner: null, pets: [], appointments: [], vaccinations: [], invoices: [] };
  const owner = await queryOne(`SELECT owner_id, hn, full_name, phone, email, address FROM owners WHERE owner_id = $1`, [user.ownerId]);
  const [pets, appointments, vaccinations, invoices] = await Promise.all([
    query(
      `SELECT p.*, date_part('year', age(p.birth_date))::int AS age_years,
              (SELECT floor(extract(epoch FROM ph.updated_at) * 1000)::bigint FROM pet_photos ph WHERE ph.pet_id = p.pet_id) AS photo_version,
              (SELECT max(visit_date) FROM visits v WHERE v.pet_id = p.pet_id AND v.status <> 'CANCELLED') AS last_visit,
              (SELECT min(next_due_date) FROM vaccinations va WHERE va.pet_id = p.pet_id AND va.next_due_date IS NOT NULL
                  AND NOT EXISTS (SELECT 1 FROM vaccinations v2 WHERE v2.pet_id = va.pet_id AND v2.vaccine_name = va.vaccine_name
                                  AND v2.vaccinated_at > va.vaccinated_at)) AS next_vaccine_due
         FROM pets p WHERE p.owner_id = $1 ORDER BY p.pet_id`,
      [user.ownerId],
    ),
    query(
      `SELECT a.*, p.name AS pet_name, u.full_name AS doctor_name
         FROM appointments a JOIN pets p ON p.pet_id = a.pet_id LEFT JOIN users u ON u.user_id = a.doctor_id
        WHERE p.owner_id = $1 AND a.appointment_at >= now() - interval '30 days'
        ORDER BY a.appointment_at`,
      [user.ownerId],
    ),
    query(
      `SELECT va.*, p.name AS pet_name FROM vaccinations va JOIN pets p ON p.pet_id = va.pet_id
        WHERE p.owner_id = $1 ORDER BY va.vaccinated_at DESC`,
      [user.ownerId],
    ),
    query(
      `SELECT invoice_id, invoice_no, status, total, paid_at, created_at FROM invoices
        WHERE owner_id = $1 AND status <> 'void' ORDER BY created_at DESC LIMIT 20`,
      [user.ownerId],
    ),
  ]);
  return { clinic_id: user.clinicId, clinics, owner, pets, appointments, vaccinations, invoices };
}, { noClinic: true });
