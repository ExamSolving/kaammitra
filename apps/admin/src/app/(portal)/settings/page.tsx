import type { Metadata } from "next";
import { SettingsScreen } from "@/features/config/settings_screen";
import { en } from "@/text/en";

export const metadata: Metadata = { title: en.nav.settings };

export default function SettingsPage() {
  return <SettingsScreen />;
}
