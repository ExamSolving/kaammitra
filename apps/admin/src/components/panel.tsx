import type { ReactNode } from "react";

/** A card with a list of facts. */
export const Panel = ({ title, children }: { title: string; children: ReactNode }) => (
  <section className="rounded-xl border border-border bg-surface p-5 shadow-card">
    <h3 className="mb-3 text-xl text-navy">{title}</h3>
    <dl className="grid grid-cols-[minmax(7rem,auto)_1fr] gap-x-5 gap-y-2">{children}</dl>
  </section>
);

export const Fact = ({ label, children }: { label: string; children: ReactNode }) => (
  <>
    <dt className="text-ink-muted">{label}</dt>
    <dd className="break-words whitespace-pre-wrap">{children}</dd>
  </>
);
