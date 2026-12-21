"use client";
import { useRouter } from "next/navigation";
import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from "react";
import { api } from "@/lib/client";
import type { Role } from "@/lib/roles";
import { PrivacyGate } from "./privacy";
import { Loading } from "./ui";

export type Me = {
  user_id: number;
  email: string;
  full_name: string;
  phone: string | null;
  /** pet owners: version of their own profile photo (GET /api/portal/avatar), null = none */
  avatar_version?: string | number | null;
  roles: Role[];
  owner_id: number | null;
  /** staff: their clinic. Pet owner: the linked clinic being viewed (null = not linked to any clinic yet) */
  clinic: { clinic_id: number; name: string; status: "pending_license" | "active" | "suspended"; clinic_type: string; logo_version: number | null } | null;
  /** pet owners only: every clinic the account is linked to */
  clinics?: { clinic_id: number; owner_id: number; hn: string; clinic_name: string; province: string | null }[];
  /** PDPA: accepted the current privacy notice (false → asked before anything else) */
  privacy_ok: boolean;
  privacy_version: string | null;
  /** pet owners: consent to AI slip reading */
  ai_scan_consent: boolean;
};

const Ctx = createContext<Me | null>(null);
const PatchCtx = createContext<(patch: Partial<Me>) => void>(() => {});
export const useMe = () => useContext(Ctx)!;
/** Updates the signed-in user on every screen after an edit (name, profile photo). */
export const usePatchMe = () => useContext(PatchCtx);
export const useHasRole = (...roles: Role[]) => {
  const me = useMe();
  return me.roles.some((r) => roles.includes(r));
};

export async function logout() {
  await fetch("/api/auth/logout", { method: "POST" });
  window.location.href = "/login";
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [me, setMe] = useState<Me | null>(null);
  const [gate, setGate] = useState<Me | null>(null);
  const router = useRouter();
  const patchMe = useCallback((patch: Partial<Me>) => setMe((m) => m && { ...m, ...patch }), []);
  useEffect(() => {
    api<Me>("/auth/me")
      .then((m) => {
        // PDPA: the current privacy notice is accepted before any other screen (accounts from before it, or after a change)
        if (!m.privacy_ok) return setGate(m);
        // a clinic whose licence is not verified yet only gets the onboarding screen (staff; owner
        // accounts belong to no clinic and only ever see clinics that are active)
        const staff = m.roles.some((r) => r !== "OWNER");
        if (staff && m.clinic?.status !== "active") router.replace("/onboarding");
        else setMe(m);
      })
      .catch(() => {});
  }, [router]);
  if (gate) return <PrivacyGate name={gate.full_name} isNew={!gate.privacy_version} onAccepted={() => window.location.reload()} onLogout={logout} />;
  if (!me) return <Loading />;
  return (
    <PatchCtx.Provider value={patchMe}>
      <Ctx.Provider value={me}>{children}</Ctx.Provider>
    </PatchCtx.Provider>
  );
}
