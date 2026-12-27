"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import type { ReactNode } from "react";
import { useSession, useStaff } from "@/features/staff_auth/session";
import { isEmulator } from "@/lib/firebase";
import { can, type Permission } from "@/lib/permissions";
import { en } from "@/text/en";
import { Icon, type IconName } from "./icon";

const MENU: { path: string; name: IconName & keyof typeof en.nav; permission?: Permission }[] = [
  { path: "/", name: "home" },
  { path: "/enquiries", name: "enquiries", permission: "enquiries.view" },
  { path: "/jobs", name: "jobs", permission: "bookings.view" },
  { path: "/customers", name: "customers", permission: "customers.view" },
  { path: "/workers", name: "workers", permission: "workers.review" },
  { path: "/reviews", name: "reviews", permission: "reviews.moderate" },
  { path: "/reports", name: "reports", permission: "reports.resolve" },
  { path: "/support", name: "support", permission: "reports.resolve" },
  { path: "/news", name: "news", permission: "broadcasts.send" },
  { path: "/plans", name: "plans", permission: "payments.view" },
  { path: "/payments", name: "payments", permission: "payments.view" },
  { path: "/statistics", name: "statistics", permission: "analytics.view" },
  { path: "/services", name: "services", permission: "catalogue.edit" },
  { path: "/localities", name: "localities", permission: "catalogue.edit" },
  { path: "/staff", name: "staff", permission: "staff.manage" },
  { path: "/audit", name: "audit", permission: "audit.view" },
  { path: "/settings", name: "settings", permission: "config.edit" },
];

/** On narrow screens the menu moves to the top and shows pictures only. */
export function Shell({ children }: { children: ReactNode }) {
  const { signOut } = useSession();
  const staff = useStaff();
  const path = usePathname();
  const item =
    "flex min-h-10 items-center gap-3 rounded-lg px-3 font-medium text-ink-muted hover:bg-canvas hover:text-ink";

  return (
    <div className="flex min-h-dvh flex-col lg:flex-row">
      <aside className="z-20 flex items-center gap-2 border-b border-border bg-surface px-3 py-2 max-lg:sticky max-lg:top-0 lg:sticky lg:top-0 lg:h-dvh lg:w-60 lg:flex-col lg:items-stretch lg:border-r lg:border-b-0 lg:p-4">
        <Link href="/" className="flex items-center gap-2 lg:mb-6 lg:px-2 lg:py-1">
          <Image src="/mark.png" alt="" width={40} height={32} unoptimized priority />
          <Image src="/wordmark.png" alt={en.appName} width={130} height={22} unoptimized priority className="max-lg:hidden" />
        </Link>
        <nav aria-label={en.nav.label} className="flex flex-1 gap-1 overflow-x-auto lg:flex-col">
          {MENU.filter(({ permission }) => !permission || can(staff.role, permission)).map((entry) => {
            const isCurrent = path === entry.path;
            return (
              <Link
                key={entry.path}
                href={entry.path}
                title={en.nav[entry.name]}
                aria-current={isCurrent ? "page" : undefined}
                className={`${item} ${isCurrent ? "bg-primary-soft! text-primary!" : ""}`}
              >
                <Icon name={entry.name} />
                <span className="max-lg:sr-only">{en.nav[entry.name]}</span>
              </Link>
            );
          })}
        </nav>
        <div className="flex items-center gap-2 lg:flex-col lg:items-stretch lg:border-t lg:border-border lg:pt-4">
          <div className="min-w-0 px-3 max-lg:hidden">
            <p className="truncate font-semibold">{staff.displayName || staff.email}</p>
            <p className="text-sm text-ink-muted">{en.roles[staff.role]}</p>
          </div>
          <button type="button" className={item} title={en.nav.signOut} onClick={() => void signOut()}>
            <Icon name="signOut" />
            <span className="max-lg:sr-only">{en.nav.signOut}</span>
          </button>
        </div>
      </aside>
      <main className="min-w-0 flex-1">
        {isEmulator && (
          <p className="bg-warning-soft px-4 py-1.5 text-center text-sm text-warning-text">{en.login.emulator}</p>
        )}
        {children}
      </main>
    </div>
  );
}
