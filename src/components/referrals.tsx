"use client";
import QRCode from "qrcode";
import { useEffect, useState } from "react";
import { MEDIA_CATEGORY } from "@/lib/medical";
import { api, fmtDate, fmtDateTime, REFERRAL_STATUS, SEX_LABEL, SPECIES_EMOJI, SPECIES_LABEL, useApi } from "@/lib/client";
import { Icon } from "./icons";
import { Badge, Button, Card, Empty, Modal, useToast } from "./ui";

export function ReferralStatus({ status }: { status: string }) {
  const s = REFERRAL_STATUS[status] ?? { label: status, tone: "slate" as const };
  return <Badge tone={s.tone}>{s.label}</Badge>;
}

/** The code + QR of a freshly issued referral, with the PDF link. */
export function ReferralCodeCard({ r }: { r: { referral_id: number; code: string; expires_at: string; verify_url: string } }) {
  const [svg, setSvg] = useState("");
  useEffect(() => {
    QRCode.toString(r.verify_url, { type: "svg", margin: 1, errorCorrectionLevel: "M" }).then(setSvg);
  }, [r.verify_url]);
  return (
    <div className="space-y-4 text-center">
      <div className="mx-auto size-40 rounded-xl bg-white p-2 ring-1 ring-slate-200 [&>svg]:size-full" dangerouslySetInnerHTML={{ __html: svg }} />
      <div>
        <p className="text-xs text-slate-500">รหัสใบส่งตัว</p>
        <p className="font-mono text-3xl font-bold tracking-widest text-slate-900">{r.code}</p>
        <p className="mt-1 text-xs text-slate-500">ใช้ได้ถึง {fmtDate(r.expires_at)} · ใช้ได้ครั้งเดียว</p>
      </div>
      <p className="text-sm text-slate-600">นำรหัสหรือ PDF นี้ไปยื่นที่คลินิกใหม่ คลินิกที่ใช้ระบบเรากรอกรหัสแล้วรับประวัติได้ทันที คลินิกอื่นอ่านจาก PDF ได้เลย</p>
      <a href={`/api/referrals/${r.referral_id}/pdf`} target="_blank" rel="noopener"
        className="inline-flex h-10 items-center gap-1.5 rounded-lg bg-teal-600 px-4 text-sm font-medium text-white hover:bg-teal-700">
        <Icon name="download" size={16} /> เปิด / ดาวน์โหลด PDF
      </a>
    </div>
  );
}

