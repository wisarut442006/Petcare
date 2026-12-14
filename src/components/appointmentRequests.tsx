"use client";
import { useEffect, useRef, useState } from "react";
import { api, APPT_TYPE, bkkDate, fmtDateTime, SPECIES_EMOJI, toBkkDay, toBkkTime } from "@/lib/client";
import { Icon } from "./icons";
import { Badge, Button, cx, Field, Input, Select, Textarea, useToast } from "./ui";

/**
 * Right-hand panel: appointment requests from owners (status pending). Staff confirm as asked,
 * change time / doctor / service and confirm at once, or decline with a reason. The owner is notified.
 */
export function AppointmentRequestsPanel({ open, requests, doctors, focusId, onClose, onChanged }: {
  open: boolean;
  requests: any[] | null;
  doctors: any[];
  focusId: number | null;
  onClose: () => void;
  onChanged: () => void;
}) {
  useEffect(() => {
    if (!open) return;
    const h = (e: KeyboardEvent) => e.key === "Escape" && onClose();
    window.addEventListener("keydown", h);
    return () => window.removeEventListener("keydown", h);
  }, [open, onClose]);
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-slate-900/30" onMouseDown={onClose}>
      <aside role="dialog" aria-modal aria-label="คำขอนัดหมาย" className="flex h-full w-full max-w-xl flex-col bg-slate-50 shadow-2xl" onMouseDown={(e) => e.stopPropagation()}>
        <header className="flex items-center justify-between border-b border-slate-200 bg-white px-5 py-4">
          <div>
            <h3 className="text-lg font-semibold text-slate-900">คำขอนัดหมาย</h3>
            <p className="text-xs text-slate-500">จากเจ้าของสัตว์เลี้ยง · เรียงตามเวลาที่ขอเข้ามา · เจ้าของจะได้รับแจ้งทุกครั้ง</p>
          </div>
          <button onClick={onClose} className="rounded-md p-1 text-slate-400 hover:bg-slate-100 hover:text-slate-600" aria-label="ปิด"><Icon name="x" /></button>
        </header>
        <div className="flex-1 space-y-3 overflow-y-auto p-4">
          {!requests ? <p className="py-10 text-center text-sm text-slate-400">กำลังโหลด…</p> : !requests.length ? (
            <div className="flex flex-col items-center gap-2 py-16 text-slate-400">
              <Icon name="check" size={32} />
              <p className="text-sm">ไม่มีคำขอที่รอยืนยัน</p>
            </div>
          ) : requests.map((r) => <RequestCard key={r.appointment_id} r={r} doctors={doctors} focus={r.appointment_id === focusId} onChanged={onChanged} />)}
        </div>
      </aside>
    </div>
  );
}

