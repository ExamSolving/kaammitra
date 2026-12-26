"use client";

import Link from "next/link";
import { Message } from "@/components/message";
import { Page } from "@/components/page";
import { errorMessage } from "@/lib/error_message";
import { can, seesWholeAuditLog } from "@/lib/permissions";
import { en } from "@/text/en";
import { useAuditLog } from "./audit/api";
import { AuditTable } from "./audit/audit_table";
import { useAreas, useServices } from "./catalogue/api";
import { useStaffList } from "./staff/api";
import { useHeldReviews } from "./reviews/api";
import { useStaff } from "./staff_auth/session";
import { useQueue } from "./workers/api";
import { isLate, looksAfter } from "./workers/worker";

const text = en.home;

export function HomeScreen() {
  const me = useStaff();
  const canEdit = can(me.role, "catalogue.edit");
  const services = useServices(canEdit);
  const areas = useAreas(canEdit);
  const staff = useStaffList(can(me.role, "staff.manage"));
  const log = useAuditLog({ actorId: seesWholeAuditLog(me.role) ? "" : me.uid, targetId: "", from: "", to: "" }, 5);
  const owners = staff.data?.filter(({ role, status }) => role === "super_admin" && status === "active");

  return (
    <Page title={text.title(me.displayName)} intro={text.intro}>
      {owners?.length === 1 && (
        <Message kind="warning">
          {text.oneOwner}{" "}
          <Link href="/staff" className="font-semibold underline">
            {en.nav.staff}
          </Link>
        </Message>
      )}
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Waiting />
        <HeldReviews />
        {canEdit && (
          <>
            <Count href="/services" label={text.services} items={services.data} error={services.error} />
            <Count href="/localities" label={text.localities} items={areas.data?.localities} error={areas.error} />
          </>
        )}
      </div>
      <section className="flex flex-col gap-3">
        <div className="flex items-baseline justify-between">
          <h2 className="text-xl text-navy">{text.recent}</h2>
          <Link href="/audit" className="font-semibold text-primary">
            {text.seeAll}
          </Link>
        </div>
        <AuditTable entries={log.data} error={log.error} onRetry={() => void log.refetch()} />
      </section>
    </Page>
  );
}

const CARD = "rounded-xl border border-border bg-surface p-5 shadow-card transition hover:border-primary";

function Waiting() {
  const me = useStaff();
  const queue = useQueue();
  const mine = queue.data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  const late = mine?.filter(({ since }) => isLate(since)).length ?? 0;
  return (
    <Link href="/workers" className={CARD}>
      <span className="font-medium text-ink-muted">{text.waiting}</span>
      <span className="my-1 block font-display text-4xl font-semibold text-navy">{mine?.length ?? "–"}</span>
      <span className={`text-sm ${queue.error || late ? "text-warning-text" : "text-success"}`}>
        {queue.error
          ? errorMessage(queue.error)
          : mine && (mine.length === 0 ? text.waitingNone : late ? text.waitingLate(late) : text.waitingInTime)}
      </span>
    </Link>
  );
}

function HeldReviews() {
  const me = useStaff();
  const held = useHeldReviews();
  const mine = held.data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  return (
    <Link href="/reviews" className={CARD}>
      <span className="font-medium text-ink-muted">{text.heldReviews}</span>
      <span className="my-1 block font-display text-4xl font-semibold text-navy">{mine?.length ?? "–"}</span>
      <span className={`text-sm ${held.error || mine?.length ? "text-warning-text" : "text-success"}`}>
        {held.error ? errorMessage(held.error) : mine && (mine.length === 0 ? text.waitingNone : text.heldHint)}
      </span>
    </Link>
  );
}

function Count({
  href,
  label,
  items,
  error,
}: {
  href: string;
  label: string;
  items: { isActive: boolean; isOnline: boolean }[] | undefined;
  error: unknown;
}) {
  const offline = items?.filter((item) => !item.isOnline).length ?? 0;
  return (
    <Link
      href={href}
      className={CARD}
    >
      <span className="font-medium text-ink-muted">{label}</span>
      <span className="my-1 block font-display text-4xl font-semibold text-navy">
        {items?.filter((item) => item.isActive).length ?? "–"}
      </span>
      <span className={`text-sm ${error || offline ? "text-warning-text" : "text-success"}`}>
        {error ? errorMessage(error) : items && (offline ? text.onlyInApp(offline) : text.allOnline)}
      </span>
    </Link>
  );
}
