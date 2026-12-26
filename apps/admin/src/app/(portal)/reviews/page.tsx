import type { Metadata } from "next";
import { Suspense } from "react";
import { ReviewsScreen } from "@/features/reviews/reviews_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.reviews };

export default function ReviewsPage() {
  return (
    // The tab and the worker are in the address, known only in the browser.
    <Suspense>
      <ReviewsScreen />
    </Suspense>
  );
}
