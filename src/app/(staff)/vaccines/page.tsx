"use client";
import { useState } from "react";
import { useHasRole } from "@/components/auth";
import { PetPicker } from "@/components/PetPicker";
import { Badge, Button, Card, Empty, ErrorBox, Field, Input, Loading, Modal, PageHeader, Select, Stat, Table, Tabs, Td, useToast } from "@/components/ui";
import Link from "next/link";
import { api, bkkDate, fmtDate, SPECIES_EMOJI, SPECIES_LABEL, useApi } from "@/lib/client";
import { type VaccineProtocol, vaccineProtocolSummary } from "@/lib/medical";

export default function VaccinesPage() {
  const isVet = useHasRole("VET");
  const toast = useToast();
  const [tab, setTab] = useState<"due" | "history" | "programme">("due");
  const [days, setDays] = useState("30");
  const due = useApi<any[]>(tab === "due" ? `/vaccinations?view=due&days=${days}` : null);
  const history = useApi<any[]>(tab === "history" ? "/vaccinations?view=history" : null);
  const vaccines = useApi<any[]>(tab === "programme" ? "/medicines?category=vaccine" : null);
  const [book, setBook] = useState<any>(null);
  const [record, setRecord] = useState(false);

  const [filter, setFilter] = useState<"all" | "overdue" | "upcoming">("all");
  const [q, setQ] = useState("");
  const overdue = (due.data ?? []).filter((v) => v.days_left < 0).length;
  const week = (due.data ?? []).filter((v) => v.days_left >= 0 && v.days_left <= 7).length;
  const upcoming = (due.data ?? []).length - overdue;
  const needle = q.trim().toLowerCase();
  const rows = (due.data ?? []).filter((v) =>
    (filter === "all" || (filter === "overdue" ? v.days_left < 0 : v.days_left >= 0)) &&
    (!needle || [v.pet_name, v.owner_name, v.owner_phone, v.vaccine_name].some((x) => String(x ?? "").toLowerCase().includes(needle))));

  return (
    <>
      <PageHeader
        title="ตารางและประวัติวัคซีน"
        subtitle="ติดตามกำหนดฉีดเข็มถัดไป แจ้งเตือนเจ้าของ และสร้างนัดฉีดวัคซีน"
        actions={isVet && <Button icon="plus" onClick={() => setRecord(true)}>บันทึกวัคซีน (ฉีดจากที่อื่น)</Button>}
      />
      {tab === "due" && due.data && (
        <div className="mb-6 grid gap-4 sm:grid-cols-3">
          <button type="button" className="text-left" onClick={() => setFilter("overdue")}><Stat icon="alert" tone="rose" label="เลยกำหนดแล้ว" value={overdue} /></button>
          <button type="button" className="text-left" onClick={() => setFilter("upcoming")}><Stat icon="syringe" tone="amber" label={`ใกล้ถึง (ใน 7 วัน: ${week})`} value={upcoming} /></button>
          <button type="button" className="text-left" onClick={() => setFilter("all")}><Stat icon="calendar" label={`ทั้งหมด (เลยกำหนด + ใน ${days} วัน)`} value={due.data.length} /></button>
        </div>
      )}
      <Card pad={false}>
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-100 p-4">
          <Tabs value={tab} onChange={setTab} tabs={[{ value: "due", label: "กำหนดการฉีด" }, { value: "history", label: "ประวัติการฉีด" }, { value: "programme", label: "โปรแกรมวัคซีน" }]} />
          {tab === "due" && (
            <div className="flex flex-wrap items-center gap-2">
            <Tabs value={filter} onChange={setFilter} tabs={[
              { value: "all", label: `ทั้งหมด (${due.data?.length ?? 0})` },
              { value: "overdue", label: `เลยกำหนด (${overdue})` },
              { value: "upcoming", label: `ใกล้ถึง (${upcoming})` },
            ]} />
            <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="ค้นหาชื่อสัตว์ / เจ้าของ / เบอร์" className="w-56" />
            <Select value={days} onChange={(e) => setDays(e.target.value)} className="w-44">
              <option value="7">ภายใน 7 วัน</option>
              <option value="30">ภายใน 30 วัน</option>
              <option value="90">ภายใน 90 วัน</option>
            </Select>
            </div>
          )}
        </div>
        {tab === "due" && (
          <>
            <ErrorBox error={due.error} />
            {!due.data ? <Loading /> : !rows.length ? <Empty text={filter === "overdue" ? "ไม่มีวัคซีนที่เลยกำหนด" : filter === "upcoming" ? "ไม่มีวัคซีนที่ใกล้ถึงกำหนด" : "ไม่มีวัคซีนที่ครบกำหนด"} icon="syringe" /> : (
              <Table head={["สัตว์เลี้ยง", "วัคซีน", "ฉีดล่าสุด", "กำหนดเข็มถัดไป", "เจ้าของ", ""]}>
                {rows.map((v) => (
                  <tr key={v.vaccine_record_id} className="hover:bg-slate-50">
                    <Td><span className="font-medium text-slate-900">{SPECIES_EMOJI[v.species]} {v.pet_name}</span></Td>
                    <Td>{v.vaccine_name}<span className="block text-xs text-slate-500">เข็มที่ {v.dose_no} → {v.dose_no + 1}</span></Td>
                    <Td>{fmtDate(v.vaccinated_at)}</Td>
                    <Td>
                      <span className="text-slate-900">{fmtDate(v.next_due_date)}</span>{" "}
                      <Badge tone={v.days_left < 0 ? "rose" : v.days_left <= 7 ? "amber" : "teal"}>
                        {v.days_left < 0 ? `เลย ${-v.days_left} วัน` : v.days_left === 0 ? "วันนี้" : `อีก ${v.days_left} วัน`}
                      </Badge>
                    </Td>
                    <Td>{v.owner_name}<span className="block text-xs text-slate-500">{v.owner_phone}</span></Td>
                    <Td className="text-right">
                      <div className="flex justify-end gap-2">
                        <a href={`tel:${v.owner_phone}`} className="inline-flex h-8 items-center gap-1 rounded-lg px-2 text-sm text-slate-600 ring-1 ring-slate-200 hover:bg-slate-50">โทร</a>
                        <Button size="sm" variant="accent" icon="calendar" onClick={() => setBook(v)}>สร้างนัด</Button>
                      </div>
                    </Td>
                  </tr>
                ))}
              </Table>
            )}
          </>
        )}
        {tab === "programme" && <Programme vaccines={vaccines.data} error={vaccines.error} />}
        {tab === "history" && (
          <>
            {!history.data ? <Loading /> : !history.data.length ? <Empty /> : (
              <Table head={["วันที่ฉีด", "สัตว์เลี้ยง", "วัคซีน", "เข็มที่", "เข็มถัดไป", "สัตวแพทย์", "หมายเหตุ"]}>
                {history.data.map((v) => (
                  <tr key={v.vaccine_record_id}>
                    <Td>{fmtDate(v.vaccinated_at)}</Td>
                    <Td><span className="font-medium text-slate-900">{SPECIES_EMOJI[v.species]} {v.pet_name}</span><span className="block text-xs text-slate-500">{v.owner_name}</span></Td>
                    <Td>{v.vaccine_name}</Td>
                    <Td className="tabular-nums">{v.dose_no}</Td>
                    <Td>{fmtDate(v.next_due_date)}</Td>
                    <Td>{v.vet_name ?? "-"}</Td>
                    <Td className="max-w-[200px] truncate text-xs">{v.notes ?? "-"}</Td>
                  </tr>
                ))}
              </Table>
            )}
          </>
        )}
      </Card>

      <BookVaccine item={book} onClose={() => setBook(null)} onSaved={() => { setBook(null); toast("สร้างนัดฉีดวัคซีนแล้ว"); }} />
      <RecordVaccine open={record} onClose={() => setRecord(false)} onSaved={() => { setRecord(false); toast("บันทึกวัคซีนแล้ว"); due.reload(); history.reload(); }} />
    </>
  );
}

