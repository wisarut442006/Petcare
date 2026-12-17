"use client";
import { useState } from "react";
import { Icon } from "@/components/icons";
import { Badge, Card, Empty, Loading, Stat, Table, Tabs, Td } from "@/components/ui";
import { asClinic, baht, fmtDate } from "@/lib/client";
import { usePortal } from "../PortalShell";

export default function PortalBills() {
  const { data } = usePortal();
  const [clinic, setClinic] = useState("");
  if (!data) return <Loading />;
  const all = data.invoices as any[];
  const clinics: any[] = data.clinics.filter((c: any) => all.some((i) => i.clinic_id === c.clinic_id));
  const inv = all.filter((i) => !clinic || String(i.clinic_id) === clinic);
  const paid = inv.filter((i) => i.status === "paid");
  const open = inv.filter((i) => i.status !== "paid");
  return (
    <div className="space-y-6">
      {clinics.length > 1 && (
        <Tabs value={clinic} onChange={setClinic} tabs={[{ value: "", label: "ทุกคลินิก" }, ...clinics.map((c) => ({ value: String(c.clinic_id), label: c.clinic_name }))]} />
      )}
      <div className="grid gap-4 sm:grid-cols-3">
        <Stat icon="receipt" label="ใบเสร็จทั้งหมด" value={inv.length} hint="50 รายการล่าสุดต่อคลินิก" />
        <Stat icon="check" tone="teal" label="ชำระแล้ว" value={`${baht(paid.reduce((s, i) => s + Number(i.total), 0))} ฿`} hint={`${paid.length} ใบ`} />
        <Stat icon="clock" tone="amber" label="รอชำระ" value={`${baht(open.reduce((s, i) => s + Number(i.total), 0))} ฿`} hint={`${open.length} ใบ`} />
      </div>
      <Card pad={false}>
        {!inv.length ? <Empty text="ยังไม่มีใบเสร็จ" icon="receipt" /> : (
          <Table head={["เลขที่", "คลินิก", "วันที่", "ยอดรวม (บาท)", "สถานะ", ""]}>
            {inv.map((i) => (
              <tr key={`${i.clinic_id}-${i.invoice_id}`} className="hover:bg-slate-50/60">
                <Td className="font-medium text-slate-900">{i.invoice_no}</Td>
                <Td className="max-w-48 truncate">{i.clinic_name}</Td>
                <Td>{fmtDate(i.paid_at ?? i.created_at)}</Td>
                <Td className="tabular-nums">{baht(i.total)}</Td>
                <Td><Badge tone={i.status === "paid" ? "emerald" : "amber"}>{i.status === "paid" ? "ชำระแล้ว" : "รอชำระ"}</Badge></Td>
                <Td className="text-right">
                  <a href={asClinic(`/api/invoices/${i.invoice_id}/pdf`, i.clinic_id)} target="_blank" rel="noopener" className="inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-sm font-medium text-teal-700 hover:bg-teal-50">
                    <Icon name="download" size={16} /> PDF
                  </a>
                </Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
    </div>
  );
}
