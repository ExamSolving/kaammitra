"use client";

import Link from "next/link";
import { Message } from "@/components/message";
import { Page } from "@/components/page";
import { errorMessage } from "@/lib/error_message";
import { indiaToday } from "@/lib/format";
import { can, seesWholeAuditLog } from "@/lib/permissions";
import { en } from "@/text/en";
import { useAuditLog } from "./audit/api";
import { AuditTable } from "./audit/audit_table";
import { useAreas, useServices } from "./catalogue/api";
import { useStaffList } from "./staff/api";
import { useBookingList, useEnquiries } from "./jobs/api";
import { needsCall } from "./jobs/job";
import { usePaymentsToCheck } from "./payments/api";
import { useReports } from "./reports/api";
import { useHeldReviews } from "./reviews/api";
import { useStaff } from "./staff_auth/session";
import { ALL_ZONES, useStats } from "./statistics/api";
import { isOverdue, useTickets } from "./support/api";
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
      <Yesterday />
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Unanswered />
        <Complaints />
        <Waiting />
        <HeldReviews />
        <OpenReports />
        <OpenQuestions />
        {can(me.role, "payments.view") && <PaymentsToCheck />}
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

/** What the town did on the last finished day. */
function Yesterday() {
  const me = useStaff();
  const { data } = useStats(me.zoneIds[0] ?? ALL_ZONES, 2);
  const day = data?.find(({ date }) => date !== indiaToday());
  if (!day) return null;
  return (
    <Link href="/statistics" className={`${CARD} flex flex-wrap gap-x-8 gap-y-2`}>
      <span className="font-medium text-ink-muted">{text.lastDay(day.date)}</span>
      {(["newCustomers", "enquiries", "accepted", "completed"] as const).map((field) => (
        <span key={field}>
          <strong className="text-navy">{day[field] ?? "–"}</strong> {en.statistics.fields[field]}
        </span>
      ))}
    </Link>
  );
}

function Unanswered() {
  const me = useStaff();
  const { data, error } = useEnquiries("pending");
  const mine = data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  const late = mine?.filter((enquiry) => needsCall(enquiry)).length ?? 0;
  return (
    <ToDo
      href="/enquiries"
      label={text.unanswered}
      count={mine?.length}
      error={error}
      isWarning={late > 0}
      hint={mine?.length ? (late ? text.callNow(late) : text.stillInTime) : text.waitingNone}
    />
  );
}

function Complaints() {
  const me = useStaff();
  const { data, error } = useBookingList("disputed");
  const mine = data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  return (
    <ToDo
      href="/jobs"
      label={text.complaints}
      count={mine?.length}
      error={error}
      isWarning={!!mine?.length}
      hint={mine?.length ? text.complaintsHint : text.waitingNone}
    />
  );
}

function Waiting() {
  const me = useStaff();
  const queue = useQueue();
  const mine = queue.data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  const late = mine?.filter(({ since }) => isLate(since)).length ?? 0;
  return (
    <ToDo
      href="/workers"
      label={text.waiting}
      count={mine?.length}
      error={queue.error}
      isWarning={late > 0}
      hint={mine?.length ? (late ? text.waitingLate(late) : text.waitingInTime) : text.waitingNone}
    />
  );
}

function HeldReviews() {
  const me = useStaff();
  const { data, error } = useHeldReviews();
  const mine = data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  return (
    <ToDo
      href="/reviews"
      label={text.heldReviews}
      count={mine?.length}
      error={error}
      isWarning={!!mine?.length}
      hint={mine?.length ? text.heldHint : text.waitingNone}
    />
  );
}

function PaymentsToCheck() {
  const { data, error } = usePaymentsToCheck();
  return (
    <ToDo
      href="/payments?tab=review"
      label={text.paymentsToCheck}
      count={data?.length}
      error={error}
      isWarning={!!data?.length}
      hint={data?.length ? text.paymentsHint : text.waitingNone}
    />
  );
}

function OpenReports() {
  const me = useStaff();
  const { data, error } = useReports(false);
  const mine = data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  const urgent = mine?.filter(({ isUrgent }) => isUrgent).length ?? 0;
  return (
    <ToDo
      href="/reports"
      label={text.openReports}
      count={mine?.length}
      error={error}
      isWarning={urgent > 0}
      hint={mine?.length ? (urgent ? text.urgentReports(urgent) : text.notUrgent) : text.waitingNone}
    />
  );
}

function OpenQuestions() {
  const { data, error } = useTickets(false);
  const waiting = data?.filter(({ status }) => status === "open");
  const late = waiting?.filter((ticket) => isOverdue(ticket)).length ?? 0;
  return (
    <ToDo
      href="/support"
      label={text.openQuestions}
      count={waiting?.length}
      error={error}
      isWarning={late > 0}
      hint={waiting?.length ? (late ? text.waitingLate(late) : text.waitingInTime) : text.waitingNone}
    />
  );
}

/** How much waits, and whether it is urgent. */
const ToDo = ({
  href,
  label,
  count,
  error,
  isWarning,
  hint,
}: {
  href: string;
  label: string;
  count: number | undefined;
  error: unknown;
  isWarning: boolean;
  hint: string;
}) => (
  <Link href={href} className={CARD}>
    <span className="font-medium text-ink-muted">{label}</span>
    <span className="my-1 block font-display text-4xl font-semibold text-navy">{count ?? "–"}</span>
    <span className={`text-sm ${error || isWarning ? "text-warning-text" : "text-success"}`}>
      {error ? errorMessage(error) : count !== undefined && hint}
    </span>
  </Link>
);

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