/** Vaccine programme per species (set per vaccine in the inventory page; used by the OPD for dose no. + next due date). */
function Programme({ vaccines, error }: { vaccines: any[] | null | undefined; error: string | null }) {
  if (error) return <ErrorBox error={error} />;
  if (!vaccines) return <Loading />;
  const active = vaccines.filter((v) => v.is_active);
  const species = ["dog", "cat", "rabbit", "bird", "other"].filter((sp) => active.some((v) => (v.protocols ?? []).some((p: VaccineProtocol) => p.species === sp)));
  const without = active.filter((v) => !(v.protocols ?? []).length);
  return (
    <div className="space-y-6 p-4">
      <p className="text-sm text-slate-500">
        หน้า OPD ใช้โปรแกรมนี้นับเข็มจากประวัติของสัตว์และตั้งวันนัดเข็มถัดไปให้อัตโนมัติ · แก้ไขได้ที่ <Link href="/inventory" className="font-medium text-teal-700 hover:underline">คลังยา</Link> (เปิดรายการวัคซีน)
      </p>
      {!species.length && <Empty text="ยังไม่ได้ตั้งโปรแกรมวัคซีน" icon="syringe" />}
      {species.map((sp) => (
        <div key={sp}>
          <h3 className="mb-2 font-semibold text-slate-900">{SPECIES_EMOJI[sp]} {SPECIES_LABEL[sp]}</h3>
          <Table head={["วัคซีน", "เริ่มอายุ", "ชุดแรก", "เข็มกระตุ้น", "หมายเหตุ"]}>
            {active.flatMap((v) => (v.protocols ?? []).filter((p: VaccineProtocol) => p.species === sp).map((p: VaccineProtocol) => (
              <tr key={v.medicine_id} className="hover:bg-slate-50">
                <Td><span className="font-medium text-slate-900">{v.name}</span><span className="block text-xs text-slate-500">{vaccineProtocolSummary(p)}</span></Td>
                <Td>{p.min_age_weeks != null ? `${p.min_age_weeks} สัปดาห์` : "-"}</Td>
                <Td>{p.primary_doses > 1 ? `${p.primary_doses} เข็ม ห่างกัน ${p.primary_interval_days} วัน` : "1 เข็ม"}</Td>
                <Td>{p.booster_interval_days ? `ทุก ${p.booster_interval_days} วัน` : "ไม่มี"}</Td>
                <Td>{p.note ?? "-"}</Td>
              </tr>
            )))}
          </Table>
        </div>
      ))}
      {without.length > 0 && (
        <p className="text-xs text-slate-500">ยังไม่มีโปรแกรม: {without.map((v) => v.name).join(", ")}</p>
      )}
    </div>
  );
}

