import type { ReactNode } from "react";

const STYLES = {
  error: "border-error bg-error-soft text-error",
  warning: "border-amber bg-warning-soft text-warning-text",
  info: "border-primary bg-primary-soft text-ink",
};

export const Message = ({ kind, children }: { kind: keyof typeof STYLES; children: ReactNode }) => (
  <div role={kind === "error" ? "alert" : undefined} className={`rounded-lg border-l-4 px-4 py-3 ${STYLES[kind]}`}>
    {children}
  </div>
);
