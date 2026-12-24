"use client";

import type { ReactNode } from "react";
import { useStaff } from "@/features/staff_auth/session";
import { can, type Permission } from "@/lib/permissions";
import { en } from "@/text/en";
import { Message } from "./message";

interface PageProps {
  title: string;
  intro?: string;
  /** The page shows a refusal instead of its content without it. */
  permission?: Permission;
  actions?: ReactNode;
  children: ReactNode;
}

export function Page({ title, intro, permission, actions, children }: PageProps) {
  const { role } = useStaff();
  const isAllowed = !permission || can(role, permission);
  return (
    <div className="mx-auto flex max-w-6xl flex-col gap-6 p-4 sm:p-8">
      <header className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-3xl text-navy">{title}</h1>
          {intro && <p className="mt-1 max-w-2xl text-ink-muted">{intro}</p>}
        </div>
        {isAllowed && actions && <div className="flex flex-wrap gap-3">{actions}</div>}
      </header>
      {isAllowed ? children : <Message kind="warning">{en.noPermission}</Message>}
    </div>
  );
}