function BookVaccine({ item, onClose, onSaved }: { item: any; onClose: () => void; onSaved: () => void }) {
  const [date, setDate] = useState("");
  const [time, setTime] = useState("10:00");
  const [err, setErr] = useState<string | null>(null);
  const [last, setLast] = useState<any>(null);
  if (item !== last) {
    setLast(item);
    if (item) {
      setDate(item.next_due_date < bkkDate() ? bkkDate(1) : item.next_due_date);
      setErr(null);
    }
  }
  async function save() {
    try {
      await api("/appointments", { body: { pet_id: item.pet_id, appointment_at: `${date}T${time}`, type: "vaccine", reason: `${item.vaccine_name} เข็มที่ ${item.dose_no + 1}` } });
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    }
  }
  return (
    <Modal open={!!item} onClose={onClose} title={`นัดฉีดวัคซีน — ${item?.pet_name ?? ""}`} footer={<><Button variant="secondary" onClick={onClose}>ยกเลิก</Button><Button onClick={save}>บันทึกนัด</Button></>}>
      <div className="grid gap-4 sm:grid-cols-2">
        <ErrorBox error={err} />
        <p className="text-sm text-slate-600 sm:col-span-2">{item?.vaccine_name} เข็มที่ {(item?.dose_no ?? 0) + 1}</p>
        <Field label="วันที่"><Input type="date" min={bkkDate()} value={date} onChange={(e) => setDate(e.target.value)} /></Field>
        <Field label="เวลา"><Input type="time" value={time} onChange={(e) => setTime(e.target.value)} /></Field>
      </div>
    </Modal>
  );
}

function RecordVaccine({ open, onClose, onSaved }: { open: boolean; onClose: () => void; onSaved: () => void }) {
  const [pet, setPet] = useState<any>(null);
  const [f, setF] = useState({ vaccine_name: "", dose_no: "1", vaccinated_at: bkkDate(), next_due_date: bkkDate(365), notes: "" });
  const [err, setErr] = useState<string | null>(null);
  async function save() {
    if (!pet) return setErr("กรุณาเลือกสัตว์เลี้ยง");
    try {
      await api("/vaccinations", { body: { ...f, pet_id: pet.pet_id, dose_no: Number(f.dose_no) } });
      setPet(null);
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    }
  }
  return (
    <Modal open={open} onClose={onClose} title="บันทึกประวัติวัคซีน" footer={<><Button variant="secondary" onClick={onClose}>ยกเลิก</Button><Button onClick={save}>บันทึก</Button></>}>
      <div className="grid gap-4 sm:grid-cols-2">
        <ErrorBox error={err} />
        <Field label="สัตว์เลี้ยง *" className="sm:col-span-2"><PetPicker value={pet} onChange={setPet} /></Field>
        <Field label="ชื่อวัคซีน *" className="sm:col-span-2"><Input value={f.vaccine_name} onChange={(e) => setF({ ...f, vaccine_name: e.target.value })} /></Field>
        <Field label="เข็มที่"><Input type="number" min={1} value={f.dose_no} onChange={(e) => setF({ ...f, dose_no: e.target.value })} /></Field>
        <Field label="วันที่ฉีด"><Input type="date" max={bkkDate()} value={f.vaccinated_at} onChange={(e) => setF({ ...f, vaccinated_at: e.target.value })} /></Field>
        <Field label="กำหนดเข็มถัดไป"><Input type="date" value={f.next_due_date} onChange={(e) => setF({ ...f, next_due_date: e.target.value })} /></Field>
        <Field label="หมายเหตุ"><Input value={f.notes} onChange={(e) => setF({ ...f, notes: e.target.value })} placeholder="เช่น ฉีดที่คลินิกอื่น" /></Field>
      </div>
    </Modal>
  );
}
