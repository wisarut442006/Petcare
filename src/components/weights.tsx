"use client";
import { useEffect, useMemo, useRef, useState } from "react";
import { api, bkkDate, fmtDate, useApi } from "@/lib/client";
import { Icon } from "./icons";
import { Button, cx, Empty, ErrorBox, Field, Input, Loading, Modal, useToast } from "./ui";

export type WeightPoint = {
  id: string;
  weight_kg: number;
  date: string;
  source: "clinic" | "owner";
  note: string | null;
  weight_id: number | null;
  mine: boolean;
  /** combined view (pet-owner portal): where the point is from — a clinic's name or "ที่บ้าน" — and its record */
  place?: string;
  pet_key?: string;
};

/** colours of the clinics in a combined chart (home weights are hollow dots) */
const PLACE_COLORS = ["#0d9488", "#2563eb", "#7c3aed", "#d97706", "#e11d48", "#0891b2"];
function placeColors(points: WeightPoint[]) {
  const m = new Map<string, string>();
  for (const p of points) if (p.source === "clinic" && p.place && !m.has(p.place)) m.set(p.place, PLACE_COLORS[m.size % PLACE_COLORS.length]);
  return m;
}

const RANGES = [
  { value: "30", label: "30 วัน", days: 30 },
  { value: "180", label: "6 เดือน", days: 180 },
  { value: "365", label: "1 ปี", days: 365 },
  { value: "all", label: "ทั้งหมด", days: null },
] as const;

const kg = (n: number) => n.toFixed(2);
const signed = (n: number) => (Math.abs(n) < 0.005 ? "±0.00" : `${n > 0 ? "+" : "−"}${kg(Math.abs(n))}`);
const dayMs = (d: string) => Date.parse(`${d}T00:00:00Z`);

/**
 * Weight history of a pet: summary tiles, trend chart and list. Clinic weights come from visits;
 * `canAdd` (pet owner) lets the owner record weights weighed at home and delete their own.
 * `petKey` (pet-owner portal): every record linked to the animal, at every clinic and at home, in one chart.
 */
