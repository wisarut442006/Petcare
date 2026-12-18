"use client";
import Link from "next/link";
import { useEffect, useState } from "react";
import { Icon } from "@/components/icons";
import { Badge, Button, Card, cx, Empty, ErrorBox, Field, Input, Loading, Modal, Select, Textarea, useToast } from "@/components/ui";
import { WeightHistoryModal } from "@/components/weights";
import { api, APPT_TYPE, bkkDate, fmtDate, fmtDateTime, SEX_LABEL, SPECIES_LABEL, useApi } from "@/lib/client";
import { EXT_STATUS, SourceBadge } from "./external";

// The owner's animals across every record: each linked clinic's record ("p<pet_id>") and the ones they
// added themselves ("h<home_pet_id>"). Records the owner links are one animal. Clinics see none of this.

export type PetRef = {
  key: string;
  kind: "clinic" | "home";
  pet_id: number | null;
  home_pet_id: number | null;
  clinic_id: number | null;
  clinic_name: string | null;
  name: string;
  species: string;
  breed: string | null;
  sex: string;
  neutered: boolean;
  birth_date: string | null;
  color: string | null;
  note: string | null;
  is_deceased: boolean;
  photo_version: string | null;
};
/** photo_key / photo_version: the owner's own photo of the animal (never a clinic's) */
export type PetGroup = { key: string; keys: string[]; name: string; species: string; members: PetRef[]; photo_key: string | null; photo_version: string | null };
export type OwnerPets = { refs: PetRef[]; groups: PetGroup[]; suggestions: { a: string; b: string }[] };

export const placeOf = (r: PetRef) => r.clinic_name ?? "เพิ่มเอง";
/** Portal URL of a record's page: clinic records by pet id, home ones as h<id> */
export const petHref = (r: PetRef) => `/portal/pets/${r.kind === "clinic" ? r.pet_id : `h${r.home_pet_id}`}`;
const nameKey = (s: string) => s.toLowerCase().replace(/[\s.]+/g, "");

export function PlaceBadge({ r }: { r: PetRef }) {
  return r.kind === "home" ? <Badge tone="amber">เพิ่มเอง</Badge> : <Badge tone="teal">{r.clinic_name}</Badge>;
}

// ---------------- choosing a pet in a form ----------------

export type PetChoice = { pet_key: string | null; pet_name: string; species: string };

/**
 * Pet field of the outside-clinic forms: a real dropdown with every pet of the owner (each animal once,
 * whatever clinics it is registered at), names used before on outside records, and "type a new name".
 * A typed / scanned name that is one of the owner's pets is tied to it.
 */
export function PetPicker({ value, onChange, extraNames = [], className }: {
  value: PetChoice;
  onChange: (v: PetChoice) => void;
  extraNames?: { name: string; species: string | null }[];
  className?: string;
}) {
  const { data } = useApi<OwnerPets>("/portal/pets");
  const [typing, setTyping] = useState(false);
  const groups = (data?.groups ?? []).filter((g) => !g.members.every((m) => m.is_deceased));
  const others = [...new Map(extraNames.filter((n) => !groups.some((g) => nameKey(g.name) === nameKey(n.name))).map((n) => [nameKey(n.name), n])).values()];

  // a name from the scan (or an older record) that is one of the owner's pets → tie it to that pet
  const match = !value.pet_key && value.pet_name.trim() && !typing
    ? groups.filter((g) => nameKey(g.name) === nameKey(value.pet_name) && (!value.species || g.species === value.species))
    : [];
  const auto = match.length === 1 ? match[0] : null;
  useEffect(() => {
    if (auto) onChange({ pet_key: auto.key, pet_name: auto.name, species: auto.species });
  }, [auto, onChange]);

  const group = value.pet_key ? groups.find((g) => g.keys.includes(value.pet_key!)) : null;
  const extra = !group && others.find((n) => nameKey(n.name) === nameKey(value.pet_name));
  const selected = group ? `g:${group.key}` : extra ? `n:${extra.name}` : typing || value.pet_name ? "new" : "";

  function pick(v: string) {
    setTyping(v === "new");
    if (v.startsWith("g:")) {
      const g = groups.find((x) => x.key === v.slice(2))!;
      onChange({ pet_key: g.key, pet_name: g.name, species: g.species });
    } else if (v.startsWith("n:")) {
      const n = others.find((x) => x.name === v.slice(2))!;
      onChange({ pet_key: null, pet_name: n.name, species: n.species ?? value.species });
    } else onChange({ pet_key: null, pet_name: "", species: value.species });
  }

  return (
    <div className="space-y-2">
      <Select value={selected} className={className} onChange={(e) => pick(e.target.value)}>
        <option value="" disabled>{data ? "เลือกสัตว์เลี้ยง" : "กำลังโหลด…"}</option>
        {groups.length > 0 && (
          <optgroup label="สัตว์เลี้ยงของฉัน">
            {groups.map((g) => (
              <option key={g.key} value={`g:${g.key}`}>
                {g.name} ({SPECIES_LABEL[g.species] ?? g.species}) · {g.members.map(placeOf).join(", ")}
              </option>
            ))}
          </optgroup>
        )}
        {others.length > 0 && (
          <optgroup label="ชื่อที่เคยบันทึกไว้ (คลินิกภายนอก)">
            {others.map((n) => <option key={n.name} value={`n:${n.name}`}>{n.name}{n.species ? ` (${SPECIES_LABEL[n.species] ?? n.species})` : ""}</option>)}
          </optgroup>
        )}
        <option value="new">+ พิมพ์ชื่อใหม่</option>
      </Select>
      {selected === "new" && (
        <Input autoFocus={typing} value={value.pet_name} placeholder="ชื่อสัตว์เลี้ยง" className={className}
          onChange={(e) => { setTyping(true); onChange({ pet_key: null, pet_name: e.target.value, species: value.species }); }} />
      )}
    </div>
  );
}

