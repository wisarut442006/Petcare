"use client";
import Link from "next/link";
import { useMe } from "@/components/auth";
import { Icon } from "@/components/icons";
import { PetAvatar } from "@/components/PetPhoto";
import { Badge, Card, cx, Empty, ErrorBox, Loading, Stat, Table, Td } from "@/components/ui";
import { APPT_STATUS, APPT_TYPE, bkkDate, fmtDate, fmtDateTime, SEX_LABEL, SPECIES_LABEL, useApi } from "@/lib/client";
import { EXT_STATUS, SourceBadge } from "./external";
import { NOTIF_STYLE } from "./parts";
import { usePortal } from "./PortalShell";

export default function PortalHome() {
  const me = useMe();
  const { data, error, notifications, unread, book } = usePortal();
  const today = bkkDate();
  // every clinic (in the system + outside ones the owner recorded), not just the one being looked at
  const all = useApi<{ items: any[] }>("/portal/appointments");

  if (error) return <ErrorBox error={error} />;
  if (!data) return <Loading />;

  const upcoming = (all.data?.items ?? []).filter((a: any) =>
    a.source === "clinic" ? new Date(a.appointment_at) >= new Date() && ["pending", "confirmed", "checked_in"].includes(a.status) : a.status === "scheduled" && a.appointment_date >= today,
  );
  const due = data.pets
    .filter((p: any) => p.next_vaccine_due && p.next_vaccine_due <= bkkDate(14))
    .sort((a: any, b: any) => a.next_vaccine_due.localeCompare(b.next_vaccine_due));
  const overdue = due.filter((p: any) => p.next_vaccine_due < today).length;
  const hour = Number(new Date().toLocaleString("en-US", { timeZone: "Asia/Bangkok", hour: "numeric", hour12: false }));
  const greet = hour < 12 ? "สวัสดีตอนเช้า" : hour < 17 ? "สวัสดีตอนบ่าย" : "สวัสดีตอนเย็น";

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <p className="text-sm text-slate-500">{greet}</p>
          <h2 className="text-2xl font-bold tracking-tight text-slate-900">คุณ{me.full_name}</h2>
        </div>
        <p className="text-sm text-slate-500">{fmtDate(today)}</p>
      </div>

      {!data.owner ? <NotLinked email={me.email} /> : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <Stat icon="paw" label="สัตว์เลี้ยง" value={`${data.pets.length} ตัว`} hint={data.clinics.length > 1 ? `จาก ${data.clinics.length} คลินิก` : data.clinics[0]?.clinic_name} />
            <Stat icon="calendar" tone="sky" label="นัดที่จะถึง (ทุกคลินิก)" value={upcoming.length}
              hint={upcoming[0] ? `ครั้งถัดไป ${upcoming[0].has_time ? fmtDateTime(upcoming[0].appointment_at) : fmtDate(upcoming[0].appointment_date)} · ${upcoming[0].clinic_name}` : "ยังไม่มีนัด"} />
            <Stat icon="syringe" tone={overdue ? "rose" : "amber"} label="วัคซีนใน 14 วัน" value={due.length}
              hint={overdue ? `เลยกำหนด ${overdue} ตัว` : due.length ? "ใกล้ถึงกำหนด" : "ไม่มีที่ต้องฉีด"} />
            <Stat icon="bell" tone="violet" label="แจ้งเตือนใหม่" value={unread} hint={unread ? "ยังไม่ได้อ่าน" : "อ่านครบแล้ว"} />
          </div>

          <div className="grid gap-6 xl:grid-cols-3">
            <div className="space-y-6 xl:col-span-2">
              <Card title="สัตว์เลี้ยงของฉัน" action={<Link href="/portal/pets" className="text-sm font-medium text-teal-700 hover:underline">ดูทั้งหมด</Link>}>
                {!data.pets.length ? <Empty text="ยังไม่มีสัตว์เลี้ยงในระบบ กรุณาติดต่อเคาน์เตอร์คลินิก" /> : (
                  <div className="grid gap-4 sm:grid-cols-2">
                    {data.pets.slice(0, 4).map((p: any) => <PetMini key={p.pet_id} p={p} today={today} many={data.clinics.length > 1} />)}
                  </div>
                )}
              </Card>

              <Card title="นัดหมายที่จะถึง" pad={false} action={<Link href="/portal/appointments" className="text-sm font-medium text-teal-700 hover:underline">ดูทั้งหมด</Link>}>
                {!upcoming.length ? <Empty text="ยังไม่มีนัดหมายที่จะถึง" icon="calendar" /> : (
                  <Table head={["วันเวลา", "สัตว์เลี้ยง", "คลินิก", "บริการ", "สถานะ"]}>
                    {upcoming.slice(0, 5).map((a: any) => {
                      const st = a.source === "clinic" ? APPT_STATUS[a.status] : EXT_STATUS[a.status];
                      return (
                        <tr key={a.key}>
                          <Td className="whitespace-nowrap font-medium text-slate-900">{a.has_time ? fmtDateTime(a.appointment_at) : fmtDate(a.appointment_date)}</Td>
                          <Td>{a.pet_name}</Td>
                          <Td><span className="block">{a.clinic_name}</span><SourceBadge external={a.source === "external"} /></Td>
                          <Td>{APPT_TYPE[a.type]}</Td>
                          <Td><Badge tone={st.tone}>{st.label}</Badge></Td>
                        </tr>
                      );
                    })}
                  </Table>
                )}
              </Card>
            </div>

            <div className="space-y-6">
              <Card title="ต้องทำเร็ว ๆ นี้" pad={false}>
                {!due.length ? <p className="px-5 py-6 text-sm text-slate-500">ไม่มีวัคซีนที่ต้องฉีดใน 14 วันข้างหน้า</p> : (
                  <ul className="divide-y divide-slate-100">
                    {due.map((p: any) => {
                      const late = p.next_vaccine_due < today;
                      return (
                        <li key={p.pet_id} className="flex items-center gap-3 px-5 py-3">
                          <PetAvatar pet={p} size={40} />
                          <div className="min-w-0 flex-1 text-sm">
                            <p className="font-medium text-slate-900">{p.name}{data.clinics.length > 1 && <span className="font-normal text-slate-400"> · {p.clinic_name}</span>}</p>
                            <p className={late ? "text-rose-600" : "text-amber-700"}>วัคซีน{late ? "เลยกำหนด" : "ครบกำหนด"} {fmtDate(p.next_vaccine_due)}</p>
                          </div>
                          <button onClick={() => book({ pet_id: p.pet_id, clinic_id: p.clinic_id, type: "vaccine" })} className="rounded-lg px-2.5 py-1.5 text-xs font-medium text-teal-700 ring-1 ring-teal-200 hover:bg-teal-50">
                            จองนัดฉีด
                          </button>
                        </li>
                      );
                    })}
                  </ul>
                )}
              </Card>

              <Card title="แจ้งเตือนล่าสุด" pad={false} action={<Link href="/portal/notifications" className="text-sm font-medium text-teal-700 hover:underline">ดูทั้งหมด</Link>}>
                {!notifications.length ? <p className="px-5 py-6 text-sm text-slate-500">ยังไม่มีการแจ้งเตือน</p> : (
                  <ul className="divide-y divide-slate-100">
                    {notifications.slice(0, 5).map((n: any) => {
                      const st = NOTIF_STYLE[n.kind] ?? { icon: "bell", cls: "bg-slate-100 text-slate-600" };
                      return (
                        <li key={n.notification_id} className="flex items-start gap-3 px-5 py-3">
                          <span className={cx("grid size-8 shrink-0 place-items-center rounded-full", st.cls)}><Icon name={st.icon} size={16} /></span>
                          <div className="min-w-0 text-sm">
                            <p className={cx("text-slate-900", !n.read_at && "font-semibold")}>{n.title}</p>
                            <p className="text-xs text-slate-500">{fmtDateTime(n.created_at)}</p>
                          </div>
                        </li>
                      );
                    })}
                  </ul>
                )}
              </Card>

              <Card title="เอกสารและประวัติ" pad={false}>
                <ul className="divide-y divide-slate-100">
                  {[
                    { href: "/portal/history", icon: "heart", label: "ประวัติการรักษาทุกคลินิก" },
                    { href: "/portal/referrals", icon: "arrowRight", label: "ใบส่งตัว / ย้ายประวัติ" },
                    { href: "/portal/bills", icon: "receipt", label: "ใบเสร็จ" },
                  ].map((m) => (
                    <li key={m.href}>
                      <Link href={m.href} className="flex items-center gap-3 px-5 py-3 text-sm text-slate-700 hover:bg-slate-50">
                        <Icon name={m.icon} size={18} className="text-teal-600" />
                        <span className="flex-1">{m.label}</span>
                        <Icon name="chevronRight" size={16} className="text-slate-300" />
                      </Link>
                    </li>
                  ))}
                </ul>
              </Card>
            </div>
          </div>
        </>
      )}
    </div>
  );
}

