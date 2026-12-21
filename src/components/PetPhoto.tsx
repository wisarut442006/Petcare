"use client";
import { useRef, useState } from "react";
import { api, asClinic, SPECIES_EMOJI } from "@/lib/client";
import { fitImage } from "@/lib/upload";
import { Icon } from "./icons";
import { Button, cx, Modal, useToast } from "./ui";

type PhotoPet = {
  pet_id: number;
  name: string;
  species: string;
  photo_version?: string | number | null;
  clinic_id?: number | null;
  /** owner views: the record holding the owner's own photo (migration 016), never the clinic's */
  photo_key?: string | null;
};

/** URL of a pet's profile photo, or null when it has none. */
export const petPhotoUrl = (pet: PhotoPet) => {
  if (!pet.photo_version) return null;
  // owner portal: the owner's own photo of the animal
  if (pet.photo_key) return `/api/portal/pets/${pet.photo_key}/photo?v=${pet.photo_version}`;
  // staff: the clinic's photo
  return asClinic(`/api/pets/${pet.pet_id}/photo?v=${pet.photo_version}`, pet.clinic_id);
};

/**
 * Round pet photo (species emoji when none). `editable` adds the camera button to upload / change it and
 * a remove link under it: into the clinic's photo (staff), or — with `ownerKey` (owner portal) — into the owner's own photo of
 * that record, which no clinic sees.
 */
export function PetAvatar({ pet, size = 80, editable, ownerKey, onChanged, className }: {
  pet: PhotoPet;
  size?: number;
  editable?: boolean;
  ownerKey?: string;
  onChanged?: (version: number | string | null, key?: string | null) => void;
  className?: string;
}) {
  const toast = useToast();
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const url = petPhotoUrl(pet);

  async function upload(file: File) {
    setBusy(true);
    try {
      const fd = new FormData();
      fd.append("file", await fitImage(file, 1600), file.name);
      if (ownerKey) {
        const r = await api<{ photo_key: string; photo_version: string }>(`/portal/pets/${ownerKey}/photo`, { method: "PUT", body: fd });
        toast("อัปเดตรูปแล้ว");
        onChanged?.(r.photo_version, r.photo_key);
      } else {
        const r = await api<{ photo_version: number }>(`/pets/${pet.pet_id}/photo`, { method: "PUT", body: fd, clinic: pet.clinic_id });
        toast("อัปเดตรูปแล้ว");
        onChanged?.(r.photo_version);
      }
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
      if (input.current) input.current.value = "";
    }
  }

  async function remove() {
    setBusy(true);
    try {
      if (ownerKey) await api(`/portal/pets/${ownerKey}/photo`, { method: "DELETE" });
      else await api(`/pets/${pet.pet_id}/photo`, { method: "DELETE", clinic: pet.clinic_id });
      toast("ลบรูปแล้ว");
      onChanged?.(null, null);
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
      setConfirm(false);
    }
  }

  const photo = (
    <div className={cx("relative shrink-0", !editable && className)} style={{ width: size, height: size }}>
      <div className="size-full overflow-hidden rounded-full bg-gradient-to-br from-teal-50 to-amber-50 shadow-sm ring-4 ring-white">
        {url ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={url} alt={pet.name} className="size-full object-cover" />
        ) : (
          <span className="grid size-full place-items-center" style={{ fontSize: size * 0.5 }}>{SPECIES_EMOJI[pet.species]}</span>
        )}
        {busy && <span className="absolute inset-0 grid place-items-center rounded-full bg-white/60 text-xs text-slate-600">กำลังบันทึก…</span>}
      </div>
      {editable && (
        <>
          <button
            type="button"
            onClick={() => input.current?.click()}
            disabled={busy}
            aria-label={url ? "เปลี่ยนรูป" : "เพิ่มรูป"}
            className="absolute -bottom-0.5 -right-0.5 grid place-items-center rounded-full bg-white text-slate-600 shadow-md ring-1 ring-slate-200 hover:text-teal-700"
            style={{ width: Math.max(28, size * 0.32), height: Math.max(28, size * 0.32) }}
          >
            <Icon name="camera" size={Math.max(14, size * 0.16)} />
          </button>
          <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" className="hidden" onChange={(e) => e.target.files?.[0] && upload(e.target.files[0])} />
        </>
      )}
    </div>
  );
  if (!editable) return photo;

  return (
    <div className={cx("flex shrink-0 flex-col items-center gap-2", className)}>
      {photo}
      {url && !busy && (
        <button type="button" onClick={() => setConfirm(true)} className="text-xs text-slate-500 hover:text-rose-600 hover:underline">ลบรูป</button>
      )}
      <Modal open={confirm} onClose={() => setConfirm(false)} title={`ลบรูปของ ${pet.name}?`}
        footer={<><Button variant="secondary" onClick={() => setConfirm(false)}>ยกเลิก</Button><Button variant="danger" loading={busy} onClick={remove}>ลบรูป</Button></>}>
        <p className="text-sm text-slate-600">
          {ownerKey ? "รูปจะหายไปทั้งบนเว็บและในแอปมือถือ แล้วแสดงเป็นไอคอนชนิดสัตว์แทน" : "รูปจะหายไปจากระบบของคลินิก แล้วแสดงเป็นไอคอนชนิดสัตว์แทน"}
        </p>
      </Modal>
    </div>
  );
}