/** Read-only view of a referral snapshot ("รับมาจาก…"). `fileUrl(n, thumb)` serves its images. */
export function SnapshotView({ s, fileUrl }: { s: any; fileUrl: (n: number, thumb: boolean) => string }) {
  const p = s.pet;
  return (
    <div className="space-y-4 text-sm">
      <div className="flex items-start gap-3">
        <div className="grid size-12 shrink-0 place-items-center rounded-xl bg-teal-50 text-2xl">{SPECIES_EMOJI[p.species]}</div>
        <div className="min-w-0">
          <p className="font-semibold text-slate-900">{p.name} <span className="font-normal text-slate-500">· {SPECIES_LABEL[p.species]} · {p.breed ?? "-"} · {SEX_LABEL[p.sex] ?? "-"}</span></p>
          <p className="text-xs text-slate-500">วันเกิด {fmtDate(p.birth_date)} · {p.weight_kg ? `${p.weight_kg} กก.` : "-"} · ไมโครชิป {p.microchip ?? "-"}</p>
          <p className="text-xs text-slate-500">เจ้าของ {s.owner.full_name} · {s.owner.phone}</p>
        </div>
      </div>
      {p.allergies && <p className="rounded-lg bg-rose-50 px-3 py-2 text-rose-700 ring-1 ring-rose-200"><b>แพ้ยา / ข้อควรระวัง:</b> {p.allergies}</p>}

      <section>
        <h4 className="mb-1.5 font-semibold text-slate-800">ประวัติการรักษา ({s.visits.length})</h4>
        {!s.visits.length && <p className="text-slate-400">ไม่มี</p>}
        <ul className="space-y-2">
          {s.visits.map((v: any, i: number) => (
            <li key={i} className="rounded-lg bg-slate-50 px-3 py-2 ring-1 ring-slate-200">
              <p className="font-medium text-slate-900">{fmtDate(v.visit_date)} · {v.diagnosis ?? v.chief_complaint ?? "-"} <span className="text-xs font-normal text-slate-500">{v.doctor_name ?? ""}</span></p>
              {[["อาการ", v.symptoms], ["ตรวจร่างกาย", v.examination], ["หัตถการ", v.procedures], ["แผนการรักษา", v.plan], ["คำแนะนำ", v.advice]]
                .filter(([, x]) => x)
                .map(([k, x]) => <p key={k} className="text-slate-600"><span className="text-slate-500">{k}:</span> {x}</p>)}
              {v.prescriptions?.length > 0 && (
                <p className="text-slate-600"><span className="text-slate-500">ยา:</span> {v.prescriptions.map((x: any) => `${x.name} × ${x.quantity} ${x.unit}${x.dosage ? ` (${x.dosage})` : ""}`).join("; ")}</p>
              )}
            </li>
          ))}
        </ul>
      </section>

      <section>
        <h4 className="mb-1.5 font-semibold text-slate-800">วัคซีน ({s.vaccinations.length})</h4>
        {!s.vaccinations.length && <p className="text-slate-400">ไม่มี</p>}
        <ul className="divide-y divide-slate-100">
          {s.vaccinations.map((v: any, i: number) => (
            <li key={i} className="flex justify-between gap-2 py-1.5">
              <span>{fmtDate(v.vaccinated_at)} · {v.vaccine_name} (เข็มที่ {v.dose_no})</span>
              {v.next_due_date && <span className="text-xs text-slate-500">ถัดไป {fmtDate(v.next_due_date)}</span>}
            </li>
          ))}
        </ul>
      </section>

      {s.files.length > 0 && (
        <section>
          <h4 className="mb-1.5 font-semibold text-slate-800">รูป / ผลตรวจ ({s.files.length})</h4>
          <div className="grid grid-cols-3 gap-2 sm:grid-cols-4">
            {s.files.map((f: any) => (
              <a key={f.n} href={fileUrl(f.n, false)} target="_blank" rel="noopener" className="overflow-hidden rounded-lg ring-1 ring-slate-200">
                <div className="aspect-square bg-slate-100">
                  {f.has_thumb ? (
                    // eslint-disable-next-line @next/next/no-img-element
                    <img src={fileUrl(f.n, true)} alt={f.label ?? ""} loading="lazy" className="size-full object-cover" />
                  ) : (
                    <span className="grid size-full place-items-center text-xs font-semibold text-slate-500">{f.mime === "application/pdf" ? "PDF" : "ไฟล์"}</span>
                  )}
                </div>
                <p className="truncate px-1.5 py-1 text-xs text-slate-700">{f.label ?? MEDIA_CATEGORY[f.category]?.label} · {fmtDate(f.taken_at)}</p>
              </a>
            ))}
          </div>
        </section>
      )}
    </div>
  );
}

