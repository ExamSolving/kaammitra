import type { Metadata } from "next";
import { LegalPage } from "@/features/texts_page";

export const metadata: Metadata = { title: "गोपनीयता" };

export default function Page() {
  return <LegalPage id="privacy" />;
}
