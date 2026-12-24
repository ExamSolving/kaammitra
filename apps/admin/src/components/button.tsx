import type { ButtonHTMLAttributes } from "react";

const STYLES = {
  primary: "bg-primary text-white hover:bg-navy",
  secondary: "border border-border bg-surface text-ink hover:border-primary hover:text-primary",
  quiet: "text-primary hover:bg-primary-soft",
  danger: "bg-error text-white hover:brightness-90",
};

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  kind?: keyof typeof STYLES;
  isBusy?: boolean;
}

export const Button = ({
  kind = "primary",
  isBusy = false,
  type = "button",
  className = "",
  disabled,
  ...rest
}: ButtonProps) => (
  <button
    type={type}
    disabled={disabled || isBusy}
    aria-busy={isBusy}
    className={`inline-flex min-h-10 items-center justify-center gap-2 rounded-lg px-4 font-semibold whitespace-nowrap transition disabled:opacity-50 ${STYLES[kind]} ${className}`}
    {...rest}
  />
);
