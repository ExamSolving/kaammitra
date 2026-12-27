import type { Metadata } from "next";
import { ReceiptPage } from "@/features/receipt";

export const metadata: Metadata = { title: "रसीद" };

export default function Page() {
  return <ReceiptPage />;
}
