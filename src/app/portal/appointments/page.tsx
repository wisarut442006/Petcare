"use client";
import { useSearchParams } from "next/navigation";
import { Suspense, useEffect, useState } from "react";
import { Icon } from "@/components/icons";
import { Badge, Button, Card, Empty, ErrorBox, Field, Loading, Modal, Select, Table, Tabs, Td, Textarea, useToast } from "@/components/ui";
import { api, APPT_STATUS, APPT_TYPE, bkkDate, fmtDate, fmtDateTime, SPECIES_EMOJI, useApi } from "@/lib/client";
import { EXT_STATUS, ExternalApptModal, OutcomeModal, SourceBadge, type Suggest } from "../external";
import { usePortal } from "../PortalShell";

export default function PortalAppointmentsPage() {
  return (
    <Suspense fallback={<Loading />}>
      <PortalAppointments />
    </Suspense>
  );
}

type Item = {
  key: string;
  source: "clinic" | "external";
  id: number;
  clinic_id: number | null;
  clinic_name: string;
  pet_name: string;
  species: string | null;
  appointment_at: string;
  appointment_date?: string;
  appointment_time?: string | null;
  has_time: boolean;
  type: string;
  status: string;
  doctor_name?: string | null;
  vaccines?: string[];
  detail: string | null;
  slip_id?: number | null;
};
type Data = { clinics: { clinic_id: number; clinic_name: string }[]; items: Item[]; suggest: Suggest; scan_available: boolean; scan_provider: string | null };

const ACTIVE = ["pending", "confirmed", "checked_in"];

