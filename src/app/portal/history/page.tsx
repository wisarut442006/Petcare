"use client";
import { useState } from "react";
import { Icon } from "@/components/icons";
import { Badge, Button, Card, cx, Empty, ErrorBox, Loading, useToast } from "@/components/ui";
import { MEDIA_CATEGORY } from "@/lib/medical";
import { api, fmtDate, SPECIES_EMOJI, SPECIES_LABEL, useApi } from "@/lib/client";
import { ExternalVaccineModal, SourceBadge } from "../external";

type Kind = "visit" | "vaccine" | "file";
const KIND: Record<Kind, { label: string; icon: string; cls: string }> = {
  visit: { label: "ตรวจรักษา", icon: "stethoscope", cls: "bg-teal-100 text-teal-700" },
  vaccine: { label: "วัคซีน", icon: "syringe", cls: "bg-violet-100 text-violet-700" },
  file: { label: "รูป / ผลตรวจ", icon: "copy", cls: "bg-sky-100 text-sky-700" },
};

/**
 * Owner: every pet's medical history at every linked clinic, newest first, labelled by clinic —
 * plus vaccines at outside clinics the owner recorded themselves (labelled "คลินิกภายนอก").
 */
export default function OwnerHistoryPage() {
  const { data, error, reload } = useApi<{ clinics: any[]; external_vaccinations: any[] }>("/portal/records");
  const toast = useToast();
  const [pet, setPet] = useState<string>("");
  const [kinds, setKinds] = useState<Kind[]>(["visit", "vaccine", "file"]);
  const [clinic, setClinic] = useState(""); // "" all · "c:<id>" in system · "x:<name>" outside
  const [addVacc, setAddVacc] = useState(false);

  if (error) return <ErrorBox error={error} />;
  if (!data) return <Loading />;

  const ext = data.external_vaccinations ?? [];
  const pets = data.clinics.flatMap((c) => c.pets.map((p: any) => ({ ...p, clinic: { ...c, key: `c:${c.clinic_id}`, external: false } })));
  // outside-clinic vaccines: one pseudo pet per name + species + clinic, so they flow through the same filters
  const extPets = [...new Map(ext.map((v: any) => [`${v.pet_name}|${v.species}|${v.clinic_name}`, v])).values()].map((v: any) => ({
    name: v.pet_name,
    species: v.species ?? "other",
    clinic: { clinic_name: v.clinic_name, key: `x:${v.clinic_name}`, external: true },
    visits: [],
    files: [],
    vaccinations: ext.filter((x: any) => x.pet_name === v.pet_name && x.species === v.species && x.clinic_name === v.clinic_name),
  }));
  const all = [...pets, ...extPets];
  // the same animal is a separate record at each clinic: group by name + species for the filter
  const petKeys = [...new Map(all.map((p) => [`${p.name}|${p.species}`, p])).values()];
  const clinicOpts = [
    ...data.clinics.map((c) => ({ key: `c:${c.clinic_id}`, name: c.clinic_name, external: false })),
    ...[...new Set(ext.map((v: any) => v.clinic_name as string))].map((n) => ({ key: `x:${n}`, name: n, external: true })),
  ];
  const events = all
    .filter((p) => !pet || `${p.name}|${p.species}` === pet)
    .filter((p) => !clinic || p.clinic.key === clinic)
    .flatMap((p) => [
      ...p.visits.map((v: any) => ({ kind: "visit" as const, date: v.visit_date, p, v })),
      ...p.vaccinations.map((v: any) => ({ kind: "vaccine" as const, date: v.vaccinated_at, p, v })),
      ...p.files.map((v: any) => ({ kind: "file" as const, date: v.taken_at, p, v })),
    ])
    .filter((e) => kinds.includes(e.kind))
    .sort((a, b) => String(b.date).localeCompare(String(a.date)));
  const suggest = {
    clinics: [...new Set(ext.map((v: any) => v.clinic_name as string))].map((n) => ({ clinic_name: n, clinic_phone: null })),
    pets: petKeys.map((p) => ({ name: p.name, species: p.species })),
  };
  async function removeExt(id: number) {
    try {
      await api(`/portal/external-vaccinations/${id}`, { method: "DELETE" });
      toast("ลบรายการแล้ว");
      reload();
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  // group by month for the timeline
  const months = new Map<string, typeof events>();
  for (const e of events) {
    const m = String(e.date).slice(0, 7);
    months.set(m, [...(months.get(m) ?? []), e]);
  }

  return (
    <div className="grid gap-6 lg:grid-cols-[260px_1fr]">
      <aside className="space-y-4 lg:sticky lg:top-24 lg:self-start">
        <Card title="สัตว์เลี้ยง" pad={false}>
          <ul className="p-2">
            {[{ key: "", label: "ทุกตัว", sub: `${petKeys.length} ตัว` }, ...petKeys.map((p) => ({ key: `${p.name}|${p.species}`, label: `${SPECIES_EMOJI[p.species]} ${p.name}`, sub: SPECIES_LABEL[p.species] }))].map((o) => (
              <li key={o.key}>
                <button onClick={() => setPet(o.key)} className={cx("flex w-full items-center justify-between rounded-lg px-3 py-2 text-left text-sm", pet === o.key ? "bg-teal-50 font-medium text-teal-800" : "text-slate-700 hover:bg-slate-50")}>
                  <span className="truncate">{o.label}</span>
                  <span className="text-xs text-slate-400">{o.sub}</span>
                </button>
              </li>
            ))}
          </ul>
        </Card>
        <Card title="ประเภท">
          <div className="space-y-2">
            {(Object.keys(KIND) as Kind[]).map((k) => (
              <label key={k} className="flex items-center gap-2 text-sm text-slate-700">
                <input type="checkbox" className="size-4 accent-teal-600" checked={kinds.includes(k)}
                  onChange={(e) => setKinds(e.target.checked ? [...kinds, k] : kinds.filter((x) => x !== k))} />
                {KIND[k].label}
              </label>
            ))}
          </div>
        </Card>
        {clinicOpts.length > 1 && (
          <Card title="คลินิก">
            <div className="space-y-2">
              {[{ key: "", name: "ทุกคลินิก", external: null }, ...clinicOpts].map((c) => (
                <label key={c.key} className="flex items-center gap-2 text-sm text-slate-700">
                  <input type="radio" name="clinic" className="size-4 accent-teal-600" checked={clinic === c.key} onChange={() => setClinic(c.key)} />
                  <span className="min-w-0 flex-1 truncate">{c.name}</span>
                  {c.external && <span className="shrink-0 text-[11px] text-amber-700">ภายนอก</span>}
                </label>
              ))}
            </div>
          </Card>
        )}
      </aside>

      <section className="min-w-0">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
          <p className="text-sm text-slate-500">{events.length} รายการ · {clinicOpts.length} คลินิก</p>
          <Button size="sm" variant="secondary" icon="plus" onClick={() => setAddVacc(true)}>เพิ่มวัคซีนจากคลินิกภายนอก</Button>
        </div>
        {!data.clinics.length && !ext.length && <p className="mb-4 text-sm text-slate-500">บัญชียังไม่ได้ผูกกับคลินิกในระบบ — บันทึกวัคซีนหรือนัดจากคลินิกภายนอกเองได้</p>}
        {!events.length ? <Card><Empty text="ไม่มีประวัติตามตัวกรองนี้" /></Card> : (
          <div className="space-y-8">
            {[...months].map(([m, items]) => (
              <div key={m}>
                <h3 className="mb-3 text-sm font-semibold text-slate-500">{new Date(`${m}-01T00:00:00`).toLocaleDateString("th-TH", { month: "long", year: "numeric" })}</h3>
                <ol className="relative space-y-4 border-l-2 border-slate-200 pl-6">
                  {items.map((e, i) => {
                    const k = KIND[e.kind as Kind];
                    return (
                      <li key={i} className="relative">
                        <span className={cx("absolute -left-[37px] top-3 grid size-6 place-items-center rounded-full ring-4 ring-slate-50", k.cls)}><Icon name={k.icon} size={13} /></span>
                        <div className="rounded-xl bg-white p-4 shadow-sm ring-1 ring-slate-200/80">
                          <div className="flex flex-wrap items-center justify-between gap-2">
                            <p className="text-sm text-slate-500"><span className="font-medium text-slate-700">{fmtDate(e.date)}</span> · {SPECIES_EMOJI[e.p.species]} {e.p.name} · {k.label}</p>
                            <span className="flex items-center gap-1.5">
                              <Badge tone={e.p.clinic.external ? "amber" : "teal"}>{e.p.clinic.clinic_name}</Badge>
                              {e.p.clinic.external && <SourceBadge external />}
                              {e.p.clinic.external && (
                                <button onClick={() => removeExt(e.v.ext_vacc_id)} className="rounded-md p-1 text-slate-400 hover:bg-slate-100 hover:text-rose-600" aria-label="ลบ" title="ลบรายการนี้">
                                  <Icon name="trash" size={14} />
                                </button>
                              )}
                            </span>
                          </div>
                          {e.kind === "visit" && <Visit v={e.v} />}
                          {e.kind === "vaccine" && (
                            <p className="mt-1.5 text-sm text-slate-800">
                              <b>{e.v.vaccine_name}</b>{e.v.dose_no ? ` (เข็มที่ ${e.v.dose_no})` : ""}{e.v.next_due_date ? <span className="text-slate-500"> · เข็มถัดไป {fmtDate(e.v.next_due_date)}</span> : null}
                            </p>
                          )}
                          {e.kind === "file" && (
                            <a href={`/api/portal/files/${e.v.file_id}?clinic_id=${e.p.clinic.clinic_id}`} target="_blank" rel="noopener" className="mt-2 flex items-center gap-3">
                              {e.v.has_thumb && (
                                // eslint-disable-next-line @next/next/no-img-element
                                <img src={`/api/portal/files/${e.v.file_id}?clinic_id=${e.p.clinic.clinic_id}&variant=thumb`} alt="" className="size-20 rounded-lg object-cover ring-1 ring-slate-200" />
                              )}
                              <span className="text-sm font-medium text-teal-700 hover:underline">{e.v.label ?? MEDIA_CATEGORY[e.v.category]?.label}</span>
                            </a>
                          )}
                        </div>
                      </li>
                    );
                  })}
                </ol>
              </div>
            ))}
          </div>
        )}
      </section>
      <ExternalVaccineModal open={addVacc} suggest={suggest} onClose={() => setAddVacc(false)} onSaved={() => { setAddVacc(false); reload(); }} />
    </div>
  );
}

function Visit({ v }: { v: any }) {
  const rows: [string, string | null][] = [
    ["อาการ", v.symptoms],
    ["แผนการรักษา", v.plan],
    ["คำแนะนำ", v.advice],
    ["ยา", v.prescriptions?.length ? v.prescriptions.map((x: any) => `${x.name} × ${x.quantity} ${x.unit}${x.dosage ? ` (${x.dosage})` : ""}`).join("; ") : null],
  ];
  return (
    <div className="mt-1.5">
      <p className="font-semibold text-slate-900">{v.diagnosis ?? v.chief_complaint ?? "ตรวจรักษา"}</p>
      <dl className="mt-2 grid gap-x-6 gap-y-1.5 text-sm md:grid-cols-2">
        {rows.filter(([, val]) => val).map(([k, val]) => (
          <div key={k}>
            <dt className="text-xs text-slate-500">{k}</dt>
            <dd className="whitespace-pre-wrap text-slate-700">{val}</dd>
          </div>
        ))}
      </dl>
      {v.doctor_name && <p className="mt-2 text-xs text-slate-500">{v.doctor_name}</p>}
    </div>
  );
}
