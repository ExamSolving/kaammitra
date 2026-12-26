import type { Metadata } from "next";
import { Suspense } from "react";
import { ReportsScreen } from "@/features/reports/reports_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.reports };

export default function ReportsPage() {
  return (
    // The tab and the open record are in the address, known only in the browser.
    <Suspense>
      <ReportsScreen />
    </Suspense>
  );
}
