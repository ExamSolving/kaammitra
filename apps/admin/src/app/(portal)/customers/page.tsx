import type { Metadata } from "next";
import { Suspense } from "react";
import { CustomersScreen } from "@/features/customers/customers_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.customers };

export default function CustomersPage() {
  return (
    // The address says what is open, and only the browser knows it.
    <Suspense>
      <CustomersScreen />
    </Suspense>
  );
}
