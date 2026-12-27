"use client";

import { useId, type InputHTMLAttributes, type ReactNode } from "react";

const NOTES = {
  error: "border-error/30 bg-error-soft text-error",
  warning: "border-amber/50 bg-warning-soft text-warning-text",
  info: "border-primary/20 bg-primary-soft text-ink",
};

export const Note = ({ kind, children }: { kind: keyof typeof NOTES; children: ReactNode }) => (
  <div role={kind === "error" ? "alert" : undefined} className={`rounded-xl border px-4 py-3 ${NOTES[kind]}`}>
    {children}
  </div>
);

export const Card = ({ children, className = "" }: { children: ReactNode; className?: string }) => (
  <section className={`rounded-2xl border border-border bg-surface p-5 shadow-card sm:p-7 ${className}`}>{children}</section>
);

interface TextFieldProps extends InputHTMLAttributes<HTMLInputElement> {
  label: string;
  hint?: string;
  error?: string | null;
}

export function TextField({ label, hint, error, ...rest }: TextFieldProps) {
  const id = useId();
  return (
    <div className="flex flex-col gap-1.5">
      <label htmlFor={id} className="font-medium">
        {label}
      </label>
      <input
        id={id}
        aria-invalid={error ? true : undefined}
        aria-describedby={hint || error ? `${id}-note` : undefined}
        className={`h-13 w-full rounded-xl border bg-surface px-4 text-lg disabled:bg-canvas disabled:text-ink-muted ${error ? "border-error" : "border-border-strong"}`}
        {...rest}
      />
      {(error || hint) && (
        <p id={`${id}-note`} className={`text-sm ${error ? "text-error" : "text-ink-muted"}`}>
          {error || hint}
        </p>
      )}
    </div>
  );
}

const PATHS = {
  check: "m5 12.5 4.5 4.5L19 7.5",
  shield: "M12 3 5 6v5.5c0 4.3 2.9 7.6 7 9.5 4.1-1.9 7-5.2 7-9.5V6ZM9 12l2.2 2.2L15.2 10",
  clock: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM12 7v5l3.5 2",
  person: "M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8ZM4 21a8 8 0 0 1 16 0",
  cross: "m7 7 10 10M17 7 7 17",
} as const;

/** Decoration only. The words beside it carry the meaning. */
export const Icon = ({ name, className = "size-5" }: { name: keyof typeof PATHS; className?: string }) => (
  <svg aria-hidden viewBox="0 0 24 24" className={`shrink-0 ${className}`} fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round">
    <path d={PATHS[name]} />
  </svg>
);
