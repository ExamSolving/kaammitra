"use client";

import {
  useId,
  type InputHTMLAttributes,
  type ReactNode,
  type SelectHTMLAttributes,
  type TextareaHTMLAttributes,
} from "react";

interface FieldProps {
  label: string;
  hint?: string;
  error?: string | null;
}

const BOX =
  "w-full rounded-lg border bg-surface px-3 py-2 placeholder:text-border-strong disabled:bg-canvas disabled:text-ink-muted";
const border = (error?: string | null) => (error ? "border-error" : "border-border-strong");

function Field({ label, hint, error, id, children }: FieldProps & { id: string; children: ReactNode }) {
  return (
    <div className="flex flex-col gap-1">
      <label htmlFor={id} className="font-medium">
        {label}
      </label>
      {children}
      {(error || hint) && (
        <p id={`${id}-note`} className={`text-sm ${error ? "text-error" : "text-ink-muted"}`}>
          {error || hint}
        </p>
      )}
    </div>
  );
}

const describe = (id: string, { hint, error }: FieldProps) => ({
  id,
  "aria-invalid": error ? true : undefined,
  "aria-describedby": hint || error ? `${id}-note` : undefined,
});

export function TextField({ label, hint, error, ...rest }: FieldProps & InputHTMLAttributes<HTMLInputElement>) {
  const id = useId();
  const field = { label, hint, error };
  return (
    <Field {...field} id={id}>
      <input {...describe(id, field)} className={`h-11 ${BOX} ${border(error)}`} {...rest} />
    </Field>
  );
}

export function TextArea({ label, hint, error, ...rest }: FieldProps & TextareaHTMLAttributes<HTMLTextAreaElement>) {
  const id = useId();
  const field = { label, hint, error };
  return (
    <Field {...field} id={id}>
      <textarea {...describe(id, field)} rows={3} className={`${BOX} ${border(error)}`} {...rest} />
    </Field>
  );
}

export function SelectField({ label, hint, error, ...rest }: FieldProps & SelectHTMLAttributes<HTMLSelectElement>) {
  const id = useId();
  const field = { label, hint, error };
  return (
    <Field {...field} id={id}>
      <select {...describe(id, field)} className={`h-11 ${BOX} ${border(error)}`} {...rest} />
    </Field>
  );
}

export const CheckField = ({ label, hint, ...rest }: FieldProps & InputHTMLAttributes<HTMLInputElement>) => (
  <label className="flex cursor-pointer items-start gap-3">
    <input type="checkbox" className="mt-0.5 size-5 shrink-0 accent-primary" {...rest} />
    <span>
      <span className="font-medium">{label}</span>
      {hint && <span className="block text-sm text-ink-muted">{hint}</span>}
    </span>
  </label>
);
