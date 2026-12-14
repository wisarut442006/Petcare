"use client";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { useHasRole } from "@/components/auth";
import { ReferralStatus, SnapshotView } from "@/components/referrals";
import { Badge, Button, Card, Empty, ErrorBox, Field, Input, Loading, Modal, PageHeader, Table, Tabs, Td, Textarea, useToast } from "@/components/ui";
import { api, fmtDate, fmtDateTime, SPECIES_EMOJI, useApi } from "@/lib/client";

const REASON: Record<string, { label: string; tone: "emerald" | "teal" | "slate" }> = {
  microchip: { label: "ไมโครชิปตรงกัน", tone: "emerald" },
  phone_name: { label: "เบอร์ + ชื่อตรงกัน", tone: "teal" },
  phone: { label: "เบอร์เจ้าของตรงกัน", tone: "slate" },
};

export default function ReferralsPage() {
  return (
    <Suspense fallback={<Loading />}>
      <Referrals />
    </Suspense>
  );
}

function Referrals() {
  // deep links: ?tab=out, ?open=<id> (notifications), ?code=XXXX-XXXX (verification page)
  const sp = useSearchParams();
  const [tab, setTab] = useState<"in" | "out">(sp.get("tab") === "out" ? "out" : "in");
  const [openId, setOpenId] = useState<number | null>(sp.get("open") ? Number(sp.get("open")) : null);
  const [code, setCode] = useState(sp.get("code") ?? "");
  const list = useApi<any[]>(`/referrals?dir=${tab}`);

  return (
    <>
      <PageHeader title="ใบส่งตัว / รับประวัติ" subtitle="รับประวัติสัตว์จากคลินิกอื่นด้วยรหัส 8 ตัว และติดตามใบส่งตัวที่คลินิกนี้ออก" />
      {tab === "in" && <ClaimBox code={code} setCode={setCode} onClaimed={(id) => { list.reload(); setOpenId(id); }} />}
      <Card pad={false} className="mt-6">
        <div className="border-b border-slate-100 p-4">
          <Tabs value={tab} onChange={setTab} tabs={[{ value: "in", label: "รับเข้า" }, { value: "out", label: "ออกจากคลินิกนี้" }]} />
        </div>
        <ErrorBox error={list.error} />
        {!list.data ? <Loading /> : !list.data.length ? <Empty text={tab === "in" ? "ยังไม่มีประวัติที่รับเข้ามา" : "ยังไม่มีใบส่งตัวที่ออก"} /> : tab === "in" ? (
          <Table head={["สัตว์", "เจ้าของ", "จากคลินิก", "รหัส", "กรอกรหัสเมื่อ", "สถานะ", ""]}>
            {list.data.map((r) => (
              <tr key={r.referral_id} className="hover:bg-slate-50">
                <Td>{SPECIES_EMOJI[r.species]} {r.pet_name}</Td>
                <Td>{r.owner_name}<p className="text-xs text-slate-500">{r.owner_phone}</p></Td>
                <Td>{r.source_clinic_name}</Td>
                <Td className="font-mono">{r.code}</Td>
                <Td>{fmtDateTime(r.claimed_at)}</Td>
                <Td><ReferralStatus status={r.status} /></Td>
                <Td><Button size="sm" variant={r.status === "pending" ? "primary" : "secondary"} onClick={() => setOpenId(r.referral_id)}>{r.status === "pending" ? "ตรวจและรับ" : "ดู"}</Button></Td>
              </tr>
            ))}
          </Table>
        ) : (
          <Table head={["สัตว์", "เจ้าของ", "รหัส", "ออกโดย", "ออกเมื่อ", "ใช้ได้ถึง", "สถานะ"]}>
            {list.data.map((r) => (
              <tr key={r.referral_id} className="hover:bg-slate-50">
                <Td><Link href={`/patients/${r.pet_id}`} className="text-teal-700 hover:underline">{SPECIES_EMOJI[r.species]} {r.pet_name}</Link></Td>
                <Td>{r.owner_name}</Td>
                <Td className="font-mono">{r.code}</Td>
                <Td>{r.issued_via === "owner" ? <Badge tone="violet">เจ้าของ (แอป)</Badge> : <Badge>คลินิก</Badge>}</Td>
                <Td>{fmtDateTime(r.created_at)}</Td>
                <Td>{fmtDate(r.expires_at)}</Td>
                <Td><ReferralStatus status={r.status} /></Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
      <ReferralModal key={openId ?? 0} id={openId} onClose={() => setOpenId(null)} onDone={() => { setOpenId(null); list.reload(); }} />
    </>
  );
}

function ClaimBox({ code, setCode, onClaimed }: { code: string; setCode: (v: string) => void; onClaimed: (id: number) => void }) {
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  async function claim() {
    setBusy(true);
    setErr(null);
    try {
      const r = await api("/referrals/claim", { body: { code } });
      toast(r.already ? "รหัสนี้อยู่ในรายการรับเข้าแล้ว" : "พบใบส่งตัว — ตรวจข้อมูลแล้วกดรับ");
      setCode("");
      onClaimed(r.referral_id);
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  return (
    <Card title="กรอกรหัสใบส่งตัว">
      <form className="flex flex-wrap items-end gap-3" onSubmit={(e) => { e.preventDefault(); claim(); }}>
        <Field label="รหัส 8 ตัว (หรือวางลิงก์จาก QR)" className="min-w-64 flex-1">
          <Input value={code} onChange={(e) => setCode(e.target.value)} placeholder="เช่น 7KQ2-M9XD" className="font-mono uppercase tracking-widest" autoFocus />
        </Field>
        <Button type="submit" loading={busy} disabled={!code.trim()}>ค้นหาใบส่งตัว</Button>
      </form>
      <div className="mt-3"><ErrorBox error={err} /></div>
      <p className="mt-2 text-xs text-slate-500">รหัสใช้ได้ครั้งเดียว ภายใน 30 วันนับจากวันที่ออก · สแกน QR บน PDF ด้วยมือถือเพื่อเปิดหน้าตรวจสอบเอกสาร</p>
    </Card>
  );
}

function ReferralModal({ id, onClose, onDone }: { id: number | null; onClose: () => void; onDone: () => void }) {
  const { data: r, error } = useApi<any>(id ? `/referrals/${id}` : null);
  const canDecide = useHasRole("RECEPTIONIST", "VET", "MANAGER");
  const toast = useToast();
  const [pick, setPick] = useState<number | "new" | null>(null);
  const [rejecting, setRejecting] = useState(false);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const loaded = r && r.referral_id === id;
  const pending = loaded && r.direction === "in" && r.status === "pending";
  const suggestions = (loaded && r.suggestions) || [];
  // a microchip match is preselected (staff still confirm by pressing "รับประวัติ")
  const chipMatch: number | null = pending && suggestions[0]?.reason === "microchip" ? suggestions[0].pet_id : null;
  const chosen = pick ?? chipMatch;

  async function accept() {
    setBusy(true);
    try {
      const res = await api(`/referrals/${id}/accept`, { body: chosen === "new" ? { create_new: true } : { pet_id: chosen } });
      toast("รับประวัติแล้ว");
      onDone();
      window.location.href = `/patients/${res.pet_id}`;
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  async function reject() {
    setBusy(true);
    try {
      await api(`/referrals/${id}/reject`, { body: { reason } });
      toast("ปฏิเสธแล้ว — แจ้งเจ้าของให้ทราบ");
      onDone();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal open={!!id} onClose={onClose} wide title={loaded ? `ใบส่งตัว ${r.code} — ${r.pet_name}` : "ใบส่งตัว"}
      footer={pending && canDecide ? (
        rejecting ? (
          <><Button variant="secondary" onClick={() => setRejecting(false)}>ย้อนกลับ</Button><Button variant="danger" loading={busy} onClick={reject}>ยืนยันปฏิเสธ</Button></>
        ) : (
          <><Button variant="ghost" onClick={() => setRejecting(true)}>ปฏิเสธ</Button><Button loading={busy} disabled={chosen == null} onClick={accept}>รับประวัติ</Button></>
        )
      ) : <Button variant="secondary" onClick={onClose}>ปิด</Button>}>
      <ErrorBox error={error} />
      {!loaded ? <Loading /> : (
        <div className="space-y-5">
          <div className="flex flex-wrap items-center gap-2 text-sm">
            <ReferralStatus status={r.status} />
            {r.source_clinic_name && <Badge tone="violet">จาก {r.source_clinic_name}</Badge>}
            <span className="text-slate-500">ออกเมื่อ {fmtDateTime(r.created_at)} · ใช้ได้ถึง {fmtDate(r.expires_at)}</span>
            <a href={`/api/referrals/${r.referral_id}/pdf`} target="_blank" rel="noopener" className="ml-auto text-sm font-medium text-teal-700 hover:underline">เปิด PDF</a>
          </div>
          {r.reject_reason && <p className="text-sm text-rose-700">เหตุผลที่ปฏิเสธ: {r.reject_reason}</p>}
          {r.status === "accepted" && r.target_pet_id && <Link href={`/patients/${r.target_pet_id}`} className="text-sm font-medium text-teal-700 hover:underline">ไปที่ประวัติสัตว์ในคลินิกนี้ →</Link>}

          {pending && canDecide && !rejecting && (
            <section className="rounded-xl bg-amber-50/60 p-4 ring-1 ring-amber-200">
              <h4 className="mb-2 font-semibold text-slate-900">ผูกกับสัตว์ในคลินิกนี้</h4>
              <ul className="space-y-2">
                {suggestions.map((p: any) => (
                  <li key={p.pet_id}>
                    <label className="flex cursor-pointer items-center gap-3 rounded-lg bg-white px-3 py-2 ring-1 ring-slate-200 has-[:checked]:ring-2 has-[:checked]:ring-teal-500">
                      <input type="radio" name="pick" className="accent-teal-600" checked={chosen === p.pet_id} onChange={() => setPick(p.pet_id)} />
                      <span className="flex-1 text-sm">
                        {SPECIES_EMOJI[p.species]} <b>{p.name}</b> · {p.breed ?? "-"} · ไมโครชิป {p.microchip ?? "-"}
                        <span className="block text-xs text-slate-500">{p.owner_name} ({p.hn}) · {p.phone}</span>
                      </span>
                      <Badge tone={REASON[p.reason]?.tone ?? "slate"}>{REASON[p.reason]?.label ?? p.reason}</Badge>
                    </label>
                  </li>
                ))}
                <li>
                  <label className="flex cursor-pointer items-center gap-3 rounded-lg bg-white px-3 py-2 ring-1 ring-slate-200 has-[:checked]:ring-2 has-[:checked]:ring-teal-500">
                    <input type="radio" name="pick" className="accent-teal-600" checked={chosen === "new"} onChange={() => setPick("new")} />
                    <span className="text-sm"><b>สร้างข้อมูลใหม่</b> — เพิ่มสัตว์ (และเจ้าของ ถ้ายังไม่มีเบอร์นี้) จากใบส่งตัว</span>
                  </label>
                </li>
              </ul>
              {!suggestions.length && <p className="mt-2 text-xs text-slate-500">ไม่พบสัตว์ที่ไมโครชิปหรือเบอร์เจ้าของตรงกัน</p>}
            </section>
          )}
          {rejecting && (
            <Field label="เหตุผลที่ปฏิเสธ (เจ้าของจะเห็น)">
              <Textarea rows={2} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="เช่น ข้อมูลไม่ตรงกับสัตว์ที่มารับบริการ" />
            </Field>
          )}
          {r.snapshot && (
            <section>
              <h4 className="mb-2 text-sm font-semibold text-slate-500">ข้อมูลในใบส่งตัว (แก้ไขไม่ได้)</h4>
              <SnapshotView s={r.snapshot} fileUrl={(n, t) => `/api/referrals/${r.referral_id}/files/${n}${t ? "?variant=thumb" : ""}`} />
            </section>
          )}
        </div>
      )}
    </Modal>
  );
}
