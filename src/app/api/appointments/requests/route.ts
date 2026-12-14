import { route } from "@/lib/api";
import { query } from "@/lib/db";

// GET /api/appointments/requests — staff: appointment requests waiting for the clinic (status pending), any
// date, oldest request first. Each carries clash hints for the requested slot:
//   doctor_busy = the chosen doctor already has another active appointment overlapping it
//   overlapping = number of other active appointments (any doctor) overlapping it
//   expired     = the requested time has already passed
export const GET = route(["RECEPTIONIST", "VET", "NURSE", "MANAGER"], async () =>
  query(
    `SELECT a.*, p.name AS pet_name, p.species, p.breed, o.owner_id, o.hn, o.full_name AS owner_name, o.phone AS owner_phone,
            u.full_name AS doctor_name, a.appointment_at < now() AS expired,
            EXISTS (SELECT 1 FROM appointments b
                     WHERE a.doctor_id IS NOT NULL AND b.doctor_id = a.doctor_id AND b.appointment_id <> a.appointment_id
                       AND b.status IN ('confirmed','checked_in')
                       AND tstzrange(b.appointment_at, b.appointment_at + make_interval(mins => b.duration_min))
                           && tstzrange(a.appointment_at, a.appointment_at + make_interval(mins => a.duration_min))) AS doctor_busy,
            (SELECT count(*)::int FROM appointments b
              WHERE b.appointment_id <> a.appointment_id AND b.status IN ('pending','confirmed','checked_in')
                AND tstzrange(b.appointment_at, b.appointment_at + make_interval(mins => b.duration_min))
                    && tstzrange(a.appointment_at, a.appointment_at + make_interval(mins => a.duration_min))) AS overlapping
       FROM appointments a
       JOIN pets p ON p.pet_id = a.pet_id
       JOIN owners o ON o.owner_id = p.owner_id
       LEFT JOIN users u ON u.user_id = a.doctor_id
      WHERE a.status = 'pending'
      ORDER BY a.created_at, a.appointment_id`,
  ),
);
