"use client";
import { use, useState } from "react";
import { PetProfile } from "@/components/PetProfile";
import { Button, ErrorBox, Loading } from "@/components/ui";
import { useApi } from "@/lib/client";
import { OwnerFiles, TransferModal } from "../../parts";
import { usePortal } from "../../PortalShell";

export default function PortalPet({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params);
  const { data: portal, reload, book } = usePortal();
  const { data: pet, error } = useApi<any>(`/pets/${id}`);
  const [transfer, setTransfer] = useState(false);
  if (error) return <ErrorBox error={error} />;
  if (!pet || !portal) return <Loading />;
  return (
    <>
      <PetProfile
        pet={pet}
        compact
        ownerView
        onPhotoChanged={reload}
        media={<OwnerFiles petId={pet.pet_id} clinicId={portal.clinic_id} />}
        actions={
          <div className="flex flex-wrap gap-2">
            <Button icon="calendar" onClick={() => book({ pet_id: pet.pet_id })}>จองนัด</Button>
            <Button variant="secondary" icon="arrowRight" onClick={() => setTransfer(true)}>ย้ายประวัติ</Button>
          </div>
        }
      />
      <TransferModal open={transfer} pet={pet} clinicId={portal.clinic_id} onClose={() => setTransfer(false)} />
    </>
  );
}
