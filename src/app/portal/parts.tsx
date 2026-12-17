"use client";
import { useState } from "react";
import { ReferralCodeCard } from "@/components/referrals";
import { Button, Card, Empty, ErrorBox, Field, Input, Loading, Modal, Select, Textarea, useToast } from "@/components/ui";
import { MEDIA_CATEGORY } from "@/lib/medical";
import { api, APPT_TYPE, bkkDate, fmtDate, SPECIES_EMOJI, useApi } from "@/lib/client";

const TIMES = ["09:00", "09:30", "10:00", "10:30", "11:00", "11:30", "13:00", "13:30", "14:00", "14:30", "15:00", "15:30", "16:00", "16:30", "17:00", "18:00", "19:00"];

/**
 * Booking request (the clinic confirms it; the owner is notified). The owner sees every linked clinic,
 * so the form asks which clinic first; pets and doctors follow that clinic.
 */
export function BookModal({ open, pets, clinics, initial, onClose, onSaved }: {
  open: boolean;
  pets: any[];
  clinics: { clinic_id: number; clinic_name: string }[];
  initial?: { pet_id?: number; clinic_id?: number; type?: string };
  onClose: () => void;
  onSaved: () => void;
}) {
  const toast = useToast();
  const [f, setF] = useState({ clinic_id: "", pet_id: "", date: bkkDate(1), time: "10:00", type: "", doctor_id: "", reason: "" });
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  // only clinics where the owner has a pet can take a booking
  const bookable = clinics.filter((c) => pets.some((p) => p.clinic_id === c.clinic_id && !p.is_deceased));
  const initialPet = pets.find((p) => p.pet_id === initial?.pet_id);
  const clinicId = Number(f.clinic_id || initial?.clinic_id || initialPet?.clinic_id || bookable[0]?.clinic_id || 0) || null;
  const clinicPets = pets.filter((p) => p.clinic_id === clinicId && !p.is_deceased);
  const petId = (f.pet_id && clinicPets.some((p) => String(p.pet_id) === f.pet_id) ? f.pet_id : "") || String((initialPet?.clinic_id === clinicId ? initialPet?.pet_id : null) ?? clinicPets[0]?.pet_id ?? "");
  const type = f.type || initial?.type || "checkup";
  const { data: doctors } = useApi<any[]>(open && clinicId ? "/doctors" : null, clinicId);
  async function save() {
    setBusy(true);
    setErr(null);
    try {
      await api("/appointments", {
        clinic: clinicId,
        body: { pet_id: Number(petId), appointment_at: `${f.date}T${f.time}`, type, doctor_id: f.doctor_id || null, reason: f.reason },
      });
      toast("ส่งคำขอนัดหมายแล้ว รอคลินิกยืนยัน — จะแจ้งเตือนเมื่อยืนยัน");
      setF({ clinic_id: "", pet_id: "", date: bkkDate(1), time: "10:00", type: "", doctor_id: "", reason: "" });
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={open} onClose={onClose} title="จองนัดหมาย" footer={<><Button variant="secondary" onClick={onClose}>ยกเลิก</Button><Button loading={busy} disabled={!petId || !clinicId} onClick={save}>ส่งคำขอนัด</Button></>}>
      <div className="grid gap-4 sm:grid-cols-2">
        <ErrorBox error={err} />
        <Field label="คลินิก" className="sm:col-span-2">
          {bookable.length > 1 ? (
            <Select value={clinicId ?? ""} onChange={(e) => setF({ ...f, clinic_id: e.target.value, pet_id: "", doctor_id: "" })}>
              {bookable.map((c) => <option key={c.clinic_id} value={c.clinic_id}>{c.clinic_name}</option>)}
            </Select>
          ) : (
            <p className="flex h-10 items-center rounded-lg bg-slate-50 px-3 text-sm font-medium text-slate-800 ring-1 ring-slate-200">{bookable[0]?.clinic_name ?? "-"}</p>
          )}
        </Field>
        <Field label="สัตว์เลี้ยง" className="sm:col-span-2">
          <Select value={petId} onChange={(e) => setF({ ...f, pet_id: e.target.value })}>
            {clinicPets.map((p) => <option key={p.pet_id} value={p.pet_id}>{SPECIES_EMOJI[p.species]} {p.name}</option>)}
          </Select>
        </Field>
        <Field label="วันที่"><Input type="date" min={bkkDate()} value={f.date} onChange={(e) => setF({ ...f, date: e.target.value })} /></Field>
        <Field label="เวลา">
          <Select value={f.time} onChange={(e) => setF({ ...f, time: e.target.value })}>{TIMES.map((t) => <option key={t}>{t}</option>)}</Select>
        </Field>
        <Field label="บริการ">
          <Select value={type} onChange={(e) => setF({ ...f, type: e.target.value })}>
            {Object.entries(APPT_TYPE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </Select>
        </Field>
        <Field label="แพทย์ (ถ้ามีคนที่ต้องการ)">
          <Select value={f.doctor_id} onChange={(e) => setF({ ...f, doctor_id: e.target.value })}>
            <option value="">ไม่ระบุ</option>
            {doctors?.map((d) => <option key={d.user_id} value={d.user_id}>{d.full_name}</option>)}
          </Select>
        </Field>
        <Field label="อาการ / รายละเอียด" className="sm:col-span-2"><Textarea rows={2} value={f.reason} onChange={(e) => setF({ ...f, reason: e.target.value })} /></Field>
      </div>
    </Modal>
  );
}

/** Images / results the clinic chose to share with the owner. */
export function OwnerFiles({ petId, clinicId }: { petId: number; clinicId: number | null }) {
  const { data } = useApi<any[]>(`/portal/files?pet_id=${petId}${clinicId ? `&clinic_id=${clinicId}` : ""}`);
  const url = (f: any, thumb: boolean) => `/api/portal/files/${f.file_id}?clinic_id=${clinicId ?? ""}${thumb && f.has_thumb ? "&variant=thumb" : ""}`;
  if (!data) return <Loading />;
  if (!data.length) return <Card><Empty text="คลินิกยังไม่ได้แชร์รูปหรือผลตรวจ" /></Card>;
  return (
    <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
      {data.map((f) => (
        <a key={f.file_id} href={url(f, false)} target="_blank" rel="noopener" className="overflow-hidden rounded-lg bg-white ring-1 ring-slate-200">
          <div className="aspect-square bg-slate-100">
            {f.has_thumb ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={url(f, true)} alt={f.label ?? ""} loading="lazy" className="size-full object-cover" />
            ) : <span className="grid size-full place-items-center text-sm font-semibold text-slate-500">{f.mime === "application/pdf" ? "PDF" : "ไฟล์"}</span>}
          </div>
          <p className="truncate px-2 py-1.5 text-xs text-slate-700">{f.label ?? MEDIA_CATEGORY[f.category]?.label} · {fmtDate(f.taken_at)}</p>
        </a>
      ))}
    </div>
  );
}

/** Path A: the owner transfers this pet's history out of the clinic (tapping it is the consent). */
export function TransferModal({ open, pet, clinicId, onClose }: { open: boolean; pet: any; clinicId: number | null; onClose: () => void }) {
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const [issued, setIssued] = useState<any>(null);
  async function issue() {
    setBusy(true);
    try {
      setIssued(await api("/portal/referrals", { body: { pet_id: pet.pet_id, clinic_id: clinicId } }));
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  const close = () => {
    setIssued(null);
    onClose();
  };
  return (
    <Modal open={open} onClose={close} title={`ย้ายประวัติของ ${pet.name}`}
      footer={issued ? <Button onClick={close}>เสร็จ</Button> : <><Button variant="secondary" onClick={close}>ยกเลิก</Button><Button loading={busy} onClick={issue}>ยืนยัน ออกใบส่งตัว</Button></>}>
      {issued ? <ReferralCodeCard r={issued} /> : (
        <div className="space-y-2 text-sm text-slate-600">
          <p>ระบบจะสร้างใบส่งตัว (PDF) พร้อมรหัสและ QR จากประวัติของ {pet.name} ที่คลินิกนี้ ใช้ได้ 30 วัน นำไปยื่นที่คลินิกไหนก็ได้</p>
          <ul className="list-disc space-y-1 pl-5">
            <li>มีประวัติการรักษา ยา วัคซีน ประวัติแพ้ยา และรูปผลตรวจที่คลินิกแชร์ให้คุณ</li>
            <li>คลินิกเดิมยังเก็บประวัติไว้ตามปกติ และจะได้รับแจ้งว่ามีการออกใบส่งตัว</li>
            <li>การกดยืนยันถือว่าคุณยินยอมให้ส่งต่อข้อมูลนี้</li>
          </ul>
        </div>
      )}
    </Modal>
  );
}

/** On/off switch for settings. */
export { Switch } from "@/components/ui";

/** Icon + colour for a notification kind. */
export const NOTIF_STYLE: Record<string, { icon: string; cls: string }> = {
  appointment_reminder: { icon: "clock", cls: "bg-amber-100 text-amber-700" },
  appointment_confirmed: { icon: "check", cls: "bg-emerald-100 text-emerald-700" },
  appointment_created: { icon: "calendar", cls: "bg-teal-100 text-teal-700" },
  appointment_cancelled: { icon: "x", cls: "bg-rose-100 text-rose-700" },
  appointment_rescheduled: { icon: "calendar", cls: "bg-amber-100 text-amber-700" },
  appointment_rejected: { icon: "x", cls: "bg-rose-100 text-rose-700" },
  vaccine_due: { icon: "syringe", cls: "bg-violet-100 text-violet-700" },
  external_followup: { icon: "check", cls: "bg-sky-100 text-sky-700" },
  referral_received: { icon: "arrowRight", cls: "bg-sky-100 text-sky-700" },
  referral_accepted: { icon: "check", cls: "bg-emerald-100 text-emerald-700" },
  referral_rejected: { icon: "x", cls: "bg-rose-100 text-rose-700" },
  pet_match: { icon: "paw", cls: "bg-sky-100 text-sky-700" },
};
