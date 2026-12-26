import type { Metadata } from "next";
import { Suspense } from "react";
import { NewsScreen } from "@/features/news/news_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.news };

export default function NewsPage() {
  return (
    // The address says what is open, and only the browser knows it.
    <Suspense>
      <NewsScreen />
    </Suspense>
  );
}
