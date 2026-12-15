import { badRequest, body, notFound, oneOf, optStr, reqInt, route } from "@/lib/api";
import { withTransaction } from "@/lib/db";
import { PRESET_SPECIES } from "@/lib/medical";

const intOrNull = (v: unknown, field: string, min: number, max: number) => {
  if (v == null || v === "") return null;
  const n = reqInt(v, field, min);
  if (n > max) throw badRequest(`${field} ต้องไม่เกิน ${max}`);
  return n;
};

/**
 * PUT /api/medicines/:id/protocols — vet / manager: replace the vaccine's programme per species.
 * body: { protocols: [{ species, min_age_weeks?, primary_doses, primary_interval_days?, booster_interval_days?, note? }] }
 * A species left out has no programme (the OPD then leaves the next due date to the vet).
 */
export const PUT = route<{ id: string }>(["VET", "MANAGER"], async ({ req, params, user }) => {
  const id = reqInt(params.id, "medicine_id");
  const b = await body(req);
  if (!Array.isArray(b.protocols) || b.protocols.length > PRESET_SPECIES.length) throw badRequest("protocols ต้องเป็นรายการ (สูงสุด 1 แถวต่อชนิดสัตว์)");
  const rows = (b.protocols as Record<string, unknown>[]).map((p) => {
    const species = oneOf(p.species, PRESET_SPECIES, "ชนิดสัตว์");
    const doses = intOrNull(p.primary_doses, `จำนวนเข็มชุดแรก (${species})`, 1, 6) ?? 1;
    const gap = intOrNull(p.primary_interval_days, `ระยะห่างระหว่างเข็ม (${species})`, 7, 365);
    if (doses > 1 && gap == null) throw badRequest(`กรุณาระบุระยะห่างระหว่างเข็ม (${species})`);
    return {
      species, doses, gap: doses > 1 ? gap : null,
      age: intOrNull(p.min_age_weeks, `อายุเริ่มฉีด (${species})`, 0, 520),
      booster: intOrNull(p.booster_interval_days, `ระยะเข็มกระตุ้น (${species})`, 30, 1095),
      note: optStr(p.note)?.slice(0, 200) ?? null,
    };
  });
  if (new Set(rows.map((r) => r.species)).size !== rows.length) throw badRequest("ชนิดสัตว์ซ้ำกัน");

  return withTransaction(async (c) => {
    const med = await c.query(`SELECT category FROM medicines WHERE medicine_id = $1 FOR UPDATE`, [id]);
    if (!med.rowCount) throw notFound("ไม่พบวัคซีน");
    if (med.rows[0].category !== "vaccine") throw badRequest("ตั้งโปรแกรมได้เฉพาะหมวดวัคซีน");
    await c.query(`DELETE FROM vaccine_protocols WHERE medicine_id = $1 AND NOT (species = ANY($2::text[]))`, [id, rows.map((r) => r.species)]);
    for (const r of rows)
      await c.query(
        `INSERT INTO vaccine_protocols (medicine_id, species, min_age_weeks, primary_doses, primary_interval_days, booster_interval_days, note, updated_by)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
         ON CONFLICT (clinic_id, medicine_id, species) DO UPDATE SET min_age_weeks = EXCLUDED.min_age_weeks, primary_doses = EXCLUDED.primary_doses,
           primary_interval_days = EXCLUDED.primary_interval_days, booster_interval_days = EXCLUDED.booster_interval_days,
           note = EXCLUDED.note, updated_by = EXCLUDED.updated_by, updated_at = now()`,
        [id, r.species, r.age, r.doses, r.gap, r.booster, r.note, user.userId],
      );
    return (await c.query(`SELECT species, min_age_weeks, primary_doses, primary_interval_days, booster_interval_days, note
                             FROM vaccine_protocols WHERE medicine_id = $1 ORDER BY species`, [id])).rows;
  });
});
