import type { Metadata } from "next";
import { ServicesScreen } from "@/features/catalogue/services_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.services };

export default function ServicesPage() {
  return <ServicesScreen />;
}
