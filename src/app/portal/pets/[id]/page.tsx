"use client";
import { use, useEffect, useState } from "react";
import { PetProfile } from "@/components/PetProfile";
import { Badge, Button, Card, Empty, ErrorBox, Loading } from "@/components/ui";
import { pinClinic, useApi } from "@/lib/client";
import { OwnerFiles, TransferModal } from "../../parts";
import { usePortal } from "../../PortalShell";

export default function PortalPet({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params);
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
    <>
      <p className="mb-3 flex items-center gap-2 text-sm text-slate-500">
        ทะเบียนที่ <Badge tone="teal">{clinic?.clinic_name}</Badge> <span className="text-xs">HN {clinic?.hn}</span>
      </p>
      <PetProfile
        pet={pet}
        compact
        ownerView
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
    </>
  );
}
