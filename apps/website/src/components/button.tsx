import type { ButtonHTMLAttributes } from "react";

const STYLES = {
  primary: "bg-primary text-white shadow-card hover:bg-navy",
  secondary: "border border-input-border bg-surface text-ink hover:border-primary hover:text-primary",
  quiet: "text-primary hover:bg-primary-soft",
};

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  kind?: keyof typeof STYLES;
  isBusy?: boolean;
}

export const Button = ({ kind = "primary", isBusy = false, type = "button", className = "", disabled, ...rest }: ButtonProps) => (
  <button
    type={type}
    disabled={disabled || isBusy}
    aria-busy={isBusy}
    className={`inline-flex min-h-12 items-center justify-center gap-2 rounded-xl px-5 py-2 font-semibold transition disabled:opacity-50 ${STYLES[kind]} ${className}`}
    {...rest}
  />
);
