"use client";
import { useRouter } from "next/navigation";
import { Icon } from "@/components/icons";
import { Button, Card, cx, Empty } from "@/components/ui";
import { api, fmtDate, fmtTime, toBkkDay } from "@/lib/client";
import { NOTIF_STYLE } from "../parts";
import { usePortal } from "../PortalShell";

export default function PortalNotifications() {
  const { notifications, unread, reloadNotifications } = usePortal();
  const router = useRouter();
  async function readAll() {
    await api("/notifications", { body: {} }).catch(() => null);
    reloadNotifications();
  }
  async function open(n: any) {
    if (!n.read_at) await api("/notifications", { body: { ids: [n.notification_id] } }).catch(() => null);
    reloadNotifications();
    if (n.link) router.push(n.link);
  }
  const groups = new Map<string, any[]>();
  for (const n of notifications) {
    const d = toBkkDay(n.created_at);
    groups.set(d, [...(groups.get(d) ?? []), n]);
  }
  return (
    <div className="max-w-3xl space-y-4">
      <div className="flex items-center justify-between">
        <p className="text-sm text-slate-600">{unread ? `ยังไม่ได้อ่าน ${unread} รายการ` : "อ่านครบแล้ว"}</p>
        <Button size="sm" variant="ghost" disabled={!unread} onClick={readAll}>อ่านทั้งหมดแล้ว</Button>
      </div>
      {!notifications.length && <Card><Empty text="ยังไม่มีการแจ้งเตือน" icon="bell" /></Card>}
      {[...groups].map(([day, items]) => (
        <section key={day}>
          <h3 className="mb-2 text-xs font-semibold uppercase text-slate-500">{fmtDate(day)}</h3>
          <ul className="divide-y divide-slate-100 overflow-hidden rounded-2xl bg-white shadow-sm ring-1 ring-slate-200">
            {items.map((n) => {
              const st = NOTIF_STYLE[n.kind] ?? { icon: "bell", cls: "bg-slate-100 text-slate-600" };
              return (
                <li key={n.notification_id}>
                  <button onClick={() => open(n)} className={cx("flex w-full items-start gap-3 px-4 py-3 text-left hover:bg-slate-50", !n.read_at && "bg-teal-50/50")}>
                    <span className={cx("grid size-9 shrink-0 place-items-center rounded-full", st.cls)}><Icon name={st.icon} size={18} /></span>
                    <span className="min-w-0 flex-1 text-sm">
                      <span className={cx("block text-slate-900", !n.read_at && "font-semibold")}>{n.title}</span>
                      {n.body && <span className="block text-slate-600">{n.body}</span>}
                      <span className="block text-xs text-slate-400">{fmtTime(n.created_at)}</span>
                    </span>
                    {!n.read_at && <span className="mt-1.5 size-2 shrink-0 rounded-full bg-teal-500" />}
                  </button>
                </li>
              );
            })}
          </ul>
        </section>
      ))}
    </div>
  );
}
