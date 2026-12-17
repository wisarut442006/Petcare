"use client";
import { useCallback, useRef, useState } from "react";
import { useMe } from "@/components/auth";
import { Icon } from "@/components/icons";
import { AiScanConsent } from "@/components/privacy";
import { Badge, Button, cx, ErrorBox, Field, Input, Modal, Select, Textarea, useToast } from "@/components/ui";
import { api, APPT_TYPE, bkkDate, fmtDate, type HttpError, SPECIES_LABEL } from "@/lib/client";
import { PetPicker, type PetChoice } from "./petGroups";

// Outside-clinic appointments and vaccines, recorded by the owner (never seen by any clinic).

export type Suggest = { clinics: { clinic_name: string; clinic_phone: string | null }[]; pets: { name: string; species: string | null }[] };

/** Where an item is from: a clinic in the system, or one outside it. Always shown next to the clinic name. */
export function SourceBadge({ external }: { external: boolean }) {
  return external ? <Badge tone="amber">คลินิกภายนอก</Badge> : <Badge tone="teal">ในระบบ</Badge>;
}

export const EXT_STATUS: Record<string, { label: string; tone: "teal" | "emerald" | "rose" | "slate" | "amber" }> = {
  scheduled: { label: "นัดไว้", tone: "teal" },
  done: { label: "ไปแล้ว", tone: "emerald" },
  missed: { label: "ไม่ได้ไป", tone: "rose" },
  cancelled: { label: "ยกเลิก", tone: "slate" },
};

export const VACCINE_PRESETS = [
  "วัคซีนรวมแมว",
  "วัคซีนรวมสุนัข",
  "พิษสุนัขบ้า",
  "ลิวโตสไปโรซิส",
  "ลิวคีเมียแมว (FeLV)",
  "ไข้หัดสุนัข / ลำไส้อักเสบ",
  "หวัดสุนัข (Kennel cough)",
];

const norm = (s: string) => s.toLowerCase().replace(/โรงพยาบาลสัตว์|รพ\.?\s*สัตว์|คลินิก(รักษา)?สัตว์|คลินิก|hospital|clinic|animal|vet(erinary)?|\s|\./g, "");

/** Phone photos are large: scale to ≤ 2000 px JPEG in the browser before upload (also fits serverless body limits). */
async function shrink(file: File): Promise<Blob> {
  try {
    const bmp = await createImageBitmap(file, { imageOrientation: "from-image" });
    const k = Math.min(1, 2000 / Math.max(bmp.width, bmp.height));
    const c = document.createElement("canvas");
    c.width = Math.round(bmp.width * k);
    c.height = Math.round(bmp.height * k);
    c.getContext("2d")!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise<Blob>((ok, no) => c.toBlob((b) => (b ? ok(b) : no(new Error("encode"))), "image/jpeg", 0.85));
  } catch {
    return file; // the server re-encodes and validates anyway
  }
}

type Form = {
  clinic_name: string;
  clinic_phone: string;
  clinic_hn: string;
  pet_name: string;
  pet_key: string | null;
  species: string;
  appointment_date: string;
  appointment_time: string;
  type: string;
  vaccines: string[];
  note: string;
};
const EMPTY: Form = { clinic_name: "", clinic_phone: "", clinic_hn: "", pet_name: "", pet_key: null, species: "", appointment_date: bkkDate(1), appointment_time: "", type: "vaccine", vaccines: [], note: "" };

