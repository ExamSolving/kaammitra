import type { Metadata } from "next";
import { LegalText } from "@/features/public/legal_text";
import { publicText as text } from "@/features/public/text";

export const metadata: Metadata = { title: { absolute: `${text.privacy} · KaamMitra` } };

export default function PrivacyPage() {
  return (
    <>
      <h1 className="text-3xl text-navy">{text.privacy}</h1>
      <LegalText id="privacy" />
    </>
  );
}
