import type { ReactNode } from "react";

const STYLES = {
  success: "bg-success-soft text-success",
  neutral: "bg-canvas text-ink-muted",
  info: "bg-primary-soft text-primary",
  warning: "bg-warning-soft text-warning-text",
  error: "bg-error-soft text-error",
};

export type BadgeKind = keyof typeof STYLES;

export const Badge = ({ kind, children }: { kind: BadgeKind; children: ReactNode }) => (
  <span className={`inline-block rounded-full px-2.5 py-0.5 text-sm font-medium whitespace-nowrap ${STYLES[kind]}`}>
    {children}
  </span>
);
