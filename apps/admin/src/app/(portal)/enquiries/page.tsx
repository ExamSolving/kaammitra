import type { Metadata } from "next";
import { Suspense } from "react";
import { EnquiriesScreen } from "@/features/jobs/enquiries_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.enquiries };

export default function EnquiriesPage() {
  return (
    // The address says what is open, and only the browser knows it.
    <Suspense>
      <EnquiriesScreen />
    </Suspense>
  );
}
