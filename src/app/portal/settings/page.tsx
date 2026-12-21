"use client";
import { useState } from "react";
import { logout, usePatchMe } from "@/components/auth";
import { GoogleLogo } from "@/components/AuthLayout";
import { Badge, Button, cx, ErrorBox, Field, Input, Loading, Modal, useToast } from "@/components/ui";
import { UserAvatar } from "@/components/UserAvatar";
import { api, fmtDateTime, useApi } from "@/lib/client";
import { PRIVACY_EMAIL, PRIVACY_UPDATED_TH } from "@/lib/privacy";
import { Switch } from "../parts";

export default function PortalSettings() {
  const toast = useToast();
  const patchMe = usePatchMe();
  const { data, error, setData } = useApi<any>("/portal/settings");
  const [editProfile, setEditProfile] = useState(false);
  const [pw, setPw] = useState(false);
  const consent = useApi<{ ai_scan_consent: boolean; privacy_version: string | null }>("/auth/consent");
  async function setAiConsent(v: boolean) {
    try {
      consent.setData(await api("/auth/consent", { body: { ai_scan: v } }));
      toast(v ? "ยินยอมให้ AI อ่านรูปใบนัดแล้ว" : "ถอนความยินยอมแล้ว — จะไม่ส่งรูปใบนัดให้ AI อีก");
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  // the sidebar shows the same photo, so it is updated there too
  function avatarChanged(avatar_version: string | null) {
    setData({ ...data, profile: { ...data.profile, avatar_version } });
    patchMe({ avatar_version });
  }

  async function savePrefs(patch: Record<string, unknown>) {
    const before = data;
    setData({ ...data, prefs: { ...data.prefs, ...patch } }); // optimistic
    try {
      setData(await api("/portal/settings", { method: "PATCH", body: { prefs: patch } }));
    } catch (e) {
      setData(before);
      toast((e as Error).message, "err");
    }
  }

  if (error) return <ErrorBox error={error} />;
  if (!data) return <Loading />;
  const p = data.prefs;
  const remindersOff = !p.appointment_reminder;

  return (
    <div className="grid gap-6 lg:grid-cols-2 lg:items-start">
      <div className="space-y-6">
        {/* profile */}
        <Section title="ข้อมูลส่วนตัว">
          <div className="flex items-center gap-4 p-5">
            <UserAvatar name={data.profile.full_name} version={data.profile.avatar_version} size={80} onChanged={avatarChanged} />
            <dl className="grid min-w-0 flex-1 gap-x-6 gap-y-1 text-sm sm:grid-cols-2">
              <div className="sm:col-span-2"><dt className="text-xs text-slate-500">ชื่อ-นามสกุล</dt><dd className="truncate font-semibold text-slate-900">{data.profile.full_name}</dd></div>
              <div className="min-w-0"><dt className="text-xs text-slate-500">อีเมล</dt><dd className="truncate text-slate-700">{data.profile.email}</dd></div>
              <div><dt className="text-xs text-slate-500">เบอร์โทร</dt><dd className="text-slate-700">{data.profile.phone ?? "-"}</dd></div>
            </dl>
            <Button size="sm" variant="secondary" onClick={() => setEditProfile(true)}>แก้ไข</Button>
          </div>
        </Section>

        {/* clinics */}
        <Section title="คลินิกที่ผูกไว้">
          {!data.clinics.length ? (
            <p className="px-5 py-4 text-sm text-slate-500">ยังไม่ได้ผูกกับคลินิก — แจ้งอีเมลหรือเบอร์โทรนี้ที่เคาน์เตอร์คลินิก</p>
          ) : (
            <ul className="divide-y divide-slate-100">
              {data.clinics.map((c: any) => {
                return (
                  <li key={c.clinic_id} className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
                    <div className="min-w-0">
                      <p className="truncate font-medium text-slate-900">{c.clinic_name}</p>
                      <p className="text-xs text-slate-500">{c.province ?? ""} · เลขทะเบียน {c.hn}</p>
                    </div>
                  </li>
                );
              })}
            </ul>
          )}
        </Section>

        {/* security */}
        <Section title="ความปลอดภัย">
          <ul className="divide-y divide-slate-100">
            <li className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
              <span className="text-slate-800">{data.profile.has_password ? "รหัสผ่าน" : "ยังไม่ได้ตั้งรหัสผ่าน (เข้าด้วย Google)"}</span>
              <Button size="sm" variant="secondary" onClick={() => setPw(true)}>{data.profile.has_password ? "เปลี่ยนรหัสผ่าน" : "ตั้งรหัสผ่าน"}</Button>
            </li>
            <li className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
              <span className="flex items-center gap-2.5 text-slate-800"><GoogleLogo /> บัญชี Google</span>
              <Badge tone={data.profile.google_linked ? "emerald" : "slate"}>{data.profile.google_linked ? "เชื่อมแล้ว" : "ยังไม่เชื่อม"}</Badge>
            </li>
            <li className="flex items-center justify-between gap-3 px-5 py-3 text-sm">
              <span className="text-slate-800">ออกจากระบบในเครื่องนี้</span>
              <Button size="sm" variant="ghost" icon="logout" className="text-rose-600" onClick={logout}>ออกจากระบบ</Button>
            </li>
          </ul>
        </Section>
      </div>

      {/* notifications */}
      <Section title="การแจ้งเตือน">
        <div className="divide-y divide-slate-100 px-5">
          <Switch label="อัปเดตนัดหมาย" hint="เมื่อคลินิกยืนยัน ยกเลิก หรือสร้างนัดให้" checked={p.appointment_updates} onChange={(v) => savePrefs({ appointment_updates: v })} />
          <Switch label="เตือนก่อนถึงนัด" hint="เฉพาะนัดที่คลินิกยืนยันแล้ว" checked={p.appointment_reminder} onChange={(v) => savePrefs({ appointment_reminder: v })} />
          <div className={cx("flex items-center justify-between gap-4 py-3", remindersOff && "opacity-50")}>
            <span className="text-sm font-medium text-slate-900">เตือนล่วงหน้า</span>
            <div className="inline-flex rounded-lg bg-slate-100 p-1">
              {[24, 3].map((h) => (
                <button key={h} disabled={remindersOff} onClick={() => savePrefs({ reminder_hours: h })}
                  className={cx("rounded-md px-3 py-1 text-sm font-medium", p.reminder_hours === h ? "bg-white text-teal-700 shadow-sm" : "text-slate-600")}>
                  {h === 24 ? "1 วัน" : "3 ชม."}
                </button>
              ))}
            </div>
          </div>
          <Switch label="เตือนวัคซีน" hint="เมื่อใกล้ถึงกำหนด (ตามที่คลินิกตั้งไว้ ปกติ 7 วัน) หรือเลยกำหนด" checked={p.vaccine_reminder} onChange={(v) => savePrefs({ vaccine_reminder: v })} />
          <Switch label="ส่งเตือนทางอีเมลด้วย" hint={`อัปเดตนัด เตือนนัด และเตือนวัคซีน ไปที่ ${data.profile.email}`} checked={p.email} onChange={(v) => savePrefs({ email: v })} />
          <Switch label="ส่งแจ้งเตือนเข้ามือถือ" hint="สำหรับแอปมือถือ · รายการในเว็บยังเก็บไว้เสมอ" checked={p.push} onChange={(v) => savePrefs({ push: v })} />
        </div>
      </Section>

      <Section title="ความเป็นส่วนตัว">
        <div className="divide-y divide-slate-100 px-5">
          <Switch label="ให้ AI อ่านรูปใบนัด" hint="รูปใบนัดถูกส่งไปให้ผู้ให้บริการ AI ที่ต่างประเทศอ่าน เพื่อกรอกฟอร์มให้อัตโนมัติ · ปิดเพื่อถอนความยินยอม (ยังแนบรูปและกรอกเองได้)"
            checked={!!consent.data?.ai_scan_consent} onChange={setAiConsent} />
          <div className="space-y-1 py-4 text-sm text-slate-600">
            <p>
              ยอมรับ<a href="/privacy" target="_blank" rel="noopener" className="font-medium text-teal-700 hover:underline">นโยบายความเป็นส่วนตัว</a>
              {" "}ฉบับ {PRIVACY_UPDATED_TH}{data.profile.privacy_accepted_at ? ` เมื่อ ${fmtDateTime(data.profile.privacy_accepted_at)}` : ""}
            </p>
            <p>ขอสำเนาข้อมูล ขอแก้ไข หรือขอลบบัญชีและข้อมูลทั้งหมด: {PRIVACY_EMAIL ? <a href={`mailto:${PRIVACY_EMAIL}`} className="font-medium text-teal-700 hover:underline">{PRIVACY_EMAIL}</a> : "ดูช่องทางในนโยบาย"} (ส่งจากอีเมลที่ใช้สมัคร)</p>
          </div>
        </div>
      </Section>

      <ProfileModal open={editProfile} profile={data.profile} onClose={() => setEditProfile(false)} onSaved={(d) => { setData(d); patchMe({ full_name: d.profile.full_name, phone: d.profile.phone }); setEditProfile(false); }} />
      <PasswordModal open={pw} hasPassword={data.profile.has_password} onClose={() => setPw(false)} onSaved={() => { setPw(false); setData({ ...data, profile: { ...data.profile, has_password: true } }); }} />
    </div>
  );
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="overflow-hidden rounded-xl bg-white shadow-sm ring-1 ring-slate-200/80">
      <h3 className="border-b border-slate-100 px-5 py-3.5 font-semibold text-slate-900">{title}</h3>
      {children}
    </section>
  );
}

function ProfileModal({ open, profile, onClose, onSaved }: { open: boolean; profile: any; onClose: () => void; onSaved: (d: any) => void }) {
  const toast = useToast();
  const [f, setF] = useState<{ full_name: string; phone: string } | null>(null);
  const v = f ?? { full_name: profile.full_name, phone: profile.phone ?? "" };
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  async function save() {
    setBusy(true);
    setErr(null);
    try {
      const d = await api("/portal/settings", { method: "PATCH", body: v });
      toast("บันทึกแล้ว");
      setF(null);
      onSaved(d);
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={open} onClose={() => { setF(null); onClose(); }} title="แก้ไขข้อมูลส่วนตัว"
      footer={<><Button variant="secondary" onClick={() => { setF(null); onClose(); }}>ยกเลิก</Button><Button loading={busy} onClick={save}>บันทึก</Button></>}>
      <div className="space-y-4">
        <ErrorBox error={err} />
        <Field label="ชื่อ-นามสกุล"><Input value={v.full_name} onChange={(e) => setF({ ...v, full_name: e.target.value })} /></Field>
        <Field label="เบอร์โทรศัพท์"><Input value={v.phone} onChange={(e) => setF({ ...v, phone: e.target.value })} inputMode="tel" /></Field>
        <Field label="อีเมล (ใช้เข้าสู่ระบบ แก้ไขไม่ได้)"><Input value={profile.email} disabled /></Field>
        <p className="text-xs text-slate-500">ข้อมูลที่คลินิกบันทึกไว้ (ทะเบียนเจ้าของของแต่ละคลินิก) แก้ได้ที่เคาน์เตอร์คลินิก</p>
      </div>
    </Modal>
  );
}

function PasswordModal({ open, hasPassword, onClose, onSaved }: { open: boolean; hasPassword: boolean; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [f, setF] = useState({ current: "", next: "", confirm: "" });
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const close = () => {
    setF({ current: "", next: "", confirm: "" });
    setErr(null);
    onClose();
  };
  async function save() {
    if (f.next !== f.confirm) return setErr("รหัสผ่านใหม่ทั้งสองช่องไม่ตรงกัน");
    setBusy(true);
    setErr(null);
    try {
      await api("/auth/change-password", { body: { current_password: f.current, new_password: f.next } });
      toast("เปลี่ยนรหัสผ่านแล้ว อุปกรณ์อื่นถูกออกจากระบบ");
      setF({ current: "", next: "", confirm: "" });
      onSaved();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={open} onClose={close} title={hasPassword ? "เปลี่ยนรหัสผ่าน" : "ตั้งรหัสผ่าน"}
      footer={<><Button variant="secondary" onClick={close}>ยกเลิก</Button><Button loading={busy} onClick={save}>บันทึก</Button></>}>
      <div className="space-y-4">
        <ErrorBox error={err} />
        {hasPassword && <Field label="รหัสผ่านปัจจุบัน"><Input type="password" autoComplete="current-password" value={f.current} onChange={(e) => setF({ ...f, current: e.target.value })} /></Field>}
        <Field label="รหัสผ่านใหม่" hint="อย่างน้อย 8 ตัว มีทั้งตัวอักษรและตัวเลข"><Input type="password" autoComplete="new-password" value={f.next} onChange={(e) => setF({ ...f, next: e.target.value })} /></Field>
        <Field label="ยืนยันรหัสผ่านใหม่"><Input type="password" autoComplete="new-password" value={f.confirm} onChange={(e) => setF({ ...f, confirm: e.target.value })} /></Field>
      </div>
    </Modal>
  );
}
