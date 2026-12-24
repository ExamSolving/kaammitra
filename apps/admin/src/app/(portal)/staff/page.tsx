import type { Metadata } from "next";
import { StaffScreen } from "@/features/staff/staff_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.staff };

export default function StaffPage() {
  return <StaffScreen />;
}
