"use client";

import Image from "next/image";
import Link from "next/link";
import type { ReactNode } from "react";
import { useText } from "@/text/text";

/** Head and foot of every page. */
export function Frame({ children }: { children: ReactNode }) {
  const { text, language, change } = useText();
  return (
    <div className="flex min-h-dvh flex-col">
      <header className="print:static sticky top-0 z-10 border-b border-border bg-surface/95 backdrop-blur">
        <div className="mx-auto flex max-w-5xl items-center justify-between gap-4 px-4 py-3 sm:px-6">
          <Link href="/" className="flex items-center gap-2">
            <Image src="/mark.png" alt="" width={40} height={32} unoptimized priority />
            <Image src="/wordmark.png" alt="KaamMitra" width={130} height={22} unoptimized priority />
          </Link>
          <button
            type="button"
            lang={language === "hi" ? "en" : "hi"}
            aria-label={text.languageLabel}
            onClick={change}
            className="min-h-10 rounded-full border border-border px-4 font-semibold text-primary hover:border-primary"
          >
            {text.language}
          </button>
        </div>
      </header>
      <main className="flex-1">{children}</main>
      <footer className="print:hidden border-t border-border bg-surface">
        <nav className="mx-auto flex max-w-5xl flex-wrap gap-x-6 gap-y-2 px-4 py-5 font-medium text-ink-muted sm:px-6">
          <Link href="/refunds" className="hover:text-primary">{text.refunds}</Link>
          <Link href="/terms" className="hover:text-primary">{text.terms}</Link>
          <Link href="/privacy" className="hover:text-primary">{text.privacy}</Link>
          <span className="sm:ml-auto">KaamMitra · Padrauna</span>
        </nav>
      </footer>
    </div>
  );
}

export const Narrow = ({ children }: { children: ReactNode }) => (
  <div className="mx-auto flex max-w-xl flex-col gap-5 px-4 py-6 sm:px-6 sm:py-10">{children}</div>
);
