import type { Metadata } from "next";
import { Suspense } from "react";
import { StatisticsScreen } from "@/features/statistics/statistics_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.statistics };

export default function StatisticsPage() {
  return (
    // The address says what is open, and only the browser knows it.
    <Suspense>
      <StatisticsScreen />
    </Suspense>
  );
}
