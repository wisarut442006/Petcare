"use client";
import Link from "next/link";
import { Icon } from "@/components/icons";
import { PetAvatar } from "@/components/PetPhoto";
import { Badge, Card, cx, Empty, Loading } from "@/components/ui";
import { bkkDate, fmtDate, SEX_LABEL, SPECIES_LABEL } from "@/lib/client";
import { usePortal } from "../PortalShell";

export default function PortalPets() {
  const { data, book } = usePortal();
  if (!data) return <Loading />;
  if (!data.owner) return <Card><Empty text="บัญชียังไม่ได้ผูกกับคลินิก" /></Card>;
  if (!data.pets.length) return <Card><Empty text="ยังไม่มีสัตว์เลี้ยงในระบบ กรุณาติดต่อเคาน์เตอร์คลินิก" /></Card>;
  const today = bkkDate();
  return (
    <div className="grid gap-5 md:grid-cols-2 xl:grid-cols-3">
      {data.pets.map((p: any) => {
        const late = p.next_vaccine_due && p.next_vaccine_due < today;
        return (
          <div key={p.pet_id} className="flex flex-col overflow-hidden rounded-xl bg-white shadow-sm ring-1 ring-slate-200/80">
            <Link href={`/portal/pets/${p.pet_id}`} className="flex flex-1 flex-col items-center px-6 pb-5 pt-6 text-center hover:bg-slate-50/60">
              <PetAvatar pet={p} size={104} />
              <p className="mt-3 text-lg font-semibold text-slate-900">{p.name}</p>
              <div className="mt-1 flex flex-wrap justify-center gap-1.5">
                <Badge tone="teal">{SPECIES_LABEL[p.species]}</Badge>
                {p.neutered && <Badge>ทำหมันแล้ว</Badge>}
                {p.is_deceased && <Badge tone="slate">เสียชีวิตแล้ว</Badge>}
              </div>
              <dl className="mt-4 grid w-full grid-cols-3 gap-2 text-sm">
                <Info k="สายพันธุ์" v={p.breed ?? "-"} />
                <Info k="เพศ / อายุ" v={`${SEX_LABEL[p.sex]} · ${p.age_years != null ? `${p.age_years} ปี` : "-"}`} />
                <Info k="น้ำหนัก" v={p.weight_kg ? `${Number(p.weight_kg)} กก.` : "-"} />
              </dl>
              <div className="mt-4 w-full space-y-1 text-left text-xs">
                <p className="text-slate-500">ตรวจล่าสุด {p.last_visit ? fmtDate(p.last_visit) : "-"}</p>
                {p.next_vaccine_due && <p className={cx("font-medium", late ? "text-rose-600" : "text-amber-700")}>วัคซีน{late ? "เลยกำหนด" : "ครั้งถัดไป"} {fmtDate(p.next_vaccine_due)}</p>}
                {p.allergies && <p className="truncate font-medium text-rose-600" title={p.allergies}>แพ้: {p.allergies}</p>}
              </div>
            </Link>
            <div className="grid grid-cols-2 divide-x divide-slate-100 border-t border-slate-100 text-sm font-medium">
              <Link href={`/portal/pets/${p.pet_id}`} className="flex items-center justify-center gap-1.5 py-2.5 text-slate-700 hover:bg-slate-50">
                <Icon name="paw" size={16} /> ดูข้อมูล
              </Link>
              <button onClick={() => book({ pet_id: p.pet_id })} className="flex items-center justify-center gap-1.5 py-2.5 text-teal-700 hover:bg-teal-50">
                <Icon name="calendar" size={16} /> จองนัด
              </button>
            </div>
          </div>
        );
      })}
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
