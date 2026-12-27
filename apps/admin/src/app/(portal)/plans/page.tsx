import type { Metadata } from "next";
import { PlansScreen } from "@/features/plans/plans_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.plans };

export default function PlansPage() {
  return <PlansScreen />;
}
