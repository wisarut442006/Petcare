"use client";
import { useRouter } from "next/navigation";
import { use, useEffect, useState } from "react";
import { PetAvatar } from "@/components/PetPhoto";
import { PetProfile } from "@/components/PetProfile";
import { Badge, Button, Card, Empty, ErrorBox, Loading, useToast } from "@/components/ui";
import { api, fmtDate, pinClinic, SEX_LABEL, SPECIES_LABEL, useApi } from "@/lib/client";
import { OwnerFiles, TransferModal } from "../../parts";
import { HomePetModal, PetCombined, type PetRef } from "../../petGroups";
import { usePortal } from "../../PortalShell";

/** /portal/pets/<pet_id> = a clinic's record · /portal/pets/h<id> = a pet the owner added */
export default function PortalPet({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params);
  return /^h\d+$/.test(id) ? <HomePet petKey={id} /> : <ClinicPet id={id} />;
}

function ClinicPet({ id }: { id: string }) {
  const { data: portal, reload, book } = usePortal();
  // the pet is registered at one clinic: every call on this page (profile, photo, weights …) goes there
  const clinicId: number | null = portal?.pets?.find((p: any) => String(p.pet_id) === id)?.clinic_id ?? null;
  // set while rendering (an idempotent module variable, not state) so it is in place before the
  // children's effects fetch; cleared when the page is left
  if (clinicId) pinClinic(clinicId);
  useEffect(() => () => pinClinic(null), []);
  const ready = clinicId != null;
  const { data: pet, error } = useApi<any>(ready ? `/pets/${id}` : null, clinicId);
  const [transfer, setTransfer] = useState(false);
  if (error) return <ErrorBox error={error} />;
  if (portal && !clinicId) return <Card><Empty text="ไม่พบสัตว์เลี้ยง" /></Card>;
  if (!pet || !portal || !ready) return <Loading />;
  const clinic = portal.clinics.find((c: any) => c.clinic_id === clinicId);
  return (
    <div className="space-y-6">
      <div>
        <p className="mb-3 flex items-center gap-2 text-sm text-slate-500">
          ทะเบียนที่ <Badge tone="teal">{clinic?.clinic_name}</Badge> <span className="text-xs">HN {clinic?.hn}</span>
        </p>
        <PetProfile
          pet={pet}
          compact
          ownerView
          petKey={`p${pet.pet_id}`}
          onPhotoChanged={reload}
          media={<OwnerFiles petId={pet.pet_id} clinicId={clinicId} />}
          actions={
            <div className="flex flex-wrap gap-2">
              <Button icon="calendar" onClick={() => book({ pet_id: pet.pet_id, clinic_id: clinicId! })}>จองนัด</Button>
              <Button variant="secondary" icon="arrowRight" onClick={() => setTransfer(true)}>ย้ายประวัติ</Button>
            </div>
          }
        />
        <TransferModal open={transfer} pet={pet} clinicId={clinicId} onClose={() => setTransfer(false)} />
      </div>
      <PetCombined petKey={`p${pet.pet_id}`} />
    </div>
  );
}

/** A pet the owner added: their own details (editable), and everything linked to it. */
function HomePet({ petKey }: { petKey: string }) {
  const router = useRouter();
  const toast = useToast();
  const { data, error, reload } = useApi<any>(`/portal/pets/${petKey}`);
  const [edit, setEdit] = useState(false);
  const [nonce, setNonce] = useState(0);
  if (error) return <ErrorBox error={error} />;
  if (!data) return <Loading />;
  const p: PetRef = data.refs.find((r: PetRef) => r.key === petKey);
  async function remove() {
    if (!confirm(`ลบ ${p.name} และน้ำหนักที่บันทึกไว้? (ข้อมูลที่คลินิกไม่ถูกลบ)`)) return;
    try {
      await api(`/portal/pets/${petKey}`, { method: "DELETE" });
      toast("ลบแล้ว");
      router.push("/portal/pets");
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }
  const rows: [string, string][] = [
    ["ชนิด", SPECIES_LABEL[p.species] ?? p.species],
    ["สายพันธุ์", p.breed ?? "-"],
    ["เพศ", `${SEX_LABEL[p.sex] ?? "-"}${p.neutered ? " · ทำหมันแล้ว" : ""}`],
    ["วันเกิด", p.birth_date ? fmtDate(p.birth_date) : "-"],
    ["สี / ลักษณะ", p.color ?? "-"],
  ];
  return (
    <div className="space-y-6">
      <Card>
        <div className="flex flex-wrap items-start gap-5">
          <PetAvatar
            pet={{ pet_id: 0, name: p.name, species: p.species, photo_key: data.group.photo_key, photo_version: data.group.photo_version }}
            size={96}
            editable
            ownerKey={data.group.photo_key ?? petKey}
            onChanged={reload}
          />
          <div className="min-w-0 flex-1 space-y-2">
            <div className="flex flex-wrap items-center gap-2">
              <h2 className="text-2xl font-bold text-slate-900">{p.name}</h2>
              <Badge tone="amber">เพิ่มเอง</Badge>
              {p.is_deceased && <Badge tone="slate">เสียชีวิตแล้ว</Badge>}
            </div>
            <dl className="grid gap-x-6 gap-y-1 text-sm sm:grid-cols-2">
              {rows.map(([k, v]) => (
                <div key={k} className="flex gap-2"><dt className="w-24 shrink-0 text-slate-500">{k}</dt><dd className="text-slate-800">{v}</dd></div>
              ))}
            </dl>
            {p.note && <p className="whitespace-pre-line text-sm text-slate-600">{p.note}</p>}
          </div>
          <div className="flex gap-2">
            <Button variant="secondary" onClick={() => setEdit(true)}>แก้ไข</Button>
            <Button variant="ghost" icon="trash" onClick={remove}>ลบ</Button>
          </div>
        </div>
      </Card>
      <PetCombined key={nonce} petKey={petKey} always onChanged={reload} />
      <HomePetModal open={edit} edit={p} onClose={() => setEdit(false)} onSaved={() => { setEdit(false); reload(); setNonce((n) => n + 1); }} />
    </div>
  );
}
