"use client";
import { AuthProvider } from "@/components/auth";
import { PortalShell } from "./PortalShell";

export default function PortalLayout({ children }: { children: React.ReactNode }) {
  return (
    <AuthProvider>
      <PortalShell>{children}</PortalShell>
    </AuthProvider>
  );
}
