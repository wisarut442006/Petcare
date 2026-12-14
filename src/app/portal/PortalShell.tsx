"use client";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { Logo } from "@/components/AppShell";
import { logout, useMe } from "@/components/auth";
import { Icon } from "@/components/icons";
import { Button, cx, useToast } from "@/components/ui";
import { api, fmtDateTime, useApi } from "@/lib/client";
import { BookModal, NOTIF_STYLE } from "./parts";

// Pet-owner portal for desktop browsers: left sidebar + top bar. (The mobile app is designed
// separately; below lg the sidebar becomes a drawer so the portal still works on a phone.)

type BookInit = { pet_id?: number; type?: string };
type Portal = {
  data: any;
  error: string | null;
  reload: () => void;
  unread: number;
  notifications: any[];
  reloadNotifications: () => void;
  /** opens the booking form (shared by every page); onSaved runs after a request is sent */
  book: (initial?: BookInit, onSaved?: () => void) => void;
  switchClinic: (clinicId: number) => Promise<void>;
};
const Ctx = createContext<Portal | null>(null);
export const usePortal = () => useContext(Ctx)!;

type NavItem = { href: string; label: string; icon: string; exact?: boolean };
const NAV: { group: string; items: NavItem[] }[] = [
  { group: "", items: [{ href: "/portal", label: "ภาพรวม", icon: "dashboard", exact: true }] },
  {
    group: "สัตว์เลี้ยง",
    items: [
      { href: "/portal/pets", label: "สัตว์เลี้ยงของฉัน", icon: "paw" },
      { href: "/portal/history", label: "ประวัติการรักษา", icon: "heart" },
    ],
  },
  {
    group: "บริการ",
    items: [
      { href: "/portal/appointments", label: "นัดหมาย", icon: "calendar" },
      { href: "/portal/referrals", label: "ใบส่งตัว / ย้ายประวัติ", icon: "arrowRight" },
      { href: "/portal/bills", label: "ใบเสร็จ", icon: "receipt" },
    ],
  },
  {
    group: "บัญชี",
    items: [
      { href: "/portal/notifications", label: "การแจ้งเตือน", icon: "bell" },
      { href: "/portal/settings", label: "ตั้งค่าบัญชี", icon: "settings" },
    ],
  },
];
const ALL = NAV.flatMap((g) => g.items);
const SUBTITLE: Record<string, string> = {
  "/portal/pets": "ข้อมูล ประวัติการรักษา วัคซีน และน้ำหนักของสัตว์เลี้ยงแต่ละตัว",
  "/portal/history": "ประวัติการรักษา วัคซีน และผลตรวจ จากทุกคลินิกที่ผูกบัญชีไว้",
  "/portal/appointments": "ขอนัด ดูสถานะ และยกเลิกนัดหมาย",
  "/portal/referrals": "ใบส่งตัวที่คุณออกเอง และที่คลินิกออกให้",
  "/portal/bills": "ใบเสร็จค่าบริการของคลินิกที่กำลังดู",
  "/portal/notifications": "นัดหมาย วัคซีน และใบส่งตัว",
  "/portal/settings": "ข้อมูลส่วนตัว การแจ้งเตือน คลินิกที่ผูกไว้ และความปลอดภัย",
};

const isActive = (n: NavItem, path: string) => (n.exact ? path === n.href : path === n.href || path.startsWith(n.href + "/"));