function PetMini({ p, today, many }: { p: any; today: string; many: boolean }) {
  const late = p.next_vaccine_due && p.next_vaccine_due < today;
  return (
    <Link href={`/portal/pets/${p.pet_id}`} className="flex items-center gap-4 rounded-xl p-3 ring-1 ring-slate-200 transition hover:bg-slate-50 hover:ring-teal-300">
      <PetAvatar pet={p} size={56} />
      <div className="min-w-0 flex-1">
        <p className="truncate font-semibold text-slate-900">{p.name}</p>
        {many && <p className="truncate text-xs text-teal-700">{p.clinic_name}</p>}
        <p className="truncate text-sm text-slate-500">{SPECIES_LABEL[p.species]} · {p.breed ?? "-"} · {SEX_LABEL[p.sex]}</p>
        <p className="mt-0.5 truncate text-xs text-slate-500">
          {p.age_years != null ? `${p.age_years} ปี` : "ไม่ทราบอายุ"}{p.weight_kg ? ` · ${Number(p.weight_kg)} กก.` : ""} · ตรวจล่าสุด {p.last_visit ? fmtDate(p.last_visit) : "-"}
        </p>
        {p.next_vaccine_due && <p className={cx("mt-0.5 text-xs font-medium", late ? "text-rose-600" : "text-slate-500")}>วัคซีนถัดไป {fmtDate(p.next_vaccine_due)}</p>}
      </div>
      <Icon name="chevronRight" size={18} className="text-slate-300" />
    </Link>
  );
}

