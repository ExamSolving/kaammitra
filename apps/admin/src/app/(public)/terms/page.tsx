import type { Metadata } from "next";
import { LegalText } from "@/features/public/legal_text";
import { publicText as text } from "@/features/public/text";

export const metadata: Metadata = { title: { absolute: `${text.terms} · KaamMitra` } };

export default function TermsPage() {
  return (
    <>
      <h1 className="text-3xl text-navy">{text.terms}</h1>
      <LegalText id="terms" />
    </>
  );
}
