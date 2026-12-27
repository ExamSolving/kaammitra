import type { Metadata } from "next";
import { RefundPage } from "@/features/texts_page";

export const metadata: Metadata = { title: "पैसे वापस" };

export default function Page() {
  return <RefundPage />;
}
