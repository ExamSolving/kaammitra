"use client";

import notices from "@legal/notices_v1.json";
import { Card } from "@/components/ui";
import { useText } from "@/text/text";

const Sheet = ({ title, children }: { title: string; children: React.ReactNode }) => (
  <div className="mx-auto flex max-w-2xl flex-col gap-6 px-4 py-8 sm:px-6">
    <h1 className="text-3xl text-navy">{title}</h1>
    <Card className="flex flex-col gap-5">{children}</Card>
  </div>
);

/** The same texts as in the app. */
export function LegalPage({ id }: { id: keyof typeof notices }) {
  const { text, language } = useText();
  return (
    <Sheet title={text[id]}>
      {notices[id].map(({ title, body }) => (
        <section key={title.en}>
          <h2 className="text-xl text-navy">{title[language]}</h2>
          <p className="mt-1">{body[language]}</p>
        </section>
      ))}
    </Sheet>
  );
}

export function RefundPage() {
  const { text } = useText();
  return (
    <Sheet title={text.refunds}>
      {text.refundText.map((line) => (
        <p key={line}>{line}</p>
      ))}
    </Sheet>
  );
}