export function WeightHistoryModal({ open, pet, canAdd, petKey, onClose }: {
  open: boolean; pet: { pet_id?: number; name: string }; canAdd?: boolean; petKey?: string; onClose: () => void;
}) {
  const base = petKey ? `/portal/pets/${petKey}/weights` : `/pets/${pet.pet_id}/weights`;
  const { data, error, reload } = useApi<WeightPoint[]>(open ? base : null);
  const [range, setRange] = useState<(typeof RANGES)[number]["value"]>("all");
  const [adding, setAdding] = useState(false);
  const toast = useToast();

  const shown = useMemo(() => {
    const days = RANGES.find((r) => r.value === range)!.days;
    if (!data || days == null) return data ?? [];
    const from = bkkDate(-days);
    return data.filter((p) => p.date >= from);
  }, [data, range]);

  const colors = useMemo(() => placeColors(data ?? []), [data]);
  const last = data?.at(-1);
  const prev = data && data.length > 1 ? data[data.length - 2] : null;
  const avg = shown.length ? shown.reduce((s, p) => s + p.weight_kg, 0) / shown.length : null;

  async function remove(p: WeightPoint) {
    if (!confirm(`ลบน้ำหนัก ${kg(p.weight_kg)} kg วันที่ ${fmtDate(p.date)}?`)) return;
    try {
      await api(petKey && p.pet_key ? `/portal/pets/${p.pet_key}/weights/${p.weight_id}` : `${base}/${p.weight_id}`, { method: "DELETE" });
      reload();
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  return (
    <Modal open={open} onClose={onClose} title={`ประวัติน้ำหนัก - ${pet.name}`}>
      {error ? <ErrorBox error={error} /> : !data ? <Loading /> : (
        <div className="space-y-4">
          {canAdd && !adding && (
            <Button size="sm" icon="plus" onClick={() => setAdding(true)}>บันทึกน้ำหนัก</Button>
          )}
          {canAdd && adding && <AddWeight url={base} onCancel={() => setAdding(false)} onSaved={() => { setAdding(false); reload(); }} />}

          <div className="grid grid-cols-3 gap-2">
            <Stat label="ปัจจุบัน" value={last ? kg(last.weight_kg) : "-"} />
            <Stat label="ผลต่าง" value={last && prev ? signed(last.weight_kg - prev.weight_kg) : "-"}
              tone={last && prev && last.weight_kg - prev.weight_kg <= -0.005 ? "text-amber-700" : undefined} hint="จากครั้งก่อน" />
            <Stat label="เฉลี่ย" value={avg != null ? kg(avg) : "-"} hint={range === "all" ? "ทั้งหมด" : RANGES.find((r) => r.value === range)!.label} />
          </div>

          <section className="rounded-2xl bg-white p-3 ring-1 ring-slate-200">
            <div className="mb-2 flex flex-wrap items-center justify-between gap-2">
              <h4 className="flex items-center gap-1.5 text-sm font-semibold text-slate-800"><Icon name="chart" size={16} /> แนวโน้มน้ำหนัก</h4>
              <div className="inline-flex rounded-lg bg-slate-100 p-0.5">
                {RANGES.map((r) => (
                  <button key={r.value} onClick={() => setRange(r.value)}
                    className={cx("rounded-md px-2.5 py-1 text-xs font-medium", range === r.value ? "bg-white text-teal-700 shadow-sm" : "text-slate-600 hover:text-slate-900")}>
                    {r.label}
                  </button>
                ))}
              </div>
            </div>
            {shown.length ? <WeightChart points={shown} colors={colors} /> : <Empty text="ไม่มีข้อมูลน้ำหนักในช่วงนี้" />}
            {(colors.size > 1 || shown.some((p) => p.source === "owner")) && (
              <p className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-slate-500">
                {colors.size > 1
                  ? [...colors].map(([place, c]) => (
                      <span key={place} className="flex items-center gap-1.5"><span className="size-2.5 rounded-full" style={{ background: c }} /> {place}</span>
                    ))
                  : <span className="flex items-center gap-1.5"><span className="size-2.5 rounded-full bg-teal-600" /> คลินิกชั่ง</span>}
                <span className="flex items-center gap-1.5"><span className="size-2.5 rounded-full border-2 border-teal-600 bg-white" /> ชั่งเองที่บ้าน</span>
              </p>
            )}
          </section>

          <section>
            <h4 className="mb-2 flex items-center gap-1.5 text-sm font-semibold text-slate-800"><Icon name="scale" size={16} /> ประวัติย้อนหลัง</h4>
            {!data.length ? <Empty text="ยังไม่มีบันทึกน้ำหนัก" /> : (
              <ul className="space-y-2">
                {[...data].reverse().map((p, i, arr) => {
                  const before = arr[i + 1];
                  return (
                    <li key={p.id} className="flex items-start justify-between gap-3 rounded-xl bg-slate-50 px-4 py-3 ring-1 ring-slate-200">
                      <div className="min-w-0">
                        <p className="text-base font-semibold text-slate-900">{kg(p.weight_kg)} kg</p>
                        <p className="text-xs text-slate-500">
                          {p.source === "clinic" ? (p.place ? `บันทึกจาก ${p.place}` : "บันทึกจากคลินิก") : "ชั่งเองที่บ้าน"}{p.note ? ` (${p.note})` : ""}
                        </p>
                      </div>
                      <div className="flex shrink-0 flex-col items-end gap-1">
                        <span className="text-xs text-slate-500">{fmtDate(p.date)}</span>
                        <div className="flex items-center gap-1">
                          {before && <span className="rounded-full bg-white px-2 py-0.5 text-xs font-semibold text-slate-700 ring-1 ring-slate-200">{signed(p.weight_kg - before.weight_kg)} kg</span>}
                          {canAdd && p.mine && p.weight_id && (
                            <button onClick={() => remove(p)} className="rounded p-1 text-slate-400 hover:bg-rose-50 hover:text-rose-600" aria-label="ลบ">
                              <Icon name="trash" size={14} />
                            </button>
                          )}
                        </div>
                      </div>
                    </li>
                  );
                })}
              </ul>
            )}
            {canAdd && <p className="mt-3 text-xs text-slate-500">น้ำหนักที่ชั่งเองใช้ดูแนวโน้มเท่านั้น คลินิกจะใช้น้ำหนักที่ชั่งที่คลินิกในการคำนวณยา</p>}
          </section>
        </div>
      )}
    </Modal>
  );
}

function Stat({ label, value, hint, tone }: { label: string; value: string; hint?: string; tone?: string }) {
  return (
    <div className="rounded-xl bg-slate-50 px-3 py-2.5 ring-1 ring-slate-200">
      <p className="text-xs text-slate-500">{label}</p>
      <p className={cx("text-lg font-bold text-slate-900", tone)}>{value}{value !== "-" && <span className="ml-1 text-xs font-normal text-slate-500">kg</span>}</p>
      {hint && <p className="text-[11px] text-slate-400">{hint}</p>}
    </div>
  );
}

function AddWeight({ url, onCancel, onSaved }: { url: string; onCancel: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [f, setF] = useState({ weight_kg: "", measured_on: bkkDate(), note: "" });
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  async function save() {
    setBusy(true);
    setErr(null);
    try {
      await api(url, { body: { weight_kg: Number(f.weight_kg), measured_on: f.measured_on, note: f.note } });
      toast("บันทึกน้ำหนักแล้ว");
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <div className="space-y-3 rounded-xl bg-teal-50/60 p-3 ring-1 ring-teal-200">
      <ErrorBox error={err} />
      <div className="grid grid-cols-2 gap-3">
        <Field label="น้ำหนัก (กก.)"><Input type="number" inputMode="decimal" step="0.01" min={0} autoFocus value={f.weight_kg} onChange={(e) => setF({ ...f, weight_kg: e.target.value })} /></Field>
        <Field label="วันที่ชั่ง"><Input type="date" max={bkkDate()} value={f.measured_on} onChange={(e) => setF({ ...f, measured_on: e.target.value })} /></Field>
        <Field label="หมายเหตุ (ถ้ามี)" className="col-span-2"><Input maxLength={200} value={f.note} onChange={(e) => setF({ ...f, note: e.target.value })} /></Field>
      </div>
      <div className="flex justify-end gap-2">
        <Button size="sm" variant="secondary" onClick={onCancel}>ยกเลิก</Button>
        <Button size="sm" loading={busy} disabled={!(Number(f.weight_kg) > 0)} onClick={save}>บันทึก</Button>
      </div>
    </div>
  );
}

/**
 * Single-series line chart over real dates; filled dot = clinic (coloured per clinic in a combined
 * chart), hollow dot = home. Hover shows the value.
 */
function WeightChart({ points, colors }: { points: WeightPoint[]; colors: Map<string, string> }) {
  const box = useRef<HTMLDivElement>(null);
  const [w, setW] = useState(480);
  const [hover, setHover] = useState<number | null>(null);
  useEffect(() => {
    const el = box.current;
    if (!el) return;
    const ro = new ResizeObserver(([e]) => setW(Math.max(240, Math.round(e.contentRect.width))));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  const H = 180, L = 40, R = 14, T = 14, B = 26;
  const xs = points.map((p) => dayMs(p.date));
  const x0 = Math.min(...xs), x1 = Math.max(...xs);
  const ys = points.map((p) => p.weight_kg);
  let y0 = Math.min(...ys), y1 = Math.max(...ys);
  const pad = Math.max((y1 - y0) * 0.2, 0.2);
  y0 = Math.max(0, y0 - pad);
  y1 = y1 + pad;
  const px = (t: number) => (x1 === x0 ? L + (w - L - R) / 2 : L + ((t - x0) / (x1 - x0)) * (w - L - R));
  const py = (v: number) => T + (1 - (v - y0) / (y1 - y0)) * (H - T - B);
  const pts = points.map((p, i) => ({ x: px(xs[i]), y: py(p.weight_kg), p }));
  const ticks = [y0 + (y1 - y0) * 0.15, (y0 + y1) / 2, y1 - (y1 - y0) * 0.15];

  function onMove(e: React.PointerEvent<SVGSVGElement>) {
    const r = e.currentTarget.getBoundingClientRect();
    const mx = e.clientX - r.left;
    let best = 0;
    pts.forEach((q, i) => { if (Math.abs(q.x - mx) < Math.abs(pts[best].x - mx)) best = i; });
    setHover(best);
  }
  const h = hover != null ? pts[hover] : null;

  return (
    <div ref={box} className="relative">
      <svg width={w} height={H} className="block touch-none select-none" onPointerMove={onMove} onPointerDown={onMove} onPointerLeave={() => setHover(null)}
        role="img" aria-label={`กราฟน้ำหนัก ${points.length} จุด ตั้งแต่ ${fmtDate(points[0].date)} ถึง ${fmtDate(points.at(-1)!.date)}`}>
        {ticks.map((v) => (
          <g key={v}>
            <line x1={L} x2={w - R} y1={py(v)} y2={py(v)} stroke="#e2e8f0" strokeDasharray="3 4" />
            <text x={L - 6} y={py(v) + 4} textAnchor="end" className="fill-slate-400 text-[10px]">{v.toFixed(1)}</text>
          </g>
        ))}
        <path d={smooth(pts)} fill="none" stroke="#0d9488" strokeWidth={2} strokeLinejoin="round" strokeLinecap="round" />
        {h && <line x1={h.x} x2={h.x} y1={T} y2={H - B} stroke="#94a3b8" strokeWidth={1} />}
        {pts.map((q, i) => {
          const c = (q.p.place && colors.get(q.p.place)) || "#0d9488";
          return (
            <circle key={q.p.id} cx={q.x} cy={q.y} r={hover === i ? 5.5 : 4}
              fill={q.p.source === "owner" ? "#fff" : c} stroke={q.p.source === "owner" ? "#0d9488" : "#fff"} strokeWidth={2} />
          );
        })}
        <text x={pts[0].x} y={H - 6} textAnchor={pts.length > 1 ? "start" : "middle"} className="fill-slate-500 text-[11px]">{fmtDate(points[0].date)}</text>
        {pts.length > 1 && points.at(-1)!.date !== points[0].date && (
          <text x={pts.at(-1)!.x} y={H - 6} textAnchor="end" className="fill-slate-500 text-[11px]">{fmtDate(points.at(-1)!.date)}</text>
        )}
      </svg>
      {h && (
        <div className="pointer-events-none absolute z-10 -translate-x-1/2 rounded-lg bg-slate-900 px-2.5 py-1.5 text-xs text-white shadow-lg"
          style={{ left: Math.min(Math.max(h.x, 70), w - 70), top: Math.max(0, h.y - 52) }}>
          <p className="font-semibold">{kg(h.p.weight_kg)} kg</p>
          <p className="text-slate-300">{fmtDate(h.p.date)} · {h.p.source === "clinic" ? h.p.place ?? "คลินิก" : "ชั่งเอง"}</p>
        </div>
      )}
    </div>
  );
}

/** Monotone cubic path through the points (no overshoot between weighings). */
function smooth(p: { x: number; y: number }[]) {
  if (p.length < 2) return "";
  const n = p.length;
  const dx = p.slice(1).map((q, i) => q.x - p[i].x);
  const s = p.slice(1).map((q, i) => (dx[i] ? (q.y - p[i].y) / dx[i] : 0));
  const m = p.map((_, i) => (i === 0 ? s[0] : i === n - 1 ? s[n - 2] : s[i - 1] * s[i] <= 0 ? 0 : (s[i - 1] + s[i]) / 2));
  for (let i = 0; i < n - 1; i++) {
    if (!s[i]) { m[i] = 0; m[i + 1] = 0; continue; }
    const a = m[i] / s[i], b = m[i + 1] / s[i], t = a * a + b * b;
    if (t > 9) { const k = 3 / Math.sqrt(t); m[i] = k * a * s[i]; m[i + 1] = k * b * s[i]; }
  }
  let d = `M${p[0].x},${p[0].y}`;
  for (let i = 0; i < n - 1; i++) {
    const h = dx[i] / 3;
    d += ` C${p[i].x + h},${p[i].y + m[i] * h} ${p[i + 1].x - h},${p[i + 1].y - m[i + 1] * h} ${p[i + 1].x},${p[i + 1].y}`;
  }
  return d;
}
