import type { Metadata } from "next";
import { Suspense } from "react";
import { JobsScreen } from "@/features/jobs/jobs_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.jobs };

export default function JobsPage() {
  return (
    // The address says what is open, and only the browser knows it.
    <Suspense>
      <JobsScreen />
    </Suspense>
  );
}
