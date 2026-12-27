import type { Metadata } from "next";
import { Suspense } from "react";
import { PaymentsScreen } from "@/features/payments/payments_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.payments };

export default function PaymentsPage() {
  return (
    <Suspense>
      <PaymentsScreen />
    </Suspense>
  );
}
