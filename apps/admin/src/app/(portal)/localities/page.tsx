import type { Metadata } from "next";
import { LocalitiesScreen } from "@/features/catalogue/localities_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.localities };

export default function LocalitiesPage() {
  return <LocalitiesScreen />;
}
