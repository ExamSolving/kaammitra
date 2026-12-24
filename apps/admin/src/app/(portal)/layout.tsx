"use client";

import type { ReactNode } from "react";
import { Shell } from "@/components/shell";
import { LoginScreen } from "@/features/staff_auth/login_screen";
import { useSession } from "@/features/staff_auth/session";

/** The address stays the same, so people return to the page they wanted. */
export default function PortalLayout({ children }: { children: ReactNode }) {
  const { session } = useSession();
  return session.state === "ready" ? <Shell>{children}</Shell> : <LoginScreen session={session} />;
}
