import { route } from "@/lib/api";
import { query, queryOne, runAsClinic } from "@/lib/db";
import { ownerLinks } from "@/lib/services/session";

// GET /api/portal — Pet Owner Portal across EVERY clinic the account is linked to: pets and bills
// (each row carries clinic_id + clinic_name), plus the linked clinics with the owner's HN at each.
// Each clinic is read inside its own context (RLS) through that clinic's owners record.
// Not linked yet → clinics: [], owner: null and no data.
export const GET = route(
  ["OWNER"],
  async ({ user }) => {
    const links = await ownerLinks(user.userId);
    const perClinic = await Promise.all(
      links.map((link) =>
        runAsClinic(link.clinic_id, async () => {
          const [owner, pets, invoices] = await Promise.all([
            queryOne(`SELECT owner_id, hn, full_name, phone, email, address FROM owners WHERE owner_id = $1`, [link.owner_id]),
            query(
              `SELECT p.*, date_part('year', age(p.birth_date))::int AS age_years,
                      (SELECT floor(extract(epoch FROM ph.updated_at) * 1000)::bigint FROM pet_photos ph WHERE ph.pet_id = p.pet_id) AS photo_version,
                      (SELECT max(visit_date) FROM visits v WHERE v.pet_id = p.pet_id AND v.status <> 'CANCELLED') AS last_visit,
                      (SELECT min(next_due_date) FROM vaccinations va WHERE va.pet_id = p.pet_id AND va.next_due_date IS NOT NULL
                          AND NOT EXISTS (SELECT 1 FROM vaccinations v2 WHERE v2.pet_id = va.pet_id AND v2.vaccine_name = va.vaccine_name
                                          AND v2.vaccinated_at > va.vaccinated_at)) AS next_vaccine_due
                 FROM pets p WHERE p.owner_id = $1 ORDER BY p.pet_id`,
              [link.owner_id],
            ),
            query(
              `SELECT invoice_id, invoice_no, status, total, paid_at, created_at FROM invoices
                WHERE owner_id = $1 AND status <> 'void' ORDER BY created_at DESC LIMIT 50`,
              [link.owner_id],
            ),
          ]);
          const tag = { clinic_id: link.clinic_id, clinic_name: link.clinic_name };
          return { link, owner, pets: pets.map((p) => ({ ...p, ...tag })), invoices: invoices.map((i) => ({ ...i, ...tag })) };
        }),
      ),
    );
    const first = perClinic[0]?.owner ?? null;
    return {
      clinics: links.map((l) => ({ clinic_id: l.clinic_id, clinic_name: l.clinic_name, province: l.province, hn: l.hn })),
      // the owner's details (from the most recently linked clinic); null = not linked to any clinic
      owner: first,
      pets: perClinic.flatMap((c) => c.pets),
      invoices: perClinic.flatMap((c) => c.invoices).sort((a: any, b: any) => +new Date(b.created_at) - +new Date(a.created_at)),
    };
  },
  { noClinic: true },
);
