"use client";
import { useEffect, useId, useMemo, useRef, useState } from "react";
import { fitImage } from "@/lib/upload";
import { Icon } from "./icons";
import { cx } from "./ui";

const TYPES = ["image/png", "image/jpeg", "image/webp"];
const MAX = 5 * 1024 * 1024;

/** Uploads a logo for the signed-in manager's clinic. Throws with the server's message on failure. */
export async function uploadClinicLogo(file: File): Promise<number> {
  const fd = new FormData();
  fd.set("file", await fitImage(file, 1024, "image/png"), file.name); // PNG keeps transparency
  const r = await fetch("/api/clinic/logo", { method: "PUT", body: fd });
  const data = await r.json().catch(() => null);
  if (!r.ok) throw new Error(data?.error ?? `HTTP ${r.status}`);
  return data.logo_version as number;
}

/**
 * Clinic logo picker: one drop zone (click or drag a file in) with a preview.
 * `current` = URL of the saved logo. Without a logo the PetCare logo is shown everywhere.
 */
export function ClinicLogoField({ label, optional, file, onFile, current, onRemove, busy }: {
  label: string;
  optional?: boolean;
  file: File | null;
  onFile: (f: File | null) => void;
  current?: string | null;
  onRemove?: () => void;
  busy?: boolean;
}) {
  const id = useId();
  const input = useRef<HTMLInputElement>(null);
  const [err, setErr] = useState<string | null>(null);
  const [over, setOver] = useState(false);
  const preview = useMemo(() => (file ? URL.createObjectURL(file) : null), [file]);
  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview); }, [preview]);
  const shown = preview ?? current ?? null;

  function take(f: File | null | undefined) {
    if (!f) return;
    if (!TYPES.includes(f.type)) return setErr("รองรับเฉพาะไฟล์ PNG, JPG หรือ WebP");
    if (f.size > MAX) return setErr("ไฟล์ต้องมีขนาดไม่เกิน 5 MB");
    setErr(null);
    onFile(f);
  }

  const title = busy ? "กำลังอัปโหลด…" : file ? file.name : shown ? "โลโก้ปัจจุบัน" : "เพิ่มโลโก้";
  const action = file ? { label: "เอาออก", run: () => onFile(null) } : current && onRemove ? { label: "ลบโลโก้", run: onRemove } : null;

  return (
    <div>
      <div className="mb-1 flex items-baseline justify-between gap-2">
        <label htmlFor={id} className="text-sm font-medium text-slate-700">{label}</label>
        {optional && <span className="text-xs text-slate-400">ไม่บังคับ</span>}
      </div>
      <div
        onDragOver={(e) => { e.preventDefault(); setOver(true); }}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => { e.preventDefault(); setOver(false); take(e.dataTransfer.files?.[0]); }}
        className={cx(
          "flex items-center gap-3 rounded-lg border border-dashed p-2.5 transition-colors",
          over ? "border-teal-500 bg-teal-50" : err ? "border-rose-300 bg-rose-50/40" : "border-slate-300 bg-slate-50/60 hover:border-teal-400",
        )}
      >
        <div className="grid size-12 shrink-0 place-items-center overflow-hidden rounded-lg bg-white ring-1 ring-slate-200">
          {/* eslint-disable-next-line @next/next/no-img-element -- local preview / API-served image */}
          {shown ? <img src={shown} alt="" className="size-full object-contain p-1" /> : <Icon name="plus" size={20} className="text-slate-400" />}
        </div>
        <div className="min-w-0 flex-1">
          <p className="truncate text-sm font-medium text-slate-800">{title}</p>
          <p className="text-xs text-slate-500">ลากไฟล์มาวาง หรือ{" "}
            <button type="button" disabled={busy} onClick={() => input.current?.click()} className="font-medium text-teal-700 hover:underline disabled:opacity-50">
              {shown ? "เลือกไฟล์ใหม่" : "เลือกไฟล์"}
            </button>
          </p>
        </div>
        {action && !busy && (
          <button type="button" onClick={action.run} className="shrink-0 rounded-md px-2 py-1 text-xs text-slate-500 hover:bg-white hover:text-rose-600">{action.label}</button>
        )}
        <input id={id} ref={input} type="file" accept={TYPES.join(",")} className="sr-only" onChange={(e) => { take(e.target.files?.[0]); e.target.value = ""; }} />
      </div>
      <p className={cx("mt-1 text-xs", err ? "text-rose-600" : "text-slate-500")}>
        {err ?? "PNG, JPG หรือ WebP ไม่เกิน 5 MB · รูปสี่เหลี่ยมจัตุรัสดูดีที่สุด · ถ้าไม่ใส่ จะใช้โลโก้ PetCare"}
      </p>
    </div>
  );
}
