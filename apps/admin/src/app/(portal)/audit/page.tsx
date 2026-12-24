import type { Metadata } from "next";
import { Suspense } from "react";
import { AuditScreen } from "@/features/audit/audit_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.audit };

export default function AuditPage() {
  return (
    // The filters in the address are known only in the browser.
    <Suspense>
      <AuditScreen />
    </Suspense>
  );
}