function fromItem(a: any): Form {
  return {
    clinic_name: a.clinic_name ?? "",
    clinic_phone: a.clinic_phone ?? "",
    clinic_hn: a.clinic_hn ?? "",
    pet_name: a.pet_name ?? "",
    pet_key: a.pet_key ?? null,
    species: a.species ?? "",
    appointment_date: a.appointment_date ?? "",
    appointment_time: a.appointment_time ?? "",
    type: a.type ?? "checkup",
    vaccines: a.vaccines ?? [],
    note: a.detail ?? a.note ?? "",
  };
}
function fromScan(s: any, keep: Form): Form {
  return {
    clinic_name: s.clinic_name ?? keep.clinic_name,
    clinic_phone: s.clinic_phone ?? keep.clinic_phone,
    clinic_hn: s.clinic_hn ?? "",
    pet_name: s.pet_name ?? "",
    pet_key: null, // matched to one of the owner's pets by the pet field
    species: s.species ?? "",
    appointment_date: s.appointment_date ?? "",
    appointment_time: s.appointment_time ?? "",
    type: s.type ?? "checkup",
    vaccines: s.vaccines ?? [],
    note: s.note ?? "",
  };
}

/**
 * Add / edit an outside-clinic appointment. "สแกนใบนัด": the photo is uploaded, read by AI, and fills the
 * form; uncertain fields are marked for the owner to check. A photo with several slips is filled in turn.
 */
