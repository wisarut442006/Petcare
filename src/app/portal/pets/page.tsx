"use client";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { Icon } from "@/components/icons";
import { PetAvatar } from "@/components/PetPhoto";
import { Badge, Button, Card, cx, Empty, ErrorBox, Loading, Tabs } from "@/components/ui";
import { bkkDate, fmtDate, SEX_LABEL, SPECIES_LABEL, useApi } from "@/lib/client";
import { usePortal } from "../PortalShell";
import { HomePetModal, MatchPrompts, petHref, PlaceBadge, type OwnerPets, type PetGroup, type PetRef } from "../petGroups";

export default function Page() {
  return (
    <Suspense fallback={<Loading />}>
      <PortalPets />
    </Suspense>
  );
}

const ageYears = (birth: string | null) => {
  if (!birth) return null;
  const b = new Date(`${birth}T00:00:00`), n = new Date();
  return n.getFullYear() - b.getFullYear() - (n < new Date(n.getFullYear(), b.getMonth(), b.getDate()) ? 1 : 0);
};

/** Each animal once — its records at every clinic and the one the owner added are linked into one card. */
function PortalPets() {
  const sp = useSearchParams();
  const { data: portal, book } = usePortal();
  const { data, error, reload } = useApi<OwnerPets>("/portal/pets");
  const [place, setPlace] = useState("");
  const [adding, setAdding] = useState(false);
  if (error) return <ErrorBox error={error} />;
  if (!data || !portal) return <Loading />;

  const today = bkkDate();
  const clinicPet = (r: PetRef) => (r.kind === "clinic" ? portal.pets.find((p: any) => p.pet_id === r.pet_id) : null);
  const places = [
    ...portal.clinics.filter((c: any) => data.refs.some((r) => r.clinic_id === c.clinic_id)).map((c: any) => ({ value: `c${c.clinic_id}`, label: c.clinic_name })),
    ...(data.refs.some((r) => r.kind === "home") ? [{ value: "home", label: "เพิ่มเอง" }] : []),
  ];
  const groups = data.groups.filter((g) => !place || g.members.some((m) => (place === "home" ? m.kind === "home" : `c${m.clinic_id}` === place)));

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        {places.length > 1 ? (
          <Tabs value={place} onChange={setPlace} tabs={[{ value: "", label: `ทั้งหมด (${data.groups.length})` }, ...places]} />
        ) : <span />}
        <Button icon="plus" onClick={() => setAdding(true)}>เพิ่มสัตว์เลี้ยง</Button>
      </div>

      <MatchPrompts data={data} onDone={reload} highlight={sp.get("match") === "1"} />

      {!data.groups.length ? (
        <Card>
          <Empty text={portal.owner ? "ยังไม่มีสัตว์เลี้ยง" : "ยังไม่มีสัตว์เลี้ยง — เพิ่มเองได้เลย หรือให้คลินิกผูกบัญชีให้"} />
          <div className="mt-2 flex justify-center"><Button icon="plus" onClick={() => setAdding(true)}>เพิ่มสัตว์เลี้ยง</Button></div>
        </Card>
      ) : (
        <div className="grid gap-5 md:grid-cols-2 xl:grid-cols-3">
          {groups.map((g) => <PetCard key={g.key} g={g} clinicPet={clinicPet} today={today} book={book} />)}
        </div>
      )}

      <HomePetModal open={adding} onClose={() => setAdding(false)} onSaved={() => { setAdding(false); reload(); }} />
    </div>
  );
}

function PetCard({ g, clinicPet, today, book }: { g: PetGroup; clinicPet: (r: PetRef) => any; today: string; book: (i: any) => void }) {
  const main = g.members.find((m) => m.key === g.key)!;
  const home = g.members.find((m) => m.kind === "home");
  // the newest clinic record carries the clinic's details (weight, last visit, vaccines); the photo is the owner's own
  const cp = clinicPet(main);
  const info = home ?? main;
  const age = cp?.age_years ?? ageYears(info.birth_date);
  const late = cp?.next_vaccine_due && cp.next_vaccine_due < today;
  const href = petHref(main);
  return (
    <div className="flex flex-col overflow-hidden rounded-xl bg-white shadow-sm ring-1 ring-slate-200/80">
      <Link href={href} className="flex flex-1 flex-col items-center px-6 pb-5 pt-6 text-center hover:bg-slate-50/60">
        <PetAvatar pet={{ pet_id: 0, name: info.name, species: info.species, photo_key: g.photo_key, photo_version: g.photo_version }} size={104} />
        <p className="mt-3 text-lg font-semibold text-slate-900">{g.name}</p>
        <div className="mt-1 flex flex-wrap justify-center gap-1.5">
          <Badge tone="teal">{SPECIES_LABEL[info.species]}</Badge>
          {info.neutered && <Badge>ทำหมันแล้ว</Badge>}
          {g.members.some((m) => m.is_deceased) && <Badge tone="slate">เสียชีวิตแล้ว</Badge>}
        </div>
        <div className="mt-2 flex flex-wrap justify-center gap-1">
          {g.members.map((m) => <PlaceBadge key={m.key} r={m} />)}
        </div>
        <dl className="mt-4 grid w-full grid-cols-3 gap-2 text-sm">
          <Info k="สายพันธุ์" v={info.breed ?? cp?.breed ?? "-"} />
          <Info k="เพศ / อายุ" v={`${SEX_LABEL[info.sex] ?? "-"} · ${age != null ? `${age} ปี` : "-"}`} />
          <Info k="น้ำหนัก" v={cp?.weight_kg ? `${Number(cp.weight_kg)} กก.` : "-"} />
        </dl>
        <div className="mt-4 w-full space-y-1 text-left text-xs">
          {cp ? <p className="text-slate-500">ตรวจล่าสุด {cp.last_visit ? fmtDate(cp.last_visit) : "-"}</p> : <p className="text-slate-500">ยังไม่ได้ลงทะเบียนกับคลินิกในระบบ</p>}
          {cp?.next_vaccine_due && <p className={cx("font-medium", late ? "text-rose-600" : "text-amber-700")}>วัคซีน{late ? "เลยกำหนด" : "ครั้งถัดไป"} {fmtDate(cp.next_vaccine_due)}</p>}
          {cp?.allergies && <p className="truncate font-medium text-rose-600" title={cp.allergies}>แพ้: {cp.allergies}</p>}
        </div>
      </Link>
      <div className={cx("grid divide-x divide-slate-100 border-t border-slate-100 text-sm font-medium", cp ? "grid-cols-2" : "grid-cols-1")}>
        <Link href={href} className="flex items-center justify-center gap-1.5 py-2.5 text-slate-700 hover:bg-slate-50">
          <Icon name="paw" size={16} /> ดูข้อมูล
        </Link>
        {cp && (
          <button onClick={() => book({ pet_id: cp.pet_id, clinic_id: cp.clinic_id })} className="flex items-center justify-center gap-1.5 py-2.5 text-teal-700 hover:bg-teal-50">
            <Icon name="calendar" size={16} /> จองนัด
          </button>
        )}
      </div>
    </div>
  );
}

function Info({ k, v }: { k: string; v: string }) {
  return (
    <div className="min-w-0 rounded-lg bg-slate-50 px-2 py-1.5">
      <dt className="text-[11px] text-slate-500">{k}</dt>
      <dd className="truncate font-medium text-slate-800" title={v}>{v}</dd>
    </div>
  );
}