/** Staff pet page: issue a referral (path B). */
export function IssueReferralButton({ petId, petName }: { petId: number; petName: string }) {
  const toast = useToast();
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [issued, setIssued] = useState<any>(null);
  async function issue() {
    setBusy(true);
    try {
      setIssued(await api("/referrals", { body: { pet_id: petId } }));
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  const close = () => {
    setOpen(false);
    setIssued(null);
  };
  return (
    <>
      <Button variant="secondary" size="sm" icon="arrowRight" onClick={() => setOpen(true)}>ออกใบส่งตัว</Button>
      <Modal open={open} onClose={close} title={`ออกใบส่งตัว — ${petName}`}
        footer={issued ? <Button onClick={close}>เสร็จ</Button> : <><Button variant="secondary" onClick={close}>ยกเลิก</Button><Button loading={busy} onClick={issue}>ออกใบส่งตัว</Button></>}>
        {issued ? <ReferralCodeCard r={issued} /> : (
          <div className="space-y-2 text-sm text-slate-600">
            <p>ระบบจะสร้าง PDF สรุปประวัติ ณ ตอนนี้ พร้อมรหัส 8 ตัวและ QR ใช้ได้ 30 วัน รับได้ครั้งเดียว</p>
            <ul className="list-disc space-y-1 pl-5">
              <li>มีประวัติการรักษา ยา วัคซีน ประวัติแพ้ยา และรูปที่ตั้งให้เจ้าของเห็น</li>
              <li><b>ไม่มี</b>ราคา บิล บันทึกภายใน และบันทึกการทำงานของแพทย์</li>
              <li>ถ้าเจ้าของมีบัญชีในแอปที่ผูกกับคลินิก ใบส่งตัวจะเด้งเข้าแอปให้ทันที</li>
              <li>คลินิกยังเก็บประวัติเดิมไว้ครบ (เป็นการคัดลอก)</li>
            </ul>
          </div>
        )}
      </Modal>
    </>
  );
}

/** Staff pet page: history received from other clinics (read-only). */
export function ImportedHistory({ petId }: { petId: number }) {
  const { data } = useApi<any[]>(`/pets/${petId}/imported`);
  const [open, setOpen] = useState<any>(null);
  if (!data?.length) return null;
  return (
    <Card title="ประวัติที่รับมาจากคลินิกอื่น" pad={false}>
      <ul className="divide-y divide-slate-100">
        {data.map((r) => (
          <li key={r.referral_id} className="flex flex-wrap items-center justify-between gap-2 px-5 py-3 text-sm">
            <div>
              <p className="font-medium text-slate-900"><Badge tone="violet">รับมาจาก {r.source_clinic_name}</Badge></p>
              <p className="mt-1 text-xs text-slate-500">รับเมื่อ {fmtDateTime(r.decided_at)} · รหัส {r.code} · รักษา {r.snapshot.visits.length} ครั้ง · วัคซีน {r.snapshot.vaccinations.length} · รูป {r.snapshot.files.length}</p>
            </div>
            <div className="flex gap-2">
              <Button size="sm" variant="secondary" onClick={() => setOpen(r)}>ดูประวัติ</Button>
              <a href={`/api/referrals/${r.referral_id}/pdf`} target="_blank" rel="noopener" className="inline-flex h-8 items-center rounded-lg px-3 text-sm text-teal-700 ring-1 ring-slate-200 hover:bg-slate-50">PDF</a>
            </div>
          </li>
        ))}
      </ul>
      <Modal open={!!open} onClose={() => setOpen(null)} wide title={open ? `รับมาจาก ${open.source_clinic_name} (แก้ไขไม่ได้)` : ""}>
        {open && <SnapshotView s={open.snapshot} fileUrl={(n, t) => `/api/referrals/${open.referral_id}/files/${n}${t ? "?variant=thumb" : ""}`} />}
      </Modal>
    </Card>
  );
}

/** Notification list (staff header + owner portal). */
export function NotificationBell({ light }: { light?: boolean }) {
  const { data, reload } = useApi<{ unread: number; items: any[] }>("/notifications");
  const [open, setOpen] = useState(false);
  useEffect(() => {
    const t = setInterval(reload, 60_000);
    return () => clearInterval(t);
  }, [reload]);
  async function readAll() {
    await api("/notifications", { body: {} }).catch(() => null);
    reload();
  }
  return (
    <>
      <button onClick={() => setOpen(true)} aria-label="การแจ้งเตือน"
        className={light ? "relative rounded-lg p-1.5 text-teal-50 hover:bg-white/10" : "relative rounded-md p-1.5 text-slate-600 hover:bg-slate-100"}>
        <Icon name="bell" size={20} />
        {!!data?.unread && <span className="absolute -right-0.5 -top-0.5 grid min-w-4 place-items-center rounded-full bg-rose-500 px-1 text-[10px] font-bold text-white">{data.unread > 9 ? "9+" : data.unread}</span>}
      </button>
      <Modal open={open} onClose={() => setOpen(false)} title="การแจ้งเตือน"
        footer={<><Button variant="ghost" onClick={readAll} disabled={!data?.unread}>อ่านทั้งหมดแล้ว</Button><Button variant="secondary" onClick={() => setOpen(false)}>ปิด</Button></>}>
        {!data?.items.length ? <Empty text="ยังไม่มีการแจ้งเตือน" icon="bell" /> : (
          <ul className="-mx-5 divide-y divide-slate-100">
            {data.items.map((n) => (
              <li key={n.notification_id}>
                <a
                  href={n.link ?? "#"}
                  onClick={() => api("/notifications", { body: { ids: [n.notification_id] } }).catch(() => null)}
                  className={`block px-5 py-3 text-sm hover:bg-slate-50 ${n.read_at ? "" : "bg-teal-50/60"}`}
                >
                  <p className="font-medium text-slate-900">{n.title}</p>
                  {n.body && <p className="text-slate-600">{n.body}</p>}
                  <p className="mt-0.5 text-xs text-slate-400">{fmtDateTime(n.created_at)}</p>
                </a>
              </li>
            ))}
          </ul>
        )}
      </Modal>
    </>
  );
}
