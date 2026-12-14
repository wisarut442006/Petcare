"use client";
import Link from "next/link";
import { useState } from "react";
import { ReferralCodeCard, ReferralStatus, SnapshotView } from "@/components/referrals";
import { Icon } from "@/components/icons";
import { Badge, Button, Card, Empty, ErrorBox, Loading, Modal, Table, Td } from "@/components/ui";
import { fmtDate, fmtDateTime, SPECIES_EMOJI, useApi } from "@/lib/client";

/** Owner: referrals they issued (path A) and ones their clinics issued for them (path B), with status. */
export default function OwnerReferralsPage() {
  const { data, error } = useApi<any[]>("/portal/referrals");
  const [open, setOpen] = useState<any>(null);
  const detail = useApi<any>(open ? `/referrals/${open.referral_id}` : null);
  return (
    <div className="space-y-4">
      <div className="flex items-start gap-3 rounded-xl bg-sky-50 px-4 py-3 text-sm text-sky-900 ring-1 ring-sky-200">
        <Icon name="arrowRight" size={18} className="mt-0.5 shrink-0" />
        <p>
          ออกใบส่งตัวได้จากหน้า <Link href="/portal/pets" className="font-medium underline">สัตว์เลี้ยงของฉัน</Link> → เลือกตัว → “ย้ายประวัติ”
          แล้วนำรหัสหรือ QR ไปยื่นที่คลินิกไหนก็ได้ภายใน 30 วัน · ใบที่คลินิกออกให้จะแสดงที่นี่ด้วย
        </p>
      </div>
      <ErrorBox error={error} />
      <Card pad={false}>
        {!data ? <Loading /> : !data.length ? <Empty text="ยังไม่มีใบส่งตัว" icon="arrowRight" /> : (
          <Table head={["รหัส", "สัตว์เลี้ยง", "จากคลินิก", "ผู้ออก", "ออกเมื่อ", "ใช้ได้ถึง", "สถานะ", ""]}>
            {data.map((r) => (
              <tr key={r.referral_id} className="cursor-pointer hover:bg-slate-50/60" onClick={() => setOpen(r)}>
                <Td className="whitespace-nowrap font-mono font-medium text-slate-900">{r.code}</Td>
                <Td className="whitespace-nowrap">{SPECIES_EMOJI[r.species]} {r.pet_name}</Td>
                <Td>
                  {r.source_clinic_name}
                  {r.claimed_clinic_name && <span className="block text-xs text-slate-500">→ {r.claimed_clinic_name}</span>}
                  {r.reject_reason && <span className="block text-xs text-rose-700">เหตุผล: {r.reject_reason}</span>}
                </Td>
                <Td className="whitespace-nowrap">{r.issued_via === "clinic" ? <Badge tone="violet">คลินิกออกให้</Badge> : "คุณออกเอง"}</Td>
                <Td className="whitespace-nowrap">{fmtDateTime(r.created_at)}</Td>
                <Td className="whitespace-nowrap">{fmtDate(r.expires_at)}</Td>
                <Td><ReferralStatus status={r.status} /></Td>
                <Td className="text-right"><Icon name="chevronRight" size={16} className="text-slate-300" /></Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
      <Modal open={!!open} onClose={() => setOpen(null)} wide title={open ? `ใบส่งตัว ${open.code}` : ""} footer={<Button variant="secondary" onClick={() => setOpen(null)}>ปิด</Button>}>
        {open && (
          <div className="space-y-6">
            {open.status === "pending" && <ReferralCodeCard r={open} />}
            {open.status !== "pending" && (
              <a href={`/api/referrals/${open.referral_id}/pdf`} target="_blank" rel="noopener" className="text-sm font-medium text-teal-700 hover:underline">เปิด PDF</a>
            )}
            {detail.data?.referral_id === open.referral_id ? (
              <SnapshotView s={detail.data.snapshot} fileUrl={(n, t) => `/api/referrals/${open.referral_id}/files/${n}${t ? "?variant=thumb" : ""}`} />
            ) : <Loading />}
          </div>
        )}
      </Modal>
    </div>
  );
}
