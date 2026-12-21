"use client";
import Link from "next/link";
import { use, useEffect, useState } from "react";
import { Icon } from "@/components/icons";
import { ReferralStatus } from "@/components/referrals";
import { Loading } from "@/components/ui";
import { fmtDate, SPECIES_EMOJI } from "@/lib/client";

/** Public page behind the QR on a referral PDF: is this document genuine? */
export default function VerifyReferralPage({ params }: { params: Promise<{ code: string }> }) {
  const { code } = use(params);
  const [r, setR] = useState<any>(null);
  useEffect(() => {
    fetch(`/api/referrals/verify/${encodeURIComponent(code)}`)
      .then((res) => res.json())
      .then(setR)
      .catch(() => setR({ valid: false }));
  }, [code]);
  return (
    <div className="grid min-h-screen place-items-center bg-slate-50 p-4">
      <div className="w-full max-w-md rounded-2xl bg-white p-6 shadow-md ring-1 ring-slate-200">
        <p className="text-sm font-medium text-teal-700">Pawbean · ตรวจสอบใบส่งตัว</p>
        {!r ? <Loading /> : !r.valid ? (
          <div className="mt-4 flex items-start gap-3">
            <div className="grid size-10 shrink-0 place-items-center rounded-full bg-rose-100 text-rose-600"><Icon name="x" /></div>
            <div>
              <p className="font-semibold text-slate-900">ไม่พบเอกสารนี้ในระบบ</p>
              <p className="text-sm text-slate-600">รหัส {code} ไม่ตรงกับใบส่งตัวใด — เอกสารอาจไม่ใช่ของจริง หรือพิมพ์รหัสผิด</p>
            </div>
          </div>
        ) : (
          <div className="mt-4 space-y-4">
            <div className="flex items-start gap-3">
              <div className="grid size-10 shrink-0 place-items-center rounded-full bg-emerald-100 text-emerald-600"><Icon name="check" /></div>
              <div>
                <p className="font-semibold text-slate-900">เอกสารออกจากระบบจริง</p>
                <p className="text-sm text-slate-600">ตรวจว่าข้อมูลด้านล่างและลายนิ้วมือเอกสารตรงกับที่พิมพ์บน PDF</p>
              </div>
            </div>
            <dl className="grid grid-cols-[auto_1fr] gap-x-4 gap-y-2 rounded-xl bg-slate-50 p-4 text-sm">
              <dt className="text-slate-500">รหัส</dt><dd className="font-mono font-semibold">{r.code}</dd>
              <dt className="text-slate-500">ออกโดย</dt><dd>{r.source_clinic_name}</dd>
              <dt className="text-slate-500">สัตว์</dt><dd>{SPECIES_EMOJI[r.species]} {r.pet_name}</dd>
              <dt className="text-slate-500">ออกเมื่อ</dt><dd>{fmtDate(r.issued_at)}</dd>
              <dt className="text-slate-500">ใช้ได้ถึง</dt><dd>{fmtDate(r.expires_at)}</dd>
              <dt className="text-slate-500">สถานะ</dt><dd><ReferralStatus status={r.status} /></dd>
              <dt className="text-slate-500">ลายนิ้วมือ</dt><dd className="font-mono text-xs">{r.fingerprint}</dd>
            </dl>
            {r.status === "pending" && (
              <Link href={`/referrals?code=${encodeURIComponent(r.code)}`} className="flex h-10 items-center justify-center rounded-lg bg-teal-600 text-sm font-medium text-white hover:bg-teal-700">
                เจ้าหน้าที่คลินิก: รับประวัตินี้เข้าคลินิก
              </Link>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
