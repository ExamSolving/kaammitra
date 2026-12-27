import type { Metadata } from "next";
import { LegalPage } from "@/features/texts_page";

export const metadata: Metadata = { title: "शर्तें" };

export default function Page() {
  return <LegalPage id="terms" />;
}