// ---------------- adding / editing a pet the owner keeps ----------------

type HomeForm = { name: string; species: string; breed: string; sex: string; neutered: boolean; birth_date: string; color: string; note: string; is_deceased: boolean };
const BLANK: HomeForm = { name: "", species: "cat", breed: "", sex: "unknown", neutered: false, birth_date: "", color: "", note: "", is_deceased: false };

/** Add (or edit) a pet the owner keeps — no clinic needed. Same-name records are offered for linking after saving. */
export function HomePetModal({ open, edit, onClose, onSaved }: { open: boolean; edit?: PetRef | null; onClose: () => void; onSaved: (r: any) => void }) {
  const toast = useToast();
  const [f, setF] = useState<HomeForm>(BLANK);
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [last, setLast] = useState<{ open: boolean; edit: any }>({ open: false, edit: null });
  if (open !== last.open || edit !== last.edit) {
    setLast({ open, edit });
    if (open) {
      setErr(null);
      setF(edit ? {
        name: edit.name, species: edit.species, breed: edit.breed ?? "", sex: edit.sex, neutered: edit.neutered, birth_date: edit.birth_date ?? "",
        color: edit.color ?? "", note: edit.note ?? "", is_deceased: edit.is_deceased,
      } : BLANK);
    }
  }
  const set = <K extends keyof HomeForm>(k: K, v: HomeForm[K]) => setF((x) => ({ ...x, [k]: v }));
  async function save() {
    setBusy(true);
    setErr(null);
    try {
      const payload = { ...f, birth_date: f.birth_date || null };
      const r = edit ? await api(`/portal/pets/${edit.key}`, { method: "PUT", body: payload }) : await api("/portal/pets", { body: payload });
      toast(edit ? "บันทึกแล้ว" : `เพิ่ม ${f.name} แล้ว`);
      onSaved(r);
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={open} onClose={onClose} title={edit ? `แก้ไขข้อมูล ${edit.name}` : "เพิ่มสัตว์เลี้ยง"}
      footer={<><Button variant="secondary" onClick={onClose}>ยกเลิก</Button><Button loading={busy} disabled={!f.name.trim()} onClick={save}>บันทึก</Button></>}>
      <div className="grid gap-4 sm:grid-cols-2">
        <p className="text-xs text-slate-500 sm:col-span-2">
          เก็บในบัญชีของคุณเท่านั้น คลินิกไม่เห็นข้อมูลนี้ — ถ้าภายหลังคลินิกลงทะเบียนสัตว์ชื่อเดียวกันให้บัญชีนี้ ระบบจะถามคุณก่อนว่าเป็นตัวเดียวกันไหม
        </p>
        <ErrorBox error={err} />
        <Field label="ชื่อ *"><Input autoFocus maxLength={100} value={f.name} onChange={(e) => set("name", e.target.value)} /></Field>
        <Field label="ชนิดสัตว์ *">
          <Select value={f.species} onChange={(e) => set("species", e.target.value)}>
            {Object.entries(SPECIES_LABEL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </Select>
        </Field>
        <Field label="สายพันธุ์"><Input maxLength={100} value={f.breed} onChange={(e) => set("breed", e.target.value)} /></Field>
        <Field label="เพศ">
          <Select value={f.sex} onChange={(e) => set("sex", e.target.value)}>
            {Object.entries(SEX_LABEL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </Select>
        </Field>
        <Field label="วันเกิด"><Input type="date" max={bkkDate()} value={f.birth_date} onChange={(e) => set("birth_date", e.target.value)} /></Field>
        <Field label="สี / ลักษณะ"><Input maxLength={100} value={f.color} onChange={(e) => set("color", e.target.value)} /></Field>
        <label className="flex items-center gap-2 text-sm text-slate-700"><input type="checkbox" checked={f.neutered} onChange={(e) => set("neutered", e.target.checked)} /> ทำหมันแล้ว</label>
        {edit && <label className="flex items-center gap-2 text-sm text-slate-700"><input type="checkbox" checked={f.is_deceased} onChange={(e) => set("is_deceased", e.target.checked)} /> เสียชีวิตแล้ว</label>}
        <Field label="หมายเหตุ" className="sm:col-span-2"><Textarea rows={2} value={f.note} onChange={(e) => set("note", e.target.value)} /></Field>
      </div>
    </Modal>
  );
}

// ---------------- "is this the same animal?" ----------------

/** Same-name records waiting for the owner: yes → shown together · no → not asked again. */
export function MatchPrompts({ data, only, onDone, highlight }: { data: OwnerPets; only?: string[]; onDone: () => void; highlight?: boolean }) {
  const toast = useToast();
  const [busy, setBusy] = useState<string | null>(null);
  const list = data.suggestions.filter((s) => !only || only.includes(s.a) || only.includes(s.b));
  if (!list.length) return null;
  const ref = (k: string) => data.refs.find((r) => r.key === k)!;
  async function answer(s: { a: string; b: string }, yes: boolean) {
    setBusy(`${s.a}|${s.b}`);
    try {
      if (yes) await api("/portal/pet-links", { body: { keys: [s.a, s.b], via: "match" } });
      else await api("/portal/pet-links/dismiss", { body: s });
      toast(yes ? "รวมเป็นตัวเดียวกันแล้ว" : "รับทราบ — จะไม่ถามซ้ำ");
      onDone();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(null);
    }
  }
  return (
    <div className={cx("space-y-2 rounded-xl bg-sky-50 p-4 ring-1", highlight ? "ring-2 ring-sky-400" : "ring-sky-200")}>
      <p className="flex items-center gap-2 text-sm font-semibold text-sky-900"><Icon name="paw" size={16} /> เป็นตัวเดียวกันไหม?</p>
      {list.map((s) => {
        // the clinic record (usually just registered) is the one asked about
        const [n, o] = ref(s.b).kind === "clinic" || ref(s.a).kind === "home" ? [ref(s.b), ref(s.a)] : [ref(s.a), ref(s.b)];
        const id = `${s.a}|${s.b}`;
        return (
          <div key={id} className="flex flex-wrap items-center justify-between gap-3 rounded-lg bg-white px-3 py-2.5 ring-1 ring-sky-100">
            <p className="min-w-0 flex-1 text-sm text-slate-700">
              <b>“{n.name}”</b> ที่ <PlaceBadge r={n} /> เป็นตัวเดียวกับ <b>“{o.name}”</b> ที่ <PlaceBadge r={o} /> ใช่ไหม?
              <span className="mt-0.5 block text-xs text-slate-500">ถ้าใช่ ระบบจะแสดงประวัติ วัคซีน นัด และกราฟน้ำหนักรวมกันให้คุณ — คลินิกไม่เห็นและไม่ได้รับข้อมูลเพิ่ม</span>
            </p>
            <div className="flex shrink-0 gap-2">
              <Button size="sm" variant="secondary" disabled={!!busy} onClick={() => answer(s, false)}>ไม่ใช่</Button>
              <Button size="sm" loading={busy === id} disabled={!!busy && busy !== id} onClick={() => answer(s, true)}>ใช่ ตัวเดียวกัน</Button>
            </div>
          </div>
        );
      })}
    </div>
  );
}

// ---------------- one animal, every record ----------------

/**
 * On a pet's page: which records are this animal (link / unlink), and — when there is more than one, or
 * it is a pet the owner added — its combined history: weights, vaccines, appointments, visits, from everywhere.
 */
export function PetCombined({ petKey, always, onChanged }: { petKey: string; always?: boolean; onChanged?: () => void }) {
  const { data, error, reload } = useApi<any>(`/portal/pets/${petKey}`);
  const toast = useToast();
  const [other, setOther] = useState("");
  const [busy, setBusy] = useState(false);
  const [weights, setWeights] = useState(false);
  if (error) return <ErrorBox error={error} />;
  if (!data) return <Loading />;
  const group: PetGroup = data.group;
  const many = group.members.length > 1;
  const refresh = () => {
    reload();
    onChanged?.();
  };
  async function link() {
    setBusy(true);
    try {
      await api("/portal/pet-links", { body: { keys: [petKey, other] } });
      setOther("");
      toast("ลิงก์แล้ว");
      refresh();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  async function unlink(r: PetRef) {
    if (!confirm(`แยก “${r.name}” ที่ ${placeOf(r)} ออกจากกลุ่มนี้? (ข้อมูลไม่ถูกลบ)`)) return;
    try {
      await api(`/portal/pet-links/${r.key}`, { method: "DELETE" });
      toast("แยกออกแล้ว");
      refresh();
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  return (
    <div className="space-y-4">
      <MatchPrompts data={{ refs: data.refs, groups: [], suggestions: data.suggestions }} onDone={refresh} />
      <Card title={many ? `${group.name} — ข้อมูลรวมจาก ${group.members.length} ที่` : "สัตว์ตัวเดียวกันที่อื่น"}
        action={(many || always) && <Button size="sm" variant="secondary" icon="scale" onClick={() => setWeights(true)}>กราฟน้ำหนักรวม</Button>}>
        <div className="space-y-3">
          <ul className="flex flex-wrap gap-2">
            {group.members.map((m) => (
              <li key={m.key} className={cx("flex items-center gap-2 rounded-full py-1 pl-1 pr-2 text-sm ring-1", m.key === petKey ? "bg-teal-50 ring-teal-200" : "bg-white ring-slate-200")}>
                <PlaceBadge r={m} />
                {m.key === petKey ? <span className="font-medium text-slate-900">{m.name}</span> : <Link href={petHref(m)} className="font-medium text-teal-700 hover:underline">{m.name}</Link>}
                {many && (
                  <button onClick={() => unlink(m)} className="rounded-full p-0.5 text-slate-400 hover:bg-rose-50 hover:text-rose-600" title="ไม่ใช่ตัวเดียวกัน — แยกออก" aria-label={`แยก ${m.name} ออก`}>
                    <Icon name="x" size={14} />
                  </button>
                )}
              </li>
            ))}
          </ul>
          {data.others.length > 0 && (
            <div className="flex flex-wrap items-end gap-2">
              <Field label="เป็นตัวเดียวกับ…" className="min-w-60 flex-1">
                <Select value={other} onChange={(e) => setOther(e.target.value)}>
                  <option value="">เลือกสัตว์เลี้ยง</option>
                  {data.others.map((o: any) => <option key={o.key} value={o.key}>{o.name} · {o.places.join(", ")}</option>)}
                </Select>
              </Field>
              <Button variant="secondary" disabled={!other} loading={busy} onClick={link}>ลิงก์</Button>
            </div>
          )}
          <p className="text-xs text-slate-500">ลิงก์เพื่อดูข้อมูลรวมกันในบัญชีของคุณเท่านั้น — ไม่มีการคัดลอกข้อมูล และคลินิกไม่เห็นว่าลิงก์กับที่ใด</p>
        </div>
      </Card>

      {(many || always) && <CombinedHistory data={data} />}
      <WeightHistoryModal open={weights} pet={{ name: group.name }} petKey={petKey} canAdd onClose={() => setWeights(false)} />
    </div>
  );
}

function Where({ x }: { x: any }) {
  return (
    <span className="inline-flex items-center gap-1.5">
      <span className="text-slate-600">{x.clinic_name}</span>
      <SourceBadge external={!!x.external} />
    </span>
  );
}

function CombinedHistory({ data }: { data: any }) {
  const today = bkkDate();
  const upcoming = data.appointments.filter((a: any) => (a.external ? a.status === "scheduled" && a.appointment_date >= today : new Date(a.appointment_at) >= new Date() && ["pending", "confirmed"].includes(a.status)));
  return (
    <div className="grid gap-4 lg:grid-cols-2">
      <Card title="วัคซีน (ทุกที่)">
        {!data.vaccinations.length ? <Empty text="ยังไม่มีประวัติวัคซีน" icon="syringe" /> : (
          <ul className="divide-y divide-slate-100 text-sm">
            {data.vaccinations.map((v: any) => (
              <li key={v.external ? `x${v.ext_vacc_id}` : `${v.pet_key}-${v.vaccine_record_id}`} className="flex flex-wrap items-baseline justify-between gap-2 py-2">
                <span className="min-w-0">
                  <span className="font-medium text-slate-900">{v.vaccine_name}</span>{v.dose_no ? <span className="text-slate-500"> เข็ม {v.dose_no}</span> : null}
                  <span className="block text-xs"><Where x={v} /></span>
                </span>
                <span className="text-right text-xs text-slate-500">
                  {fmtDate(v.vaccinated_at)}
                  {v.next_due_date && <span className={cx("block", v.next_due_date < today ? "text-rose-600" : "text-amber-700")}>ถัดไป {fmtDate(v.next_due_date)}</span>}
                </span>
              </li>
            ))}
          </ul>
        )}
      </Card>
      <Card title={`นัดหมาย (ทุกที่)${upcoming.length ? ` · จะถึง ${upcoming.length}` : ""}`}>
        {!data.appointments.length ? <Empty text="ยังไม่มีนัดหมาย" icon="calendar" /> : (
          <ul className="divide-y divide-slate-100 text-sm">
            {[...data.appointments].reverse().map((a: any) => (
              <li key={a.external ? `x${a.ext_appt_id}` : `${a.pet_key}-${a.appointment_id}`} className="flex flex-wrap items-baseline justify-between gap-2 py-2">
                <span className="min-w-0">
                  <span className="font-medium text-slate-900">{APPT_TYPE[a.type] ?? a.type}</span>
                  {a.external && a.vaccines?.length ? <span className="text-slate-500"> · {a.vaccines.join(", ")}</span> : null}
                  <span className="block text-xs"><Where x={a} /></span>
                </span>
                <span className="text-right text-xs text-slate-500">
                  {a.has_time ? fmtDateTime(a.appointment_at) : fmtDate(a.appointment_date)}
                  {a.external && EXT_STATUS[a.status] && <span className="block"><Badge tone={EXT_STATUS[a.status].tone}>{EXT_STATUS[a.status].label}</Badge></span>}
                </span>
              </li>
            ))}
          </ul>
        )}
      </Card>
      {data.visits.length > 0 && (
        <Card title="การตรวจรักษา (คลินิกในระบบ)" className="lg:col-span-2">
          <ul className="divide-y divide-slate-100 text-sm">
            {data.visits.map((v: any) => (
              <li key={`${v.pet_key}-${v.visit_id}`} className="flex flex-wrap items-baseline justify-between gap-2 py-2">
                <span className="min-w-0">
                  <span className="font-medium text-slate-900">{v.diagnosis ?? v.chief_complaint ?? "ตรวจรักษา"}</span>
                  <span className="block text-xs"><Where x={v} />{v.doctor_name ? <span className="text-slate-500"> · {v.doctor_name}</span> : null}</span>
                </span>
                <span className="text-xs text-slate-500">{fmtDate(v.visit_date)}</span>
              </li>
            ))}
          </ul>
          <p className="mt-2 text-xs text-slate-500">รายละเอียดการรักษา ยา และผลตรวจ ดูได้ที่ <Link href="/portal/history" className="text-teal-700 hover:underline">ประวัติการรักษา</Link></p>
        </Card>
      )}
    </div>
  );
}
