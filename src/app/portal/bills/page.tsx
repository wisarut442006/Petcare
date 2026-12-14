"use client";
import { Icon } from "@/components/icons";
import { Badge, Card, Empty, Loading, Stat, Table, Td } from "@/components/ui";
import { baht, fmtDate } from "@/lib/client";
import { usePortal } from "../PortalShell";

export default function PortalBills() {
  const { data } = usePortal();
  if (!data) return <Loading />;
  const inv = data.invoices as any[];
  const paid = inv.filter((i) => i.status === "paid");
  const open = inv.filter((i) => i.status !== "paid");
  return (
    <div className="space-y-6">
      <div className="grid gap-4 sm:grid-cols-3">
        <Stat icon="receipt" label="ใบเสร็จทั้งหมด" value={inv.length} hint="20 รายการล่าสุด" />
        <Stat icon="check" tone="teal" label="ชำระแล้ว" value={`${baht(paid.reduce((s, i) => s + Number(i.total), 0))} ฿`} hint={`${paid.length} ใบ`} />
        <Stat icon="clock" tone="amber" label="รอชำระ" value={`${baht(open.reduce((s, i) => s + Number(i.total), 0))} ฿`} hint={`${open.length} ใบ`} />
      </div>
      <Card pad={false}>
        {!inv.length ? <Empty text="ยังไม่มีใบเสร็จ" icon="receipt" /> : (
          <Table head={["เลขที่", "วันที่", "ยอดรวม (บาท)", "สถานะ", ""]}>
            {inv.map((i) => (
              <tr key={i.invoice_id} className="hover:bg-slate-50/60">
                <Td className="font-medium text-slate-900">{i.invoice_no}</Td>
                <Td>{fmtDate(i.paid_at ?? i.created_at)}</Td>
                <Td className="tabular-nums">{baht(i.total)}</Td>
                <Td><Badge tone={i.status === "paid" ? "emerald" : "amber"}>{i.status === "paid" ? "ชำระแล้ว" : "รอชำระ"}</Badge></Td>
                <Td className="text-right">
                  <a href={`/api/invoices/${i.invoice_id}/pdf`} target="_blank" rel="noopener" className="inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-sm font-medium text-teal-700 hover:bg-teal-50">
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
