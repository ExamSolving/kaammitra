import type { Metadata } from "next";
import { Suspense } from "react";
import { WorkersScreen } from "@/features/workers/workers_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.workers };

export default function WorkersPage() {
  return (
    // The open worker and tab are in the address, known only in the browser.
    <Suspense>
      <WorkersScreen />
    </Suspense>
  );
}
