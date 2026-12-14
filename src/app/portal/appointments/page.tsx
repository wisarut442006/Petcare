"use client";
import { useSearchParams } from "next/navigation";
import { Suspense, useEffect, useState } from "react";
import { Icon } from "@/components/icons";
import { Badge, Button, Card, Empty, ErrorBox, Field, Loading, Modal, Table, Tabs, Td, Textarea, useToast } from "@/components/ui";
import { api, APPT_STATUS, APPT_TYPE, fmtDateTime, SPECIES_EMOJI, useApi } from "@/lib/client";
import { usePortal } from "../PortalShell";

export default function PortalAppointmentsPage() {
  return (
    <Suspense fallback={<Loading />}>
      <PortalAppointments />
    </Suspense>
  );
}

const ACTIVE = ["pending", "confirmed", "checked_in"];

function PortalAppointments() {
  const sp = useSearchParams();
  const { data: portal, reload: reloadPortal, book } = usePortal();
  const { data, error, reload } = useApi<any[]>(portal?.owner ? "/appointments" : null);
  const [tab, setTab] = useState<"upcoming" | "past">("upcoming");
  const [cancel, setCancel] = useState<any>(null);
  // ?book=vaccine (from a vaccine reminder) opens the booking form once
  const bookType = sp.get("book");
  const ready = !!portal?.owner;
  useEffect(() => {
    if (bookType && ready) book({ type: bookType }, reload);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [bookType, ready]);

  if (!portal) return <Loading />;
  if (!portal.owner) return <Card><Empty text="บัญชียังไม่ได้ผูกกับคลินิก" icon="calendar" /></Card>;
  const now = new Date();
  const isUpcoming = (a: any) => new Date(a.appointment_at) >= now && ACTIVE.includes(a.status);
  const all = data ?? [];
  const list = all.filter((a) => (tab === "upcoming" ? isUpcoming(a) : !isUpcoming(a)));
  if (tab === "past") list.reverse();
  const pending = all.filter((a) => isUpcoming(a) && a.status === "pending").length;

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Tabs value={tab} onChange={setTab} tabs={[
          { value: "upcoming", label: `นัดที่จะถึง (${all.filter(isUpcoming).length})` },
          { value: "past", label: "ประวัตินัด" },
        ]} />
        <Button icon="plus" onClick={() => book({}, reload)}>จองนัดหมาย</Button>
      </div>
      {pending > 0 && tab === "upcoming" && (
        <p className="flex items-center gap-2 rounded-lg bg-amber-50 px-4 py-2.5 text-sm text-amber-800 ring-1 ring-amber-200">
          <Icon name="clock" size={16} /> มี {pending} นัดที่รอคลินิกยืนยัน — จะแจ้งเตือนเมื่อคลินิกยืนยัน
        </p>
      )}
      <ErrorBox error={error} />
      <Card pad={false}>
        {!data ? <Loading /> : !list.length ? <Empty text={tab === "upcoming" ? "ไม่มีนัดที่จะถึง" : "ยังไม่มีประวัตินัด"} icon="calendar" /> : (
          <Table head={["วันเวลา", "สัตว์เลี้ยง", "บริการ", "แพทย์", "รายละเอียด", "สถานะ", ""]}>
            {list.map((a) => (
              <tr key={a.appointment_id} className="hover:bg-slate-50/60">
                <Td className="whitespace-nowrap font-medium text-slate-900">{fmtDateTime(a.appointment_at)}</Td>
                <Td className="whitespace-nowrap">{SPECIES_EMOJI[a.species]} {a.pet_name}</Td>
                <Td className="whitespace-nowrap">{APPT_TYPE[a.type]}</Td>
                <Td className="whitespace-nowrap">{a.doctor_name ?? "-"}</Td>
                <Td className="max-w-xs"><span className="line-clamp-2">{a.reason ?? "-"}</span></Td>
                <Td><Badge tone={APPT_STATUS[a.status].tone}>{APPT_STATUS[a.status].label}</Badge></Td>
                <Td className="text-right">
                  {tab === "upcoming" && ["pending", "confirmed"].includes(a.status) && (
                    <Button size="sm" variant="ghost" onClick={() => setCancel(a)}>ยกเลิกนัด</Button>
                  )}
                </Td>
              </tr>
            ))}
          </Table>
        )}
      </Card>
      <CancelModal appt={cancel} onClose={() => setCancel(null)} onDone={() => { setCancel(null); reload(); reloadPortal(); }} />
    </div>
  );
}

function CancelModal({ appt, onClose, onDone }: { appt: any; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  async function go() {
    setBusy(true);
    try {
      await api(`/portal/appointments/${appt.appointment_id}/cancel`, { body: { reason } });
      toast("ยกเลิกนัดแล้ว คลินิกได้รับแจ้ง");
      setReason("");
      onDone();
    } catch (e) {
      toast((e as Error).message, "err");
    } finally {
      setBusy(false);
    }
  }
  return (
    <Modal open={!!appt} onClose={onClose} title="ยกเลิกนัดหมาย"
      footer={<><Button variant="secondary" onClick={onClose}>ไม่ยกเลิก</Button><Button variant="danger" loading={busy} onClick={go}>ยืนยันยกเลิก</Button></>}>
      {appt && (
        <div className="space-y-3 text-sm">
          <p className="text-slate-700">{fmtDateTime(appt.appointment_at)} · {appt.pet_name} · {APPT_TYPE[appt.type]}</p>
          <Field label="เหตุผล (ไม่บังคับ — คลินิกจะเห็น)"><Textarea rows={2} value={reason} onChange={(e) => setReason(e.target.value)} /></Field>
        </div>
      )}
    </Modal>
  );
}
