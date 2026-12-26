"use client";

import Link from "next/link";
import { Badge, type BadgeKind } from "@/components/badge";
import { DataTable, type Column } from "@/components/data_table";
import { useStaff } from "@/features/staff_auth/session";
import { useNames } from "@/features/workers/names";
import { looksAfter } from "@/features/workers/worker";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import type { Job } from "./job";

const text = en.jobs;
const LINK = "font-semibold text-primary underline";

const BADGE: Record<string, BadgeKind> = {
  pending: "warning",
  disputed: "error",
  completed: "success",
  confirmed: "info",
  in_progress: "info",
  awaiting_confirmation: "info",
};

export const JobBadge = ({ status }: { status: string }) => (
  <Badge kind={BADGE[status] ?? "neutral"}>{text.status[status] ?? status}</Badge>
);
export const CustomerLink = ({ job }: { job: Job }) =>
  job.customerName ? (
    <Link href={`/customers?id=${encodeURIComponent(job.customerId)}`} className={LINK}>
      {job.customerName}
    </Link>
  ) : (
    <>{en.formerUser}</>
  );
export const WorkerLink = ({ job }: { job: Job }) =>
  job.workerName ? (
    <Link href={`/workers?id=${encodeURIComponent(job.workerId)}`} className={LINK}>
      {job.workerName}
    </Link>
  ) : (
    <>{en.formerUser}</>
  );

interface JobTableProps<Row extends Job> {
  caption: string;
  rows: Row[] | undefined;
  empty: string;
  error: unknown;
  onRetry: () => void;
  /** More columns after the usual ones. */
  more?: Column<Row>[];
}

/** Enquiries and work, only of the towns that this person looks after. */
export function JobTable<Row extends Job>({ caption, rows, empty, error, onRetry, more = [] }: JobTableProps<Row>) {
  const me = useStaff();
  const names = useNames();
  const columns: Column<Row>[] = [
    {
      header: text.job,
      className: "min-w-44",
      cell: (job) => (
        <>
          <Link href={`/jobs?id=${encodeURIComponent(job.id)}`} className={LINK}>
            {names.serviceNames([job.serviceId])}
          </Link>
          <span className="block text-sm text-ink-muted">{names.placeName(job.areaId)}</span>
        </>
      ),
    },
    { header: text.customer, cell: (job) => <CustomerLink job={job} /> },
    { header: text.worker, cell: (job) => <WorkerLink job={job} /> },
    {
      header: text.when,
      cell: ({ date, slot }) => (
        <span className="whitespace-nowrap">
          {date}, {text.slots[slot] ?? slot}
        </span>
      ),
    },
    { header: text.state, cell: ({ status }) => <JobBadge status={status} /> },
    { header: text.sent, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
    ...more,
  ];
  return (
    <DataTable
      caption={caption}
      columns={columns}
      rows={rows?.filter(({ zoneId }) => looksAfter(me, zoneId))}
      rowKey={({ id }) => id}
      empty={empty}
      error={error}
      onRetry={onRetry}
    />
  );
}
