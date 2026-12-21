"use client";
import { useState } from "react";
import { APPT_STATUS, APPT_TYPE, BOARDING_STATUS, fmtDate, fmtDateTime, SEX_LABEL, SPECIES_LABEL } from "@/lib/client";
import { Icon } from "./icons";
import { PetAvatar } from "./PetPhoto";
import { Badge, Card, Empty, Tabs } from "./ui";
import { WeightHistoryModal } from "./weights";

/** Pet header + medical history / vaccines / appointments tabs. Shared by staff & owner portal. */
/** `media` adds a medical images tab. `ownerView` = pet-owner portal: may record home weights. */
export function PetProfile({ pet, actions, compact, media, ownerView, petKey, onPhotoChanged }: {
  pet: any; actions?: React.ReactNode; compact?: boolean; media?: React.ReactNode; ownerView?: boolean; onPhotoChanged?: () => void;
  /** pet-owner portal: the weight chart combines every record linked to this animal */
  petKey?: string;
}) {
  const [tab, setTab] = useState<"history" | "media" | "vaccines" | "appointments" | "boarding">("history");
  // after an upload here, before the page reloads
  const [photo, setPhoto] = useState<{ photo_version: string | number | null; photo_key?: string | null } | null>(null);
  const [weights, setWeights] = useState(false);
  return (
    <div className="space-y-6">
      <Card>
        <div className="flex flex-wrap items-start gap-5">
          <PetAvatar
            pet={{ ...pet, ...photo }}
            size={88}
            editable
            // owner portal: the owner's own photo of the animal (no clinic sees it), set on the record that holds it
            ownerKey={ownerView ? (photo?.photo_key ?? pet.photo_key ?? petKey) : undefined}
            onChanged={(v, key) => {
              // removed + page reloads: use the reloaded data, another record of the animal may still hold a photo
              setPhoto(v == null && onPhotoChanged ? null : { photo_version: v, ...(key ? { photo_key: key } : {}) });
              onPhotoChanged?.();
            }}
          />
          <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-center gap-2">
              <h1 className="text-2xl font-bold text-slate-900">{pet.name}</h1>
              <Badge tone="teal">{SPECIES_LABEL[pet.species]}</Badge>
              {pet.neutered && <Badge>ทำหมันแล้ว</Badge>}
            </div>
            <p className="mt-1 text-sm text-slate-600">
              {pet.breed ?? "-"} · {SEX_LABEL[pet.sex]} · {pet.age_years != null ? `${pet.age_years} ปี ${pet.age_months ?? 0} เดือน` : "ไม่ทราบอายุ"} · {pet.weight_kg ? `${pet.weight_kg} กก.` : "-"}
            </p>
            <button onClick={() => setWeights(true)} className="mt-2 inline-flex items-center gap-1.5 rounded-full bg-teal-50 px-3 py-1 text-xs font-medium text-teal-700 ring-1 ring-teal-200 hover:bg-teal-100">
              <Icon name="chart" size={14} /> ประวัติน้ำหนัก
            </button>
            {!compact && (
              <p className="mt-1 text-sm text-slate-500">
                เจ้าของ: <span className="text-slate-700">{pet.owner_name}</span> ({pet.hn}) · {pet.owner_phone}
              </p>
            )}
            <div className="mt-3 flex flex-wrap gap-x-6 gap-y-1 text-xs text-slate-500">
              <span>ไมโครชิป: {pet.microchip ?? "-"}</span>
              <span>วันเกิด: {fmtDate(pet.birth_date)}</span>
              <span>สี: {pet.color ?? "-"}</span>
            </div>
          </div>
          {actions && <div className="flex gap-2">{actions}</div>}
        </div>
        {pet.allergies && (
          <div className="mt-4 flex items-center gap-2 rounded-lg bg-rose-50 px-3 py-2 text-sm text-rose-700 ring-1 ring-rose-200">
            <Icon name="alert" size={18} /> ประวัติแพ้ยา / ข้อควรระวัง: <b>{pet.allergies}</b>
          </div>
        )}
      </Card>
      <WeightHistoryModal open={weights} pet={pet} canAdd={ownerView} petKey={petKey} onClose={() => setWeights(false)} />

      <div className="overflow-x-auto">
        <Tabs
          value={tab}
          onChange={setTab}
          tabs={[
            { value: "history", label: `ประวัติการรักษา (${pet.history.length})` },
            ...(media ? [{ value: "media" as const, label: "รูป / ผลตรวจ" }] : []),
            { value: "vaccines", label: `วัคซีน (${pet.vaccinations.length})` },
            { value: "appointments", label: "นัดหมาย" },
            { value: "boarding", label: "ฝากเลี้ยง" },
          ]}
        />
      </div>

      {tab === "media" && media}

      {tab === "history" && (
        <div className="space-y-3">
          {!pet.history.length && <Card><Empty text="ยังไม่มีประวัติการรักษา" /></Card>}
          {pet.history.map((h: any) => (
            <Card key={h.visit_id}>
              <div className="flex flex-wrap items-baseline justify-between gap-2">
                <p className="font-semibold text-slate-900">{fmtDate(h.visit_date)} · {h.diagnosis ?? h.chief_complaint ?? "-"}</p>
                <p className="text-xs text-slate-500">{h.doctor_name ?? "-"}</p>
              </div>
              {h.treatment_id ? (
                <dl className="mt-3 grid gap-x-6 gap-y-2 text-sm sm:grid-cols-2">
                  <Row k="อาการ" v={h.symptoms} />
                  <Row k="ประวัติ (HPI)" v={h.hpi} />
                  <Row k="ตรวจร่างกาย" v={h.examination} />
                  <Row k="วินิจฉัยแยกโรค" v={h.differential_diagnoses?.length ? h.differential_diagnoses.join(", ") : null} />
                  <Row k="หัตถการ" v={h.procedures} />
                  <Row k="แผนการรักษา" v={h.plan} />
                  <Row k="คำแนะนำเจ้าของ" v={h.advice} />
                  <Row k="สัญญาณชีพ" v={[h.weight_kg && `${h.weight_kg} กก.`, h.temperature_c && `${h.temperature_c}°C`, h.heart_rate && `HR ${h.heart_rate}`, h.respiratory_rate && `RR ${h.respiratory_rate}`].filter(Boolean).join(" · ") || null} />
                  <Row k="บันทึกภายใน (ไม่ส่งต่อ)" v={h.internal_note} />
                  {h.file_count > 0 && <Row k="ไฟล์แนบ" v={`รูป/ผลตรวจ ${h.file_count} ไฟล์ (ดูแท็บ “รูป / ผลตรวจ”)`} />}
                </dl>
              ) : (
                <p className="mt-2 text-sm text-slate-500">อาการเบื้องต้น: {h.chief_complaint ?? "-"} (ยังไม่บันทึกการตรวจ)</p>
              )}
              {h.prescriptions.length > 0 && (
                <div className="mt-3 flex flex-wrap gap-1.5">
                  {h.prescriptions.map((p: any, i: number) => (
                    <Badge key={i} tone="sky"><Icon name="pill" size={12} /> {p.name} × {p.quantity} {p.unit}{p.dosage ? ` — ${p.dosage}` : ""}</Badge>
                  ))}
                </div>
              )}
            </Card>
          ))}
        </div>
      )}

      {tab === "vaccines" && (
        <Card pad={false}>
          {!pet.vaccinations.length ? <Empty text="ยังไม่มีประวัติวัคซีน" icon="syringe" /> : (
            <ul className="divide-y divide-slate-100">
              {pet.vaccinations.map((v: any) => {
                const overdue = v.next_due_date && v.next_due_date < new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Bangkok" });
                return (
                  <li key={v.vaccine_record_id} className="flex flex-wrap items-center justify-between gap-3 px-5 py-3 text-sm">
                    <div>
                      <p className="font-medium text-slate-900">{v.vaccine_name} <span className="text-slate-500">(เข็มที่ {v.dose_no})</span></p>
                      <p className="text-xs text-slate-500">ฉีดเมื่อ {fmtDate(v.vaccinated_at)} · {v.vet_name ?? "-"}{v.notes ? ` · ${v.notes}` : ""}</p>
                    </div>
                    {v.next_due_date && <Badge tone={overdue ? "rose" : "amber"}>เข็มถัดไป {fmtDate(v.next_due_date)}</Badge>}
                  </li>
                );
              })}
            </ul>
          )}
        </Card>
      )}

      {tab === "appointments" && (
        <Card pad={false}>
          {!pet.appointments.length ? <Empty text="ไม่มีนัดหมาย" icon="calendar" /> : (
            <ul className="divide-y divide-slate-100">
              {pet.appointments.map((a: any) => (
                <li key={a.appointment_id} className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
                  <div>
                    <p className="font-medium text-slate-900">{fmtDateTime(a.appointment_at)} · {APPT_TYPE[a.type]}</p>
                    <p className="text-xs text-slate-500">{a.reason ?? "-"} · {a.doctor_name ?? "ไม่ระบุแพทย์"}</p>
                  </div>
                  <Badge tone={APPT_STATUS[a.status].tone}>{APPT_STATUS[a.status].label}</Badge>
                </li>
              ))}
            </ul>
          )}
        </Card>
      )}

      {tab === "boarding" && (
        <Card pad={false}>
          {!pet.boardings.length ? <Empty text="ไม่มีประวัติฝากเลี้ยง" icon="home" /> : (
            <ul className="divide-y divide-slate-100">
              {pet.boardings.map((b: any) => (
                <li key={b.boarding_id} className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
                  <p className="text-slate-900">กรง {b.cage_code} · {fmtDate(b.check_in_date)} – {fmtDate(b.check_out_date)}</p>
                  <Badge tone={BOARDING_STATUS[b.status].tone}>{BOARDING_STATUS[b.status].label}</Badge>
                </li>
              ))}
            </ul>
          )}
        </Card>
      )}
    </div>
  );
}

function Row({ k, v }: { k: string; v: string | null }) {
  if (!v) return null;
  return (
    <div>
      <dt className="text-xs text-slate-500">{k}</dt>
      <dd className="whitespace-pre-wrap text-slate-700">{v}</dd>
    </div>
  );
}
