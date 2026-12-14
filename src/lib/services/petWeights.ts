import "server-only";
import { query } from "../db";

export type WeightPoint = {
  id: string;
  weight_kg: number;
  date: string; // YYYY-MM-DD
  source: "clinic" | "owner";
  note: string | null;
  weight_id: number | null; // owner entries only (can be deleted)
  mine: boolean;
};

/**
 * Weight history of one pet, oldest first: the clinic's weights (triage / exam of each visit) plus the
 * weights the owner recorded at home. Runs in the current clinic context.
 */
export async function weightHistory(petId: number, userId: number): Promise<WeightPoint[]> {
  const rows = await query<{
    id: string; weight_kg: string; date: string; source: "clinic" | "owner"; note: string | null; weight_id: number | null; recorded_by: number | null; ts: string;
  }>(
    `SELECT 'v' || v.visit_id AS id, COALESCE(t.weight_kg, v.weight_kg) AS weight_kg, to_char(v.visit_date, 'YYYY-MM-DD') AS date,
            'clinic' AS source, NULL::int AS weight_id, NULL::int AS recorded_by, COALESCE(t.created_at, v.check_in_at) AS ts,
            COALESCE(
              (SELECT 'ตอนฉีด ' || string_agg(va.vaccine_name, ', ' ORDER BY va.vaccine_record_id)
                 FROM vaccinations va WHERE va.treatment_id = t.treatment_id),
              CASE WHEN t.diagnosis IS NOT NULL THEN 'ตรวจ: ' || t.diagnosis END,
              CASE WHEN v.chief_complaint IS NOT NULL THEN 'คัดกรอง: ' || v.chief_complaint END
            ) AS note
       FROM visits v LEFT JOIN treatments t ON t.visit_id = v.visit_id
      WHERE v.pet_id = $1 AND v.status <> 'CANCELLED' AND COALESCE(t.weight_kg, v.weight_kg) IS NOT NULL
     UNION ALL
     SELECT 'w' || w.weight_id, w.weight_kg, to_char(w.measured_on, 'YYYY-MM-DD'), 'owner', w.weight_id, w.recorded_by, w.created_at, w.note
       FROM pet_weights w WHERE w.pet_id = $1
     ORDER BY 3, 7`,
    [petId],
  );
  return rows.map((r) => ({
    id: r.id,
    weight_kg: Number(r.weight_kg),
    date: r.date,
    source: r.source,
    note: r.note,
    weight_id: r.weight_id,
    mine: r.recorded_by === userId,
  }));
}
