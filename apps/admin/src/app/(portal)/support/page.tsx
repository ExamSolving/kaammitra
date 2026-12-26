import type { Metadata } from "next";
import { Suspense } from "react";
import { SupportScreen } from "@/features/support/support_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.support };

export default function SupportPage() {
  return (
    // The tab and the open record are in the address, known only in the browser.
    <Suspense>
      <SupportScreen />
    </Suspense>
  );
}
