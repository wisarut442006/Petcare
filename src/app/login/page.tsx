"use client";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { AuthLayout, GoogleButton, PasswordInput } from "@/components/AuthLayout";
import { Button, cx, ErrorBox, Field, Input } from "@/components/ui";
import { useApi } from "@/lib/client";
import { canAccessPath, homeFor, ROLE_LABEL, type Role } from "@/lib/roles";

// Demo accounts from `npm run db:reset` — listed on the login page only in development, or when
// NEXT_PUBLIC_SHOW_DEMO_ACCOUNTS=1 (never on a real deployment: the password is public).
const DEMO_PASSWORD = "password123";
const SHOW_DEMO = process.env.NODE_ENV !== "production" || process.env.NEXT_PUBLIC_SHOW_DEMO_ACCOUNTS === "1";
const DEMO: { group: string; note?: string; accounts: { email: string; role: Role; name: string }[] }[] = [
  {
    group: "เจ้าของสัตว์เลี้ยง",
    note: "ผูกกับทั้ง 2 คลินิก · ข้าวปั้น มะลิ โมจิ",
    accounts: [{ email: "owner@vet.local", role: "OWNER", name: "วิภาวดี ศรีสุข" }],
  },
  {
    group: "คลินิก 1 · โรงพยาบาลสัตว์ ตัวอย่าง",
    accounts: [
      { email: "manager@vet.local", role: "MANAGER", name: "สมศักดิ์ ใจดี" },
      { email: "reception@vet.local", role: "RECEPTIONIST", name: "มาลี ยิ้มแย้ม" },
      { email: "vet@vet.local", role: "VET", name: "สพ.ญ. ณัฐธิดา" },
      { email: "vet2@vet.local", role: "VET", name: "น.สพ. ธนกร" },
      { email: "nurse@vet.local", role: "NURSE", name: "ปวีณา ช่วยงาน" },
    ],
  },
  {
    group: "คลินิก 2 · คลินิกรักษ์สัตว์ นนทบุรี",
    accounts: [
      { email: "c2-manager@vet.local", role: "MANAGER", name: "อรอุมา รักษ์ดี" },
      { email: "c2-reception@vet.local", role: "RECEPTIONIST", name: "จิราพร ต้อนรับ" },
      { email: "c2-vet@vet.local", role: "VET", name: "สพ.ญ. พิมพ์ชนก" },
      { email: "c2-nurse@vet.local", role: "NURSE", name: "สมหญิง เอาใจใส่" },
    ],
  },
];

const OAUTH_ERRORS: Record<string, string> = {
  google_not_configured: "ยังไม่ได้ตั้งค่าการเข้าสู่ระบบด้วย Google",
  google_cancelled: "ยกเลิกการเข้าสู่ระบบด้วย Google แล้ว",
  google_state: "การเข้าสู่ระบบด้วย Google หมดเวลา กรุณาลองอีกครั้ง",
  google_failed: "เข้าสู่ระบบด้วย Google ไม่สำเร็จ กรุณาลองอีกครั้ง",
  google_other_account: "อีเมลนี้เชื่อมกับบัญชี Google อื่นอยู่แล้ว",
  inactive: "บัญชีนี้ถูกระงับการใช้งาน",
};

export default function LoginPage() {
  return (
    <Suspense>
      <LoginForm />
    </Suspense>
  );
}

function LoginForm() {
  const params = useSearchParams();
  const next = params.get("next");
  const providers = useApi<{ google: boolean }>("/auth/providers");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(OAUTH_ERRORS[params.get("error") ?? ""] ?? null);
  const [loading, setLoading] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    await signIn(email, password);
  }

  async function signIn(email: string, password: string) {
    setLoading(true);
    setError(null);
    try {
      const r = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const data = await r.json();
      if (!r.ok) throw new Error(data.error);
      const roles = data.user.roles as Role[];
      window.location.href = next && next.startsWith("/") && canAccessPath(roles, next) ? next : homeFor(roles);
    } catch (err) {
      setError((err as Error).message);
      setLoading(false);
    }
  }

  return (
    <AuthLayout title="เข้าสู่ระบบ" subtitle="สำหรับเจ้าหน้าที่ สัตวแพทย์ และเจ้าของสัตว์เลี้ยง">
      <form onSubmit={submit} className="mt-8 space-y-4">
        <ErrorBox error={error} />
        <Field label="อีเมล">
          <Input type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="name@example.com" />
        </Field>
        <div>
          <div className="mb-1 flex items-baseline justify-between">
            <label htmlFor="password" className="text-sm font-medium text-slate-700">
              รหัสผ่าน
            </label>
            <Link href="/forgot-password" className="text-xs font-medium text-teal-700 hover:underline">
              ลืมรหัสผ่าน?
            </Link>
          </div>
          <PasswordInput id="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
        </div>
        <Button type="submit" loading={loading} className="w-full">
          เข้าสู่ระบบ
        </Button>
      </form>

      <GoogleButton enabled={providers.data?.google ?? (providers.error ? false : undefined)} next={next} />

      <p className="mt-6 text-center text-sm text-slate-600">
        เจ้าของสัตว์เลี้ยงที่ยังไม่มีบัญชี?{" "}
        <Link href="/register" className="font-medium text-teal-700 hover:underline">
          สมัครสมาชิก
        </Link>
      </p>
      <p className="mt-2 text-center text-xs">
        <Link href="/privacy" className="text-slate-500 hover:text-teal-700 hover:underline">นโยบายความเป็นส่วนตัว</Link>
      </p>

      {SHOW_DEMO && (
        <section className="mt-8 rounded-xl bg-white p-4 ring-1 ring-slate-200">
          <div className="mb-3 flex items-baseline justify-between gap-2">
            <p className="text-sm font-semibold text-slate-900">บัญชีทดลอง</p>
            <p className="text-xs text-slate-500">รหัสผ่าน <span className="font-mono">{DEMO_PASSWORD}</span> · กดเพื่อเข้าสู่ระบบ</p>
          </div>
          <div className="space-y-4">
            {DEMO.map((g) => (
              <div key={g.group}>
                <p className="mb-1.5 text-xs font-medium text-slate-500">{g.group}{g.note && <span className="font-normal text-slate-400"> — {g.note}</span>}</p>
                <div className="grid gap-2 sm:grid-cols-2">
                  {g.accounts.map((d) => (
                    <button
                      key={d.email}
                      type="button"
                      disabled={loading}
                      onClick={() => {
                        setEmail(d.email);
                        setPassword(DEMO_PASSWORD);
                        signIn(d.email, DEMO_PASSWORD);
                      }}
                      className={cx(
                        "rounded-lg px-3 py-2 text-left text-xs ring-1 transition hover:bg-teal-50 hover:ring-teal-300 disabled:opacity-50",
                        d.role === "OWNER" ? "bg-amber-50/60 ring-amber-200 sm:col-span-2" : "ring-slate-200",
                      )}
                    >
                      <span className="flex items-center justify-between gap-2">
                        <span className="font-medium text-slate-900">{ROLE_LABEL[d.role]}</span>
                        <span className="truncate text-slate-500">{d.name}</span>
                      </span>
                      <span className="block truncate text-slate-500">{d.email}</span>
                    </button>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </section>
      )}
    </AuthLayout>
  );
}
