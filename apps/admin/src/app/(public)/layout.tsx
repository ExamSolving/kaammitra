import Image from "next/image";
import Link from "next/link";
import type { ReactNode } from "react";
import { publicText } from "@/features/public/text";

/** Pages for everybody, until the website of apps/website goes live (M19). */
export default function PublicLayout({ children }: { children: ReactNode }) {
  return (
    <div className="mx-auto flex min-h-dvh max-w-2xl flex-col gap-8 p-5 sm:p-10">
      <header className="flex items-center gap-2">
        <Image src="/mark.png" alt="" width={40} height={32} unoptimized priority />
        <Image src="/wordmark.png" alt="KaamMitra" width={130} height={22} unoptimized priority />
      </header>
      <main className="flex flex-1 flex-col gap-6">{children}</main>
      <footer className="flex flex-wrap gap-5 border-t border-border pt-5 font-semibold text-primary">
        <Link href="/privacy">{publicText.privacy}</Link>
        <Link href="/terms">{publicText.terms}</Link>
        <Link href="/delete-account">{publicText.deleteTitle}</Link>
      </footer>
    </div>
  );
}
