"use client";
import { useRef, useState } from "react";
import { api, asClinic, SPECIES_EMOJI } from "@/lib/client";
import { Icon } from "./icons";
import { cx, useToast } from "./ui";

/** URL of a pet's profile photo, or null when it has none. */
export const petPhotoUrl = (pet: { pet_id: number; photo_version?: string | number | null; clinic_id?: number | null }) =>
  // a pet from the owner portal's combined list carries its clinic: the photo is read from there
  pet.photo_version ? asClinic(`/api/pets/${pet.pet_id}/photo?v=${pet.photo_version}`, pet.clinic_id) : null;

/** Round pet photo (species emoji when none). `editable` adds the camera button to upload / change it. */
export function PetAvatar({ pet, size = 80, editable, onChanged, className }: {
  pet: { pet_id: number; name: string; species: string; photo_version?: string | number | null; clinic_id?: number | null };
  size?: number;
  editable?: boolean;
  onChanged?: (version: number | null) => void;
  className?: string;
}) {
  const toast = useToast();
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const url = petPhotoUrl(pet);

  async function upload(file: File) {
    setBusy(true);
    try {
      const fd = new FormData();
      fd.append("file", file);
      const r = await api<{ photo_version: number }>(`/pets/${pet.pet_id}/photo`, { method: "PUT", body: fd, clinic: pet.clinic_id });
      toast("อัปเดตรูปแล้ว");
      onChanged?.(r.photo_version);
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
      if (input.current) input.current.value = "";
    }
  }

  return (
    <div className={cx("relative shrink-0", className)} style={{ width: size, height: size }}>
      <div className="size-full overflow-hidden rounded-full bg-gradient-to-br from-teal-50 to-amber-50 shadow-sm ring-4 ring-white">
        {url ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={url} alt={pet.name} className="size-full object-cover" />
        ) : (
          <span className="grid size-full place-items-center" style={{ fontSize: size * 0.5 }}>{SPECIES_EMOJI[pet.species]}</span>
        )}
        {busy && <span className="absolute inset-0 grid place-items-center rounded-full bg-white/60 text-xs text-slate-600">กำลังอัปโหลด…</span>}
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
}