export function ExternalApptModal({ open, edit, suggest, linkedClinics, scanAvailable, scanProvider, onClose, onSaved }: {
  open: boolean;
  edit: any | null;
  suggest: Suggest;
  linkedClinics: { clinic_name: string }[];
  scanAvailable: boolean;
  scanProvider?: string | null;
  onClose: () => void;
  onSaved: () => void;
}) {
  const toast = useToast();
  const me = useMe();
  const fileRef = useRef<HTMLInputElement>(null);
  // PDPA: the photo goes to the AI provider only with consent, asked once before the first scan
  const [aiOk, setAiOk] = useState(me.ai_scan_consent);
  const [askAi, setAskAi] = useState(false);
  const [attachOnly, setAttachOnly] = useState(false);
  const consentSaved = useRef<Promise<unknown> | null>(null);
  const [f, setF] = useState<Form>(EMPTY);
  const [slipId, setSlipId] = useState<number | null>(null);
  const [queue, setQueue] = useState<any[]>([]);
  const [step, setStep] = useState<{ i: number; n: number } | null>(null);
  const [unsure, setUnsure] = useState<string[]>([]);
  const [dateText, setDateText] = useState<string | null>(null);
  const [custom, setCustom] = useState("");
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState<"" | "upload" | "scan" | "save">("");
  const [lastOpen, setLastOpen] = useState<{ open: boolean; edit: any }>({ open: false, edit: null });
  if (open !== lastOpen.open || edit !== lastOpen.edit) {
    setLastOpen({ open, edit });
    if (open) {
      setF(edit ? fromItem(edit) : EMPTY);
      setSlipId(edit?.slip_id ?? null);
      setQueue([]);
      setStep(null);
      setUnsure([]);
      setDateText(null);
      setCustom("");
      setErr(null);
    }
  }
  const set = (k: keyof Form, v: any) => {
    setF((x) => ({ ...x, [k]: v }));
    setUnsure((u) => u.filter((x) => x !== k));
  };
  const setPet = useCallback((v: PetChoice) => {
    setF((x) => ({ ...x, ...v, species: v.species || x.species }));
    setUnsure((u) => u.filter((x) => x !== "pet_name" && (x !== "species" || !v.species)));
  }, []);
  const mark = (k: string) => (unsure.includes(k) ? "ring-2 ring-amber-400 bg-amber-50" : "");
  const hint = (k: string) => (unsure.includes(k) ? "อ่านจากรูปไม่ชัด — กรุณาตรวจอีกครั้ง" : undefined);
  const matchLinked = f.clinic_name.trim().length >= 3 && linkedClinics.find((c) => norm(c.clinic_name) && norm(f.clinic_name) && (norm(c.clinic_name).includes(norm(f.clinic_name)) || norm(f.clinic_name).includes(norm(c.clinic_name))));

  function fill(s: any, i: number, n: number) {
    setF((keep) => fromScan(s, keep));
    setUnsure(s.uncertain ?? []);
    setDateText(s.date_text ?? null);
    setStep(n > 1 ? { i, n } : null);
  }

  async function onPhoto(file: File | undefined) {
    if (!file) return;
    setErr(null);
    setBusy("upload");
    try {
      const fd = new FormData();
      fd.append("file", await shrink(file), "slip.jpg");
      const up = await api<{ slip_id: number }>("/portal/external-slips", { body: fd });
      setSlipId(up.slip_id);
      if (!scanAvailable || attachOnly || !aiOk) {
        toast(scanAvailable ? "แนบรูปแล้ว — กรุณากรอกข้อมูลเอง" : "แนบรูปแล้ว — ระบบอ่านอัตโนมัติยังไม่เปิด กรุณากรอกข้อมูลเอง");
        return;
      }
      await consentSaved.current;
      setBusy("scan");
      const r = await api<{ slips: any[] }>(`/portal/external-slips/${up.slip_id}/scan`, { body: {} });
      if (!r.slips.length) {
        setErr("ไม่พบข้อมูลใบนัดในรูป — กรุณากรอกเอง (รูปแนบไว้แล้ว)");
        return;
      }
      fill(r.slips[0], 1, r.slips.length);
      setQueue(r.slips.slice(1));
      toast(r.slips.length > 1 ? `พบใบนัด ${r.slips.length} ใบ — ตรวจและบันทึกทีละใบ` : "อ่านใบนัดแล้ว — กรุณาตรวจข้อมูลก่อนบันทึก");
    } catch (e) {
      if ((e as HttpError).details && ((e as HttpError).details as any).code === "AI_CONSENT_REQUIRED") setAiOk(false);
      setErr((e as Error).message);
    } finally {
      setBusy("");
      if (fileRef.current) fileRef.current.value = "";
    }
  }

  function scanClick() {
    if (scanAvailable && !aiOk && !attachOnly) return setAskAi(true);
    fileRef.current?.click();
  }
  function answerAi(yes: boolean) {
    setAskAi(false);
    if (yes) {
      setAiOk(true);
      consentSaved.current = api("/auth/consent", { body: { ai_scan: true } }).catch((e) => {
        setAiOk(false);
        setErr((e as Error).message);
      });
    } else setAttachOnly(true);
    fileRef.current?.click(); // still inside the click: the browser allows opening the file picker
  }

  async function save() {
    setErr(null);
    if (!f.clinic_name.trim()) return setErr("กรุณาระบุชื่อคลินิก — เพื่อให้แยกได้ชัดว่าเป็นนัดของที่ไหน");
    if (!f.pet_name.trim()) return setErr("กรุณาระบุชื่อสัตว์เลี้ยง");
    if (!f.appointment_date) return setErr("กรุณาระบุวันที่นัด");
    setBusy("save");
    try {
      const payload = { ...f, species: f.species || null, appointment_time: f.appointment_time || null, vaccines: f.type === "vaccine" ? f.vaccines : [], slip_id: slipId };
      if (edit) await api(`/portal/external-appointments/${edit.id}`, { method: "PUT", body: payload });
      else await api("/portal/external-appointments", { body: payload });
      if (!edit && queue.length) {
        const [next, ...rest] = queue;
        toast(`บันทึกใบที่ ${step?.i ?? 1} แล้ว — ตรวจใบถัดไป`);
        fill(next, (step?.i ?? 1) + 1, step?.n ?? queue.length + 1);
        setQueue(rest);
        onSaved();
        return;
      }
      toast(edit ? "แก้ไขนัดแล้ว" : "บันทึกนัดจากคลินิกภายนอกแล้ว");
      onSaved();
      onClose();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy("");
    }
  }

  const toggleVaccine = (v: string) => set("vaccines", f.vaccines.includes(v) ? f.vaccines.filter((x) => x !== v) : [...f.vaccines, v]);
  const extraVaccines = f.vaccines.filter((v) => !VACCINE_PRESETS.includes(v));

  return (
    <Modal open={open} onClose={onClose} wide title={edit ? "แก้ไขนัดคลินิกภายนอก" : "เพิ่มนัดจากคลินิกภายนอก"}
      footer={<>
        {queue.length > 0 && <Button variant="ghost" onClick={() => { const [n, ...r] = queue; fill(n, (step?.i ?? 1) + 1, step?.n ?? 0); setQueue(r); }}>ข้ามใบนี้</Button>}
        <Button variant="secondary" onClick={onClose}>ปิด</Button>
        <Button loading={busy === "save"} disabled={!!busy && busy !== "save"} onClick={save}>{queue.length ? `บันทึก แล้วไปใบถัดไป` : "บันทึก"}</Button>
      </>}>
      <div className="space-y-4">
        <p className="flex items-start gap-2 rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800 ring-1 ring-amber-200">
          <Icon name="alert" size={14} className="mt-0.5 shrink-0" />
          นัดนี้เก็บในบัญชีของคุณเท่านั้น — คลินิกในระบบไม่เห็น และจะไม่ถูกบันทึกลงประวัติของคลินิกใด
        </p>

        {!edit && (
          <div className="flex flex-wrap items-center gap-3 rounded-xl border border-dashed border-slate-300 p-3">
            <input ref={fileRef} type="file" accept="image/*" capture="environment" className="hidden" onChange={(e) => onPhoto(e.target.files?.[0])} />
            <Button variant="secondary" icon="camera" loading={busy === "upload" || busy === "scan"} onClick={scanClick}>
              {busy === "scan" ? "กำลังอ่านใบนัด…" : busy === "upload" ? "กำลังอัปโหลด…" : scanAvailable && !attachOnly ? "สแกนใบนัด" : "แนบรูปใบนัด"}
            </Button>
            {scanAvailable && !attachOnly ? (
              <p className="min-w-0 flex-1 text-xs text-slate-500">ถ่ายหรือเลือกรูปใบนัด ระบบจะอ่านแล้วกรอกให้ (รูปถูกส่งให้ AI ของ {scanProvider === "gemini" ? "Google (Gemini)" : "Anthropic (Claude)"} อ่าน) — ตรวจข้อมูลก่อนบันทึกทุกครั้ง</p>
            ) : (
              <p className="min-w-0 flex-1 text-xs text-slate-500">
                <span className="font-medium text-amber-700">{attachOnly ? "ไม่ส่งรูปให้ AI อ่าน" : "ระบบอ่านใบนัดอัตโนมัติยังไม่เปิดใช้งาน"}</span> — กรุณากรอกข้อมูลเอง รูปที่แนบจะเก็บไว้ดูภายหลัง
              </p>
            )}
            {slipId && (
              // eslint-disable-next-line @next/next/no-img-element
              <a href={`/api/portal/external-slips/${slipId}`} target="_blank" rel="noopener"><img src={`/api/portal/external-slips/${slipId}`} alt="รูปใบนัด" className="h-16 w-12 rounded object-cover ring-1 ring-slate-200" /></a>
            )}
          </div>
        )}
        {askAi && <AiScanConsent provider={scanProvider} onAnswer={answerAi} />}
        {step && <p className="text-sm font-medium text-teal-700">ใบนัดที่ {step.i} จาก {step.n}</p>}
        <ErrorBox error={err} />

        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="ชื่อคลินิก / โรงพยาบาลสัตว์ *" hint={hint("clinic_name")} className="sm:col-span-2">
            <Input list="ext-clinics" value={f.clinic_name} className={mark("clinic_name")} placeholder="เช่น โรงพยาบาลสัตว์แสนสุข"
              onChange={(e) => {
                const v = e.target.value;
                set("clinic_name", v);
                const known = suggest.clinics.find((c) => c.clinic_name === v);
                if (known?.clinic_phone && !f.clinic_phone) set("clinic_phone", known.clinic_phone);
              }} />
            <datalist id="ext-clinics">{suggest.clinics.map((c) => <option key={c.clinic_name} value={c.clinic_name} />)}</datalist>
          </Field>
          {matchLinked && (
            <p className="-mt-2 text-xs text-sky-700 sm:col-span-2">
              ชื่อคล้าย “{matchLinked.clinic_name}” ซึ่งผูกกับบัญชีในระบบอยู่แล้ว — ถ้าเป็นที่เดียวกัน ใช้ปุ่ม “จองนัดหมาย” แทนได้ (บันทึกเป็นนัดภายนอกต่อได้ตามปกติ)
            </p>
          )}
          <Field label="เบอร์โทรคลินิก" hint={hint("clinic_phone")}>
            <Input value={f.clinic_phone} className={mark("clinic_phone")} onChange={(e) => set("clinic_phone", e.target.value)} />
          </Field>
          <Field label="HN ที่คลินิกนั้น" hint={hint("clinic_hn") ?? "ใช้จับคู่สัตว์เลี้ยงเมื่อสแกนใบนัดครั้งต่อไป"}>
            <Input value={f.clinic_hn} className={mark("clinic_hn")} onChange={(e) => set("clinic_hn", e.target.value)} />
          </Field>
          <Field label="สัตว์เลี้ยง *" hint={hint("pet_name") ?? (f.pet_key ? undefined : f.pet_name ? "ยังไม่ได้ผูกกับสัตว์เลี้ยงในบัญชี — เลือกจากรายการเพื่อให้นัดนี้ไปอยู่ในหน้าของตัวนั้น" : undefined)}>
            <PetPicker value={{ pet_key: f.pet_key, pet_name: f.pet_name, species: f.species }} onChange={setPet} extraNames={suggest.pets} className={mark("pet_name")} />
          </Field>
          <Field label="ชนิดสัตว์" hint={hint("species")}>
            <Select value={f.species} className={mark("species")} onChange={(e) => set("species", e.target.value)}>
              <option value="">ไม่ระบุ</option>
              {Object.entries(SPECIES_LABEL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </Select>
          </Field>
          <Field label="วันที่นัด *" hint={hint("appointment_date") ?? (dateText ? `บนใบนัดเขียนว่า “${dateText}”` : undefined)}>
            <Input type="date" value={f.appointment_date} className={mark("appointment_date")} onChange={(e) => set("appointment_date", e.target.value)} />
          </Field>
          <Field label="เวลา (ถ้ามี)" hint={hint("appointment_time")}>
            <Input type="time" value={f.appointment_time} className={mark("appointment_time")} onChange={(e) => set("appointment_time", e.target.value)} />
          </Field>
          <Field label="บริการ" hint={hint("type")}>
            <Select value={f.type} className={mark("type")} onChange={(e) => set("type", e.target.value)}>
              {Object.entries(APPT_TYPE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </Select>
          </Field>
        </div>

        {f.type === "vaccine" && (
          <div className={cx("rounded-xl p-3 ring-1", unsure.includes("vaccines") ? "bg-amber-50 ring-amber-300" : "ring-slate-200")}>
            <p className="mb-2 text-sm font-medium text-slate-700">ชนิดวัคซีน <span className="font-normal text-slate-400">(ไม่บังคับ เลือกได้หลายอย่าง)</span></p>
            <div className="flex flex-wrap gap-2">
              {[...VACCINE_PRESETS, ...extraVaccines].map((v) => {
                const on = f.vaccines.includes(v);
                return (
                  <button key={v} type="button" onClick={() => toggleVaccine(v)}
                    className={cx("rounded-full px-3 py-1 text-sm ring-1", on ? "bg-violet-600 text-white ring-violet-600" : "bg-white text-slate-700 ring-slate-300 hover:bg-slate-50")}>
                    {on && "✓ "}{v}
                  </button>
                );
              })}
            </div>
            <div className="mt-2 flex gap-2">
              <Input value={custom} placeholder="ชนิดอื่น พิมพ์แล้วกดเพิ่ม" onChange={(e) => setCustom(e.target.value)}
                onKeyDown={(e) => { if (e.key === "Enter" && custom.trim()) { e.preventDefault(); toggleVaccine(custom.trim()); setCustom(""); } }} />
              <Button type="button" variant="secondary" disabled={!custom.trim()} onClick={() => { toggleVaccine(custom.trim()); setCustom(""); }}>เพิ่ม</Button>
            </div>
            {unsure.includes("vaccines") && <p className="mt-2 text-xs text-amber-700">อ่านชนิดวัคซีนจากรูปไม่ชัด — กรุณาตรวจอีกครั้ง</p>}
          </div>
        )}

        <Field label="หมายเหตุ">
          <Textarea rows={2} value={f.note} onChange={(e) => set("note", e.target.value)} placeholder="เช่น งดอาบน้ำ 1 สัปดาห์หลังฉีด" />
        </Field>
      </div>
    </Modal>
  );
}

/** After the date: did they go? Went + vaccine → the vaccines given go to the owner's outside-clinic history. */
export function OutcomeModal({ appt, onClose, onDone }: { appt: any | null; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [rows, setRows] = useState<{ vaccine_name: string; next_due_date: string }[]>([]);
  const [at, setAt] = useState("");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [last, setLast] = useState<any>(null);
  if (appt !== last) {
    setLast(appt);
    if (appt) {
      setRows((appt.vaccines?.length ? appt.vaccines : appt.type === "vaccine" ? [""] : []).map((v: string) => ({ vaccine_name: v, next_due_date: "" })));
      setAt(appt.appointment_date ?? bkkDate());
      setErr(null);
    }
  }
  async function send(attended: boolean) {
    setBusy(true);
    setErr(null);
    try {
      await api(`/portal/external-appointments/${appt.id}/outcome`, {
        body: attended
          ? { attended, vaccinated_at: at, vaccines: rows.filter((r) => r.vaccine_name.trim()).map((r) => ({ vaccine_name: r.vaccine_name.trim(), next_due_date: r.next_due_date || null })) }
          : { attended },
      });
      toast(attended ? "บันทึกแล้ว" : "บันทึกว่าไม่ได้ไปตามนัด");
      onDone();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={!!appt} onClose={onClose} title="ไปตามนัดแล้วหรือยัง?"
      footer={<><Button variant="secondary" disabled={busy} onClick={() => send(false)}>ไม่ได้ไป</Button><Button loading={busy} onClick={() => send(true)}>ไปแล้ว บันทึก</Button></>}>
      {appt && (
        <div className="space-y-4 text-sm">
          <p className="text-slate-700">
            <b>{appt.pet_name}</b> · {fmtDate(appt.appointment_date)} · {APPT_TYPE[appt.type]} <br />
            <span className="text-slate-500">{appt.clinic_name}</span> <SourceBadge external />
          </p>
          <ErrorBox error={err} />
          {appt.type === "vaccine" || rows.length ? (
            <div className="space-y-3">
              <Field label="วันที่ฉีด"><Input type="date" value={at} max={bkkDate()} onChange={(e) => setAt(e.target.value)} /></Field>
              <p className="font-medium text-slate-700">วัคซีนที่ได้รับ <span className="font-normal text-slate-400">(บันทึกลงประวัติวัคซีน “คลินิกภายนอก” ของคุณ)</span></p>
              {rows.map((r, i) => (
                <div key={i} className="grid grid-cols-[1fr_auto_auto] items-end gap-2">
                  <Field label="ชื่อวัคซีน"><Input list="ext-vacc" value={r.vaccine_name} onChange={(e) => setRows(rows.map((x, j) => (j === i ? { ...x, vaccine_name: e.target.value } : x)))} /></Field>
                  <Field label="นัดเข็มถัดไป"><Input type="date" className="w-40" value={r.next_due_date} onChange={(e) => setRows(rows.map((x, j) => (j === i ? { ...x, next_due_date: e.target.value } : x)))} /></Field>
                  <button onClick={() => setRows(rows.filter((_, j) => j !== i))} className="mb-1 rounded-md p-2 text-slate-400 hover:bg-slate-100 hover:text-rose-600" aria-label="ลบ"><Icon name="trash" size={16} /></button>
                </div>
              ))}
              <datalist id="ext-vacc">{VACCINE_PRESETS.map((v) => <option key={v} value={v} />)}</datalist>
              <Button size="sm" variant="secondary" icon="plus" onClick={() => setRows([...rows, { vaccine_name: "", next_due_date: "" }])}>เพิ่มวัคซีน</Button>
            </div>
          ) : (
            <p className="text-slate-500">กด “ไปแล้ว” เพื่อบันทึกว่านัดนี้เสร็จแล้ว</p>
          )}
        </div>
      )}
    </Modal>
  );
}

/** A vaccine given at an outside clinic, added directly to the owner's history (e.g. from an old vaccine book). */
export function ExternalVaccineModal({ open, suggest, onClose, onSaved }: { open: boolean; suggest: Suggest; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const blank = { clinic_name: "", pet_name: "", pet_key: null as string | null, species: "", vaccine_name: "", vaccinated_at: bkkDate(), next_due_date: "", note: "" };
  const [f, setF] = useState(blank);
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const setPet = useCallback((v: PetChoice) => setF((x) => ({ ...x, ...v, species: v.species || x.species })), []);
  async function save() {
    setBusy(true);
    setErr(null);
    try {
      await api("/portal/external-vaccinations", { body: { ...f, species: f.species || null, next_due_date: f.next_due_date || null } });
      toast("บันทึกวัคซีนจากคลินิกภายนอกแล้ว");
      setF(blank);
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={open} onClose={onClose} title="เพิ่มวัคซีนจากคลินิกภายนอก"
      footer={<><Button variant="secondary" onClick={onClose}>ยกเลิก</Button><Button loading={busy} onClick={save}>บันทึก</Button></>}>
      <div className="grid gap-4 sm:grid-cols-2">
        <p className="text-xs text-slate-500 sm:col-span-2">เก็บในบัญชีของคุณเท่านั้น คลินิกในระบบไม่เห็น</p>
        <ErrorBox error={err} />
        <Field label="ชื่อคลินิก *" className="sm:col-span-2">
          <Input list="ext-clinics-v" value={f.clinic_name} onChange={(e) => setF({ ...f, clinic_name: e.target.value })} />
          <datalist id="ext-clinics-v">{suggest.clinics.map((c) => <option key={c.clinic_name} value={c.clinic_name} />)}</datalist>
        </Field>
        <Field label="สัตว์เลี้ยง *">
          <PetPicker value={{ pet_key: f.pet_key, pet_name: f.pet_name, species: f.species }} extraNames={suggest.pets}
            onChange={setPet} />
        </Field>
        <Field label="ชนิดสัตว์">
          <Select value={f.species} onChange={(e) => setF({ ...f, species: e.target.value })}>
            <option value="">ไม่ระบุ</option>
            {Object.entries(SPECIES_LABEL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </Select>
        </Field>
        <Field label="วัคซีน *" className="sm:col-span-2">
          <Input list="ext-vacc-v" value={f.vaccine_name} onChange={(e) => setF({ ...f, vaccine_name: e.target.value })} />
          <datalist id="ext-vacc-v">{VACCINE_PRESETS.map((v) => <option key={v} value={v} />)}</datalist>
        </Field>
        <Field label="วันที่ฉีด *"><Input type="date" max={bkkDate()} value={f.vaccinated_at} onChange={(e) => setF({ ...f, vaccinated_at: e.target.value })} /></Field>
        <Field label="นัดเข็มถัดไป"><Input type="date" value={f.next_due_date} onChange={(e) => setF({ ...f, next_due_date: e.target.value })} /></Field>
      </div>
    </Modal>
  );
}