/** Every appointment the owner has, at every clinic (in the system + outside), with filters. */
function PortalAppointments() {
  const sp = useSearchParams();
  const { data: portal, reload: reloadPortal, book } = usePortal();
  const { data, error, reload } = useApi<Data>("/portal/appointments");
  const [tab, setTab] = useState<"upcoming" | "past">("upcoming");
  const [clinic, setClinic] = useState(""); // "" all · "c:<id>" in system · "x:" all outside · "x:<name>" one outside clinic
  const [pet, setPet] = useState("");
  const [cancel, setCancel] = useState<Item | null>(null);
  const [extForm, setExtForm] = useState<{ edit: Item | null } | null>(null);
  const [outcome, setOutcome] = useState<Item | null>(null);
  const [del, setDel] = useState<Item | null>(null);
  const toast = useToast();

  // ?book=vaccine (from a vaccine reminder) opens the booking form once
  const bookType = sp.get("book");
  const ready = !!portal?.owner;
  useEffect(() => {
    if (bookType && ready) book({ type: bookType }, reload);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [bookType, ready]);

  const today = bkkDate();
  const isUpcoming = (a: Item) => (a.source === "clinic" ? new Date(a.appointment_at) >= new Date() && ACTIVE.includes(a.status) : a.status === "scheduled" && a.appointment_date! >= today);
  const needsOutcome = (a: Item) => a.source === "external" && a.status === "scheduled" && a.appointment_date! < today;

  // ?ext=<id> (from a reminder / "did you go?" notification) opens that appointment once
  const extParam = sp.get("ext");
  const [extHandled, setExtHandled] = useState<string | null>(null);
  if (extParam && data && extHandled !== extParam) {
    setExtHandled(extParam);
    const a = data.items.find((x) => x.source === "external" && String(x.id) === extParam);
    if (a) {
      if (needsOutcome(a)) setOutcome(a);
      else setTab(isUpcoming(a) ? "upcoming" : "past");
    }
  }

  if (!portal || !data) return error ? <ErrorBox error={error} /> : <Loading />;

  const outside = [...new Set(data.items.filter((a) => a.source === "external").map((a) => a.clinic_name))].sort((a, b) => a.localeCompare(b, "th"));
  const pets = [...new Set(data.items.map((a) => a.pet_name))].sort((a, b) => a.localeCompare(b, "th"));
  const byFilter = data.items.filter((a) => {
    if (pet && a.pet_name !== pet) return false;
    if (!clinic) return true;
    if (clinic.startsWith("c:")) return a.source === "clinic" && String(a.clinic_id) === clinic.slice(2);
    return a.source === "external" && (clinic === "x:" || a.clinic_name === clinic.slice(2));
  });
  const upcoming = byFilter.filter(isUpcoming);
  const list = tab === "upcoming" ? upcoming : byFilter.filter((a) => !isUpcoming(a)).reverse();
  const pending = upcoming.filter((a) => a.status === "pending").length;
  const toRecord = byFilter.filter(needsOutcome).length;
  const canBook = !!portal.owner && portal.pets?.length > 0;
  const reloadAll = () => {
    reload();
    reloadPortal();
  };

  async function remove(a: Item) {
    try {
      await api(`/portal/external-appointments/${a.id}`, { method: "DELETE" });
      toast("ลบนัดแล้ว");
      setDel(null);
      reload();
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Tabs value={tab} onChange={setTab} tabs={[
          { value: "upcoming", label: `นัดที่จะถึง (${upcoming.length})` },
          { value: "past", label: `ประวัตินัด${toRecord ? ` · รอบันทึกผล ${toRecord}` : ""}` },
        ]} />
        <div className="flex flex-wrap gap-2">
          <Button variant="secondary" icon="camera" onClick={() => setExtForm({ edit: null })}>เพิ่มนัดคลินิกภายนอก</Button>
          {canBook && <Button icon="plus" onClick={() => book({}, reload)}>จองนัดหมาย</Button>}
        </div>
      </div>

      <div className="flex flex-wrap items-end gap-3">
        <Field label="คลินิก" className="w-full sm:w-72">
          <Select value={clinic} onChange={(e) => setClinic(e.target.value)}>
            <option value="">ทุกคลินิก</option>
            {data.clinics.length > 0 && (
              <optgroup label="คลินิกในระบบ">
                {data.clinics.map((c) => <option key={c.clinic_id} value={`c:${c.clinic_id}`}>{c.clinic_name}</option>)}
              </optgroup>
            )}
            {outside.length > 0 && (
              <optgroup label="คลินิกภายนอก">
                <option value="x:">คลินิกภายนอกทั้งหมด</option>
                {outside.map((n) => <option key={n} value={`x:${n}`}>{n}</option>)}
              </optgroup>
            )}
          </Select>
        </Field>
        {pets.length > 1 && (
          <Field label="สัตว์เลี้ยง" className="w-full sm:w-48">
            <Select value={pet} onChange={(e) => setPet(e.target.value)}>
              <option value="">ทุกตัว</option>
              {pets.map((n) => <option key={n} value={n}>{n}</option>)}
            </Select>
          </Field>
        )}
      </div>

      {pending > 0 && tab === "upcoming" && (
        <p className="flex items-center gap-2 rounded-lg bg-amber-50 px-4 py-2.5 text-sm text-amber-800 ring-1 ring-amber-200">
          <Icon name="clock" size={16} /> มี {pending} นัดที่รอคลินิกยืนยัน — จะแจ้งเตือนเมื่อคลินิกยืนยัน
        </p>
      )}
      {toRecord > 0 && tab === "past" && (
        <p className="flex items-center gap-2 rounded-lg bg-sky-50 px-4 py-2.5 text-sm text-sky-800 ring-1 ring-sky-200">
          <Icon name="syringe" size={16} /> มี {toRecord} นัดคลินิกภายนอกที่เลยวันแล้ว — กด “บันทึกผล” เพื่อบันทึกว่าไปหรือไม่ และวัคซีนที่ได้รับ
        </p>
      )}
      <ErrorBox error={error} />

      <Card pad={false}>
        {!list.length ? <Empty text={tab === "upcoming" ? "ไม่มีนัดที่จะถึง" : "ยังไม่มีประวัตินัด"} icon="calendar" /> : (
          <Table head={["วันเวลา", "สัตว์เลี้ยง", "คลินิก", "บริการ", "รายละเอียด", "สถานะ", ""]}>
            {list.map((a) => {
              const ext = a.source === "external";
              const st = ext ? (needsOutcome(a) ? { label: "รอบันทึกผล", tone: "amber" as const } : EXT_STATUS[a.status]) : APPT_STATUS[a.status];
              return (
                <tr key={a.key} className="hover:bg-slate-50/60">
                  <Td className="whitespace-nowrap font-medium text-slate-900">
                    {a.has_time ? fmtDateTime(a.appointment_at) : <>{fmtDate(a.appointment_date)}<span className="block text-xs font-normal text-slate-400">ไม่ระบุเวลา</span></>}
                  </Td>
                  <Td className="whitespace-nowrap">{a.species ? SPECIES_EMOJI[a.species] : "🐾"} {a.pet_name}</Td>
                  <Td className="min-w-40">
                    <span className="block font-medium text-slate-800">{a.clinic_name}</span>
                    <SourceBadge external={ext} />
                  </Td>
                  <Td className="whitespace-nowrap">
                    {APPT_TYPE[a.type]}
                    {!!a.vaccines?.length && <span className="block max-w-56 whitespace-normal text-xs text-violet-700">{a.vaccines.join(", ")}</span>}
                  </Td>
                  <Td className="max-w-xs">
                    <span className="line-clamp-2">{a.detail ?? (a.doctor_name ? `แพทย์ ${a.doctor_name}` : "-")}</span>
                    {ext && a.slip_id && (
                      <a href={`/api/portal/external-slips/${a.slip_id}`} target="_blank" rel="noopener" className="mt-0.5 inline-flex items-center gap-1 text-xs font-medium text-teal-700 hover:underline">
                        <Icon name="copy" size={12} /> ดูรูปใบนัด
                      </a>
                    )}
                  </Td>
                  <Td><Badge tone={st.tone}>{st.label}</Badge></Td>
                  <Td className="whitespace-nowrap text-right">
                    {!ext && tab === "upcoming" && ["pending", "confirmed"].includes(a.status) && (
                      <Button size="sm" variant="ghost" onClick={() => setCancel(a)}>ยกเลิกนัด</Button>
                    )}
                    {ext && needsOutcome(a) && <Button size="sm" onClick={() => setOutcome(a)}>บันทึกผล</Button>}
                    {ext && <Button size="sm" variant="ghost" onClick={() => setExtForm({ edit: a })}>แก้ไข</Button>}
                    {ext && (
                      <button onClick={() => setDel(a)} className="rounded-md p-1.5 align-middle text-slate-400 hover:bg-slate-100 hover:text-rose-600" aria-label="ลบ" title="ลบ">
                        <Icon name="trash" size={16} />
                      </button>
                    )}
                  </Td>
                </tr>
              );
            })}
          </Table>
        )}
      </Card>

      <CancelModal appt={cancel} onClose={() => setCancel(null)} onDone={() => { setCancel(null); reloadAll(); }} />
      <ExternalApptModal open={!!extForm} edit={extForm?.edit ?? null} suggest={data.suggest} linkedClinics={data.clinics} scanAvailable={data.scan_available} scanProvider={data.scan_provider}
        onClose={() => setExtForm(null)} onSaved={reload} />
      <OutcomeModal appt={outcome} onClose={() => setOutcome(null)} onDone={() => { setOutcome(null); reload(); }} />
      <Modal open={!!del} onClose={() => setDel(null)} title="ลบนัดคลินิกภายนอก"
        footer={<><Button variant="secondary" onClick={() => setDel(null)}>ไม่ลบ</Button><Button variant="danger" onClick={() => del && remove(del)}>ลบนัด</Button></>}>
        {del && <p className="text-sm text-slate-700">{del.clinic_name} · {fmtDate(del.appointment_date)} · {del.pet_name} — วัคซีนที่บันทึกจากนัดนี้ยังอยู่ในประวัติ</p>}
      </Modal>
    </div>
  );
}

function CancelModal({ appt, onClose, onDone }: { appt: Item | null; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  async function go() {
    if (!appt) return;
    setBusy(true);
    try {
      await api(`/portal/appointments/${appt.id}/cancel`, { body: { reason, clinic_id: appt.clinic_id } });
      toast("ยกเลิกนัดแล้ว คลินิกได้รับแจ้ง");
      setReason("");
      onDone();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={!!appt} onClose={onClose} title="ยกเลิกนัดหมาย"
      footer={<><Button variant="secondary" onClick={onClose}>ไม่ยกเลิก</Button><Button variant="danger" loading={busy} onClick={go}>ยืนยันยกเลิก</Button></>}>
      {appt && (
        <div className="space-y-3 text-sm">
          <p className="text-slate-700">{fmtDateTime(appt.appointment_at)} · {appt.pet_name} · {APPT_TYPE[appt.type]} · {appt.clinic_name}</p>
          <Field label="เหตุผล (ไม่บังคับ — คลินิกจะเห็น)"><Textarea rows={2} value={reason} onChange={(e) => setReason(e.target.value)} /></Field>
        </div>
      )}
    </Modal>
  );
}
