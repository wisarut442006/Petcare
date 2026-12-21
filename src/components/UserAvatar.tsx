"use client";
import { useRef, useState } from "react";
import { api } from "@/lib/client";
import { fitImage } from "@/lib/upload";
import { Icon } from "./icons";
import { Button, Modal, useToast } from "./ui";

/**
 * The signed-in pet owner's own profile photo (their initial when none). It belongs to the account and
 * no clinic sees it. `onChanged` makes it editable: a camera button to add / change it, and a remove link.
 */
export function UserAvatar({ name, version, size = 36, onChanged }: {
  name: string;
  version?: string | number | null;
  size?: number;
  onChanged?: (version: string | null) => void;
}) {
  const toast = useToast();
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(false);

  async function run(action: () => Promise<string | null>, done: string) {
    setBusy(true);
    try {
      onChanged?.(await action());
      toast(done);
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
      setConfirm(false);
      if (input.current) input.current.value = "";
    }
  }
  const upload = (file: File) =>
    run(async () => {
      const fd = new FormData();
      fd.append("file", await fitImage(file, 1600), file.name);
      return (await api<{ avatar_version: string }>("/portal/avatar", { method: "PUT", body: fd })).avatar_version;
    }, "อัปเดตรูปโปรไฟล์แล้ว");
  const remove = () =>
    run(async () => {
      await api("/portal/avatar", { method: "DELETE" });
      return null;
    }, "ลบรูปโปรไฟล์แล้ว");

  const photo = (
    <div className="relative shrink-0" style={{ width: size, height: size }}>
      <div className="grid size-full place-items-center overflow-hidden rounded-full bg-teal-600 font-bold text-white" style={{ fontSize: size * 0.38 }}>
        {version ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={`/api/portal/avatar?v=${version}`} alt={name} className="size-full object-cover" />
        ) : (
          name.charAt(0)
        )}
      </div>
      {onChanged && (
        <button
          type="button"
          onClick={() => input.current?.click()}
          disabled={busy}
          aria-label={version ? "เปลี่ยนรูปโปรไฟล์" : "เพิ่มรูปโปรไฟล์"}
          className="absolute -bottom-0.5 -right-0.5 grid size-8 place-items-center rounded-full bg-white text-slate-600 shadow-md ring-1 ring-slate-200 hover:text-teal-700"
        >
          <Icon name="camera" size={16} />
        </button>
      )}
    </div>
  );
  if (!onChanged) return photo;

  return (
    <div className="flex shrink-0 flex-col items-center gap-1.5">
      {photo}
      {busy ? (
        <span className="text-xs text-slate-500">กำลังบันทึก…</span>
      ) : version ? (
        <button type="button" onClick={() => setConfirm(true)} className="text-xs text-slate-500 hover:text-rose-600 hover:underline">ลบรูป</button>
      ) : null}
      <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" className="hidden" onChange={(e) => e.target.files?.[0] && upload(e.target.files[0])} />
      <Modal open={confirm} onClose={() => setConfirm(false)} title="ลบรูปโปรไฟล์?"
        footer={<><Button variant="secondary" onClick={() => setConfirm(false)}>ยกเลิก</Button><Button variant="danger" loading={busy} onClick={remove}>ลบรูป</Button></>}>
        <p className="text-sm text-slate-600">รูปจะหายไปทั้งบนเว็บและในแอปมือถือ แล้วแสดงเป็นตัวอักษรแรกของชื่อแทน</p>
      </Modal>
    </div>
  );
}
