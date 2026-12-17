"use client";
import { useState } from "react";
import { api } from "@/lib/client";
import { PRIVACY_UPDATED_TH } from "@/lib/privacy";
import { Icon } from "./icons";
import { Button, ErrorBox } from "./ui";

// PDPA: accepting the privacy notice (sign-up checkbox, or the prompt for existing accounts) and the
// separate consent to AI slip reading. The notice itself is the public page /privacy.

const PolicyLink = ({ children = "นโยบายความเป็นส่วนตัว" }: { children?: string }) => (
  <a href="/privacy" target="_blank" rel="noopener" className="font-medium text-teal-700 underline-offset-2 hover:underline">{children}</a>
);

/** Required checkbox under each sign-up form. `clinic` adds the data-processing terms for clinics. */
export function PrivacyCheckbox({ checked, onChange, clinic }: { checked: boolean; onChange: (v: boolean) => void; clinic?: boolean }) {
  return (
    <label className="flex items-start gap-2.5 rounded-lg bg-slate-50 px-3 py-2.5 text-sm text-slate-700 ring-1 ring-slate-200">
      <input type="checkbox" required className="mt-0.5 size-4 shrink-0 accent-teal-600" checked={checked} onChange={(e) => onChange(e.target.checked)} />
      <span>
        ฉันได้อ่านและยอมรับ <PolicyLink />
        {clinic
          ? <> รวมถึงข้อ 10 การประมวลผลข้อมูลลูกค้าของคลินิกโดย PetCare แทนคลินิก ในนามของคลินิกที่สมัคร</>
          : <> ซึ่งอธิบายข้อมูลที่เก็บ วัตถุประสงค์ ผู้ให้บริการที่ได้รับข้อมูล และสิทธิของฉัน</>}
      </span>
    </label>
  );
}

/** Full-screen prompt for an account that has not accepted the current notice (existing accounts, or after a change). */
export function PrivacyGate({ name, isNew, onAccepted, onLogout }: { name: string; isNew: boolean; onAccepted: () => void; onLogout: () => void }) {
  const [ok, setOk] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  async function accept() {
    setBusy(true);
    setErr(null);
    try {
      await api("/auth/consent", { body: { privacy: true } });
      onAccepted();
    } catch (e) {
      setErr((e as Error).message);
      setBusy(false);
    }
  }
  return (
    <div className="grid min-h-screen place-items-center bg-slate-50 px-4 py-10">
      <div className="w-full max-w-lg space-y-5 rounded-2xl bg-white p-6 shadow-sm ring-1 ring-slate-200 sm:p-8">
        <div className="grid size-12 place-items-center rounded-xl bg-teal-50 text-teal-600"><Icon name="alert" size={24} /></div>
        <div className="space-y-2">
          <h1 className="text-xl font-semibold text-slate-900">{isNew ? "นโยบายความเป็นส่วนตัว" : "นโยบายความเป็นส่วนตัวมีการปรับปรุง"}</h1>
          <p className="text-sm leading-6 text-slate-600">
            สวัสดีคุณ{name} — ก่อนใช้งานต่อ กรุณาอ่าน <PolicyLink>{`นโยบายความเป็นส่วนตัว (ฉบับ ${PRIVACY_UPDATED_TH})`}</PolicyLink> ซึ่งอธิบายว่า PetCare
            เก็บข้อมูลอะไร ใช้ทำอะไร ส่งให้ผู้ให้บริการรายใด และคุณมีสิทธิอะไรบ้างตาม PDPA
          </p>
        </div>
        <ErrorBox error={err} />
        <PrivacyCheckbox checked={ok} onChange={setOk} />
        <div className="flex flex-wrap items-center justify-between gap-3">
          <button onClick={onLogout} className="text-sm text-slate-500 hover:text-slate-800">
            ออกจากระบบ
          </button>
          <Button loading={busy} disabled={!ok} onClick={accept}>ยอมรับและใช้งานต่อ</Button>
        </div>
        <p className="text-xs text-slate-500">ถ้าไม่ยอมรับ คุณขอให้ลบบัญชีและข้อมูลได้ตามช่องทางในนโยบาย</p>
      </div>
    </div>
  );
}

/** Asked once before the first slip scan: the photo goes to an AI provider abroad. */
export function AiScanConsent({ provider, onAnswer }: { provider: string | null | undefined; onAnswer: (yes: boolean) => void }) {
  const who = provider === "gemini" ? "Google (Gemini)" : "Anthropic (Claude)";
  return (
    <div className="space-y-3 rounded-xl bg-sky-50 p-4 text-sm text-slate-700 ring-1 ring-sky-200">
      <p className="font-semibold text-sky-900">ขอความยินยอมให้ AI อ่านรูปใบนัด</p>
      <ul className="list-disc space-y-1 pl-5">
        <li>รูปใบนัดจะถูกส่งไปให้ <b>{who}</b> อ่าน ซึ่งประมวลผลที่ต่างประเทศ (ส่วนใหญ่สหรัฐอเมริกา) และอาจเก็บไว้ตามนโยบายของผู้ให้บริการ</li>
        <li>ในรูปอาจมีชื่อคุณ ชื่อสัตว์ HN และเบอร์คลินิก — ระบบลบข้อมูลแฝงในรูป (เช่น GPS) ก่อนส่ง</li>
        <li>ไม่ยินยอมก็บันทึกนัดได้ตามปกติ (แนบรูปและกรอกเอง) · ถอนความยินยอมได้ที่หน้าตั้งค่าบัญชี</li>
      </ul>
      <p className="text-xs">อ่านเพิ่มเติม: <PolicyLink /> ข้อ 4</p>
      <div className="flex flex-wrap justify-end gap-2">
        <Button size="sm" variant="secondary" onClick={() => onAnswer(false)}>ไม่ยินยอม — แนบรูปอย่างเดียว</Button>
        <Button size="sm" onClick={() => onAnswer(true)}>ยินยอม แล้วเลือกรูป</Button>
      </div>
    </div>
  );
}