function RequestCard({ r, doctors, focus, onChanged }: { r: any; doctors: any[]; focus: boolean; onChanged: () => void }) {
  const toast = useToast();
  const ref = useRef<HTMLDivElement>(null);
  const [mode, setMode] = useState<"view" | "edit" | "reject">(r.expired ? "edit" : "view");
  const [busy, setBusy] = useState(false);
  const [f, setF] = useState({
    date: r.expired ? bkkDate(1) : toBkkDay(r.appointment_at),
    time: toBkkTime(r.appointment_at),
    doctor_id: r.doctor_id ? String(r.doctor_id) : "",
    duration_min: String(r.duration_min ?? 30),
    type: r.type,
  });
  const [reason, setReason] = useState("");
  useEffect(() => {
    if (focus) ref.current?.scrollIntoView({ block: "center", behavior: "smooth" });
  }, [focus]);

  async function send(payload: Record<string, unknown>, done: string) {
    setBusy(true);
    try {
      await api(`/appointments/${r.appointment_id}/review`, { body: payload });
      toast(done);
      onChanged();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  const changed = mode === "edit" && (`${f.date}T${f.time}` !== `${toBkkDay(r.appointment_at)}T${toBkkTime(r.appointment_at)}`);

  return (
    <div ref={ref} className={cx("rounded-xl bg-white p-4 shadow-sm ring-1", focus ? "ring-2 ring-teal-500" : "ring-slate-200")}>
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="font-semibold text-slate-900">{SPECIES_EMOJI[r.species]} {r.pet_name} <span className="text-sm font-normal text-slate-500">{r.breed ? `· ${r.breed}` : ""}</span></p>
          <p className="text-sm text-slate-600">{r.owner_name} ({r.hn}) · <a href={`tel:${r.owner_phone}`} className="text-teal-700 hover:underline">{r.owner_phone}</a></p>
        </div>
        <span className="shrink-0 text-xs text-slate-400">ขอเมื่อ {fmtDateTime(r.created_at)}</span>
      </div>

      <dl className="mt-3 grid grid-cols-[88px_1fr] gap-y-1.5 text-sm">
        <dt className="text-slate-500">เวลาที่ขอ</dt>
        <dd className={cx("font-medium", r.expired ? "text-slate-400 line-through" : "text-slate-900")}>{fmtDateTime(r.appointment_at)}</dd>
        <dt className="text-slate-500">บริการ</dt><dd className="text-slate-800">{APPT_TYPE[r.type]}</dd>
        <dt className="text-slate-500">แพทย์</dt><dd className="text-slate-800">{r.doctor_name ?? "ไม่ระบุ"}</dd>
        {r.reason && <><dt className="text-slate-500">อาการ</dt><dd className="whitespace-pre-wrap text-slate-800">{r.reason}</dd></>}
      </dl>

      <div className="mt-2 flex flex-wrap gap-1.5">
        {r.expired && <Badge tone="rose">เวลาที่ขอผ่านไปแล้ว — เลือกเวลาใหม่</Badge>}
        {!r.expired && r.doctor_busy && <Badge tone="rose">แพทย์ที่เลือกติดนัดช่วงนี้</Badge>}
        {!r.expired && r.overlapping > 0 && <Badge tone="amber">ช่วงนี้มีนัดอื่น {r.overlapping} นัด</Badge>}
      </div>

      {mode === "edit" && (
        <div className="mt-3 grid grid-cols-2 gap-3 rounded-lg bg-slate-50 p-3 ring-1 ring-slate-200">
          <Field label="วันที่"><Input type="date" min={bkkDate()} value={f.date} onChange={(e) => setF({ ...f, date: e.target.value })} /></Field>
          <Field label="เวลา"><Input type="time" step={900} value={f.time} onChange={(e) => setF({ ...f, time: e.target.value })} /></Field>
          <Field label="บริการ">
            <Select value={f.type} onChange={(e) => setF({ ...f, type: e.target.value })}>
              {Object.entries(APPT_TYPE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </Select>
          </Field>
          <Field label="ระยะเวลา">
            <Select value={f.duration_min} onChange={(e) => setF({ ...f, duration_min: e.target.value })}>
              {[15, 30, 45, 60, 90, 120].map((m) => <option key={m} value={m}>{m} นาที</option>)}
            </Select>
          </Field>
          <Field label="แพทย์" className="col-span-2">
            <Select value={f.doctor_id} onChange={(e) => setF({ ...f, doctor_id: e.target.value })}>
              <option value="">ไม่ระบุ</option>
              {doctors.map((d) => <option key={d.user_id} value={d.user_id}>{d.full_name}</option>)}
            </Select>
          </Field>
          {changed && <p className="col-span-2 text-xs text-amber-700">เปลี่ยนเวลาแล้วนัดจะยืนยันทันที เจ้าของจะได้รับแจ้งเวลาใหม่ และยกเลิกหรือขอนัดใหม่ได้ถ้าไม่สะดวก</p>}
        </div>
      )}
      {mode === "reject" && (
        <div className="mt-3 rounded-lg bg-rose-50/60 p-3 ring-1 ring-rose-200">
          <Field label="เหตุผล (เจ้าของจะเห็น)">
            <Textarea rows={2} maxLength={300} autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder="เช่น วันนั้นคลินิกปิด กรุณาเลือกวันอื่น" />
          </Field>
        </div>
      )}

      <div className="mt-3 flex flex-wrap justify-end gap-2 border-t border-slate-100 pt-3">
        {mode === "view" && (
          <>
            <Button size="sm" variant="ghost" className="text-rose-600" onClick={() => setMode("reject")}>ปฏิเสธ</Button>
            <Button size="sm" variant="secondary" onClick={() => setMode("edit")}>แก้แล้วยืนยัน</Button>
            <Button size="sm" variant="accent" icon="check" loading={busy} disabled={r.doctor_busy} onClick={() => send({ action: "confirm" }, "ยืนยันนัดแล้ว แจ้งเจ้าของแล้ว")}>ยืนยัน</Button>
          </>
        )}
        {mode === "edit" && (
          <>
            {!r.expired && <Button size="sm" variant="ghost" onClick={() => setMode("view")}>ยกเลิกการแก้</Button>}
            {r.expired && <Button size="sm" variant="ghost" className="text-rose-600" onClick={() => setMode("reject")}>ปฏิเสธ</Button>}
            <Button size="sm" variant="accent" icon="check" loading={busy} onClick={() => send(
              { action: "confirm", appointment_at: `${f.date}T${f.time}`, doctor_id: f.doctor_id || null, duration_min: Number(f.duration_min), type: f.type },
              changed ? "ยืนยันนัดเวลาใหม่แล้ว แจ้งเจ้าของแล้ว" : "ยืนยันนัดแล้ว แจ้งเจ้าของแล้ว",
            )}>{changed ? "ยืนยันเวลาใหม่" : "ยืนยัน"}</Button>
          </>
        )}
        {mode === "reject" && (
          <>
            <Button size="sm" variant="ghost" onClick={() => setMode(r.expired ? "edit" : "view")}>ย้อนกลับ</Button>
            <Button size="sm" variant="danger" loading={busy} onClick={() => send({ action: "reject", reason }, "ปฏิเสธคำขอแล้ว แจ้งเจ้าของแล้ว")}>ยืนยันการปฏิเสธ</Button>
          </>
        )}
      </div>
    </div>
  );
}