function NotLinked({ email }: { email: string }) {
  return (
    <Card>
      <div className="grid gap-6 md:grid-cols-[auto_1fr] md:items-start">
        <div className="grid size-16 place-items-center rounded-2xl bg-teal-50 text-teal-600"><Icon name="home" size={32} /></div>
        <div className="space-y-3 text-sm text-slate-600">
          <h3 className="text-lg font-semibold text-slate-900">บัญชียังไม่ได้ผูกกับคลินิก</h3>
          <ol className="list-decimal space-y-1.5 pl-5">
            <li>เมื่อไปใช้บริการ แจ้งเคาน์เตอร์ว่ามีบัญชี PetCare แล้ว</li>
            <li>บอก<b>อีเมล</b> ({email}) หรือ<b>เบอร์โทร</b>ที่ใช้สมัคร เจ้าหน้าที่จะผูกบัญชีให้</li>
            <li>สัตว์เลี้ยง ประวัติการรักษา และนัดหมายจะแสดงที่หน้านี้</li>
          </ol>
          <p className="text-slate-500">ถ้าคลินิกเคยบันทึกอีเมลนี้ไว้แล้ว ระบบจะผูกให้อัตโนมัติ · บัญชีเดียวผูกได้หลายคลินิก</p>
          <p>
            ระหว่างนี้บันทึกนัดหรือวัคซีนจาก<b>คลินิกภายนอก</b>เองได้ที่{" "}
            <Link href="/portal/appointments" className="font-medium text-teal-700 hover:underline">นัดหมาย</Link> และ{" "}
            <Link href="/portal/history" className="font-medium text-teal-700 hover:underline">ประวัติการรักษา</Link>
            {" "}และเพิ่มสัตว์เลี้ยงของคุณเองได้ที่{" "}
            <Link href="/portal/pets" className="font-medium text-teal-700 hover:underline">สัตว์เลี้ยงของฉัน</Link>
          </p>
        </div>
      </div>
    </Card>
  );
}