export function PortalShell({ children }: { children: ReactNode }) {
  const me = useMe();
  const path = usePathname();
  const toast = useToast();
  const portal = useApi<any>("/portal");
  const notif = useApi<{ unread: number; items: any[] }>("/notifications");
  const reloadN = notif.reload;
  const [drawer, setDrawer] = useState(false);
  const [book, setBook] = useState<(BookInit & { onSaved?: () => void }) | null>(null);
  const [lastPath, setLastPath] = useState(path);
  if (path !== lastPath) {
    setLastPath(path);
    setDrawer(false);
  }
  useEffect(() => {
    const t = setInterval(reloadN, 60_000);
    return () => clearInterval(t);
  }, [reloadN]);

  async function switchClinic(clinicId: number) {
    try {
      await api("/auth/switch-clinic", { body: { clinic_id: clinicId } });
      // full reload: the session (token, clinic, logo) changes with the clinic
      // eslint-disable-next-line @next/next/no-location-assign-relative-destination
      window.location.assign("/portal");
    } catch (e) {
      toast((e as Error).message, "err");
    }
  }

  const data = portal.data;
  const unread = notif.data?.unread ?? 0;
  const current = ALL.find((n) => isActive(n, path));
  // pet detail: breadcrumb "สัตว์เลี้ยงของฉัน / <name>"
  const petId = path.match(/^\/portal\/pets\/(\d+)/)?.[1];
  const petName = petId ? data?.pets?.find((p: any) => String(p.pet_id) === petId)?.name : null;
  const title = petId ? petName ?? "ข้อมูลสัตว์เลี้ยง" : current?.label ?? "PetCare";
  const subtitle = petId ? null : current ? SUBTITLE[current.href] : null;
  const canBook = !!data?.owner && data.pets?.length > 0;

  const sidebar = (
    <nav className="flex h-full flex-col border-r border-slate-200 bg-white">
      <div className="px-5 pb-4 pt-5">
        <Logo clinic={me.clinic} subtitle="สำหรับเจ้าของสัตว์เลี้ยง" />
      </div>
      {data?.clinics?.length > 0 && (
        <div className="mx-4 mb-3 rounded-xl bg-slate-50 p-3 ring-1 ring-slate-200">
          <p className="mb-1 text-[11px] font-medium text-slate-500">คลินิกที่กำลังดู</p>
          {data.clinics.length > 1 ? (
            <select
              className="w-full rounded-lg bg-white px-2 py-1.5 text-sm font-medium text-slate-900 ring-1 ring-slate-200 focus:outline-none focus:ring-2 focus:ring-teal-500"
              value={data.clinic_id ?? ""}
              onChange={(e) => switchClinic(Number(e.target.value))}
              aria-label="เลือกคลินิก"
            >
              {data.clinics.map((c: any) => <option key={c.clinic_id} value={c.clinic_id}>{c.clinic_name}{c.province ? ` (${c.province})` : ""}</option>)}
            </select>
          ) : (
            <p className="truncate text-sm font-medium text-slate-900" title={data.clinics[0].clinic_name}>{data.clinics[0].clinic_name}</p>
          )}
          {data.owner && <p className="mt-1 text-[11px] text-slate-500">เลขทะเบียน {data.owner.hn}</p>}
        </div>
      )}
      <div className="flex-1 overflow-y-auto px-3 pb-3">
        {NAV.map((g) => (
          <div key={g.group || "main"} className="mt-2">
            {g.group && <p className="px-3 pb-1 pt-3 text-[11px] font-semibold uppercase tracking-wide text-slate-400">{g.group}</p>}
            <ul className="space-y-0.5">
              {g.items.map((n) => {
                const active = isActive(n, path);
                return (
                  <li key={n.href}>
                    <Link
                      href={n.href}
                      className={cx(
                        "flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors",
                        active ? "bg-teal-50 text-teal-800 ring-1 ring-teal-600/15" : "text-slate-600 hover:bg-slate-50 hover:text-slate-900",
                      )}
                    >
                      <Icon name={n.icon} size={18} className={active ? "text-teal-600" : "text-slate-400"} />
                      <span className="flex-1">{n.label}</span>
                      {n.href === "/portal/notifications" && unread > 0 && (
                        <span className="rounded-full bg-rose-500 px-1.5 text-[11px] font-bold text-white">{unread > 99 ? "99+" : unread}</span>
                      )}
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </div>
      <div className="border-t border-slate-200 p-3">
        <div className="flex items-center gap-3 rounded-lg px-2 py-1.5">
          <div className="grid size-9 shrink-0 place-items-center rounded-full bg-teal-600 text-sm font-bold text-white">{me.full_name.charAt(0)}</div>
          <div className="min-w-0 flex-1">
            <p className="truncate text-sm font-medium text-slate-900">{me.full_name}</p>
            <p className="truncate text-xs text-slate-500">{me.email}</p>
          </div>
          <button onClick={logout} className="rounded-md p-1.5 text-slate-400 hover:bg-slate-100 hover:text-rose-600" title="ออกจากระบบ" aria-label="ออกจากระบบ">
            <Icon name="logout" size={18} />
          </button>
        </div>
      </div>
    </nav>
  );

  return (
    <Ctx.Provider
      value={{
        data, error: portal.error, reload: portal.reload, unread, notifications: notif.data?.items ?? [], reloadNotifications: reloadN,
        book: (initial, onSaved) => setBook({ ...initial, onSaved }), switchClinic,
      }}
    >
      <div className="min-h-screen bg-slate-50 lg:pl-64">
        <aside className="no-print fixed inset-y-0 left-0 z-40 hidden w-64 lg:block">{sidebar}</aside>
        {drawer && (
          <div className="fixed inset-0 z-50 lg:hidden" onClick={() => setDrawer(false)}>
            <div className="absolute inset-0 bg-slate-900/40" />
            <aside className="absolute inset-y-0 left-0 w-64" onClick={(e) => e.stopPropagation()}>{sidebar}</aside>
          </div>
        )}

        <header className="no-print sticky top-0 z-30 border-b border-slate-200 bg-white/90 backdrop-blur">
          <div className="mx-auto flex h-16 max-w-7xl items-center gap-3 px-4 sm:px-6 lg:px-8">
            <button onClick={() => setDrawer(true)} className="-ml-1 rounded-md p-1.5 text-slate-600 hover:bg-slate-100 lg:hidden" aria-label="เมนู">
              <Icon name="menu" />
            </button>
            <div className="min-w-0 flex-1">
              {petId ? (
                <nav className="flex items-center gap-1.5 text-sm" aria-label="breadcrumb">
                  <Link href="/portal/pets" className="text-slate-500 hover:text-teal-700">สัตว์เลี้ยงของฉัน</Link>
                  <Icon name="chevronRight" size={16} className="text-slate-300" />
                  <span className="truncate text-lg font-semibold text-slate-900">{title}</span>
                </nav>
              ) : (
                <>
                  <h1 className="truncate text-lg font-semibold text-slate-900">{title}</h1>
                  {subtitle && <p className="hidden truncate text-xs text-slate-500 sm:block">{subtitle}</p>}
                </>
              )}
            </div>
            {canBook && <Button icon="plus" onClick={() => setBook({})} className="hidden sm:inline-flex">จองนัดหมาย</Button>}
            <NotificationMenu unread={unread} items={notif.data?.items ?? []} reload={reloadN} />
          </div>
        </header>

        <main className="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:px-8 lg:py-8">{children}</main>

        {data && (
          <BookModal open={!!book} pets={data.pets ?? []} initial={book ?? undefined} onClose={() => setBook(null)} onSaved={() => { book?.onSaved?.(); setBook(null); portal.reload(); }} />
        )}
      </div>
    </Ctx.Provider>
  );
}

/** Bell with a dropdown of the latest notifications. */
function NotificationMenu({ unread, items, reload }: { unread: number; items: any[]; reload: () => void }) {
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const router = useRouter();
  useEffect(() => {
    if (!open) return;
    const h = (e: MouseEvent) => !box.current?.contains(e.target as Node) && setOpen(false);
    const k = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    document.addEventListener("mousedown", h);
    document.addEventListener("keydown", k);
    return () => {
      document.removeEventListener("mousedown", h);
      document.removeEventListener("keydown", k);
    };
  }, [open]);
  async function go(n: any) {
    setOpen(false);
    if (!n.read_at) await api("/notifications", { body: { ids: [n.notification_id] } }).catch(() => null);
    reload();
    if (n.link) router.push(n.link);
  }
  return (
    <div ref={box} className="relative">
      <button onClick={() => setOpen(!open)} className="relative rounded-lg p-2 text-slate-600 hover:bg-slate-100" aria-label="การแจ้งเตือน" aria-expanded={open}>
        <Icon name="bell" />
        {unread > 0 && <span className="absolute right-0.5 top-0.5 grid min-w-4 place-items-center rounded-full bg-rose-500 px-1 text-[10px] font-bold text-white">{unread > 9 ? "9+" : unread}</span>}
      </button>
      {open && (
        <div className="absolute right-0 top-full z-40 mt-2 w-96 max-w-[calc(100vw-2rem)] overflow-hidden rounded-xl bg-white shadow-xl ring-1 ring-slate-200">
          <div className="flex items-center justify-between border-b border-slate-100 px-4 py-3">
            <p className="font-semibold text-slate-900">การแจ้งเตือน</p>
            <span className="text-xs text-slate-500">{unread ? `ยังไม่อ่าน ${unread}` : "อ่านครบแล้ว"}</span>
          </div>
          {!items.length ? <p className="px-4 py-8 text-center text-sm text-slate-400">ยังไม่มีการแจ้งเตือน</p> : (
            <ul className="max-h-96 divide-y divide-slate-100 overflow-y-auto">
              {items.slice(0, 8).map((n) => {
                const st = NOTIF_STYLE[n.kind] ?? { icon: "bell", cls: "bg-slate-100 text-slate-600" };
                return (
                  <li key={n.notification_id}>
                    <button onClick={() => go(n)} className={cx("flex w-full items-start gap-3 px-4 py-3 text-left hover:bg-slate-50", !n.read_at && "bg-teal-50/40")}>
                      <span className={cx("grid size-8 shrink-0 place-items-center rounded-full", st.cls)}><Icon name={st.icon} size={16} /></span>
                      <span className="min-w-0 flex-1 text-sm">
                        <span className={cx("block text-slate-900", !n.read_at && "font-semibold")}>{n.title}</span>
                        <span className="block text-xs text-slate-400">{fmtDateTime(n.created_at)}</span>
                      </span>
                      {!n.read_at && <span className="mt-1.5 size-2 shrink-0 rounded-full bg-teal-500" />}
                    </button>
                  </li>
                );
              })}
            </ul>
          )}
          <Link href="/portal/notifications" onClick={() => setOpen(false)} className="block border-t border-slate-100 px-4 py-2.5 text-center text-sm font-medium text-teal-700 hover:bg-slate-50">
            ดูทั้งหมด
          </Link>
        </div>
      )}
    </div>
  );
}
