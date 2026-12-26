"use client";

import Link from "next/link";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { Message } from "@/components/message";
import { Fact, Panel } from "@/components/panel";
import { PhoneLink } from "@/components/phone_link";
import { useJobsOf } from "@/features/jobs/api";
import { JobTable } from "@/features/jobs/job_table";
import { useReportsAbout } from "@/features/reports/api";
import { useStaff } from "@/features/staff_auth/session";
import { useNames } from "@/features/workers/names";
import { looksAfter } from "@/features/workers/worker";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useCustomer } from "./api";
import { BlockDialog, UnblockDialog } from "./block_dialog";

const text = en.customers;

export function CustomerDetail({ uid }: { uid: string }) {
  const me = useStaff();
  const names = useNames();
  const { data: customer, error } = useCustomer(uid);
  const jobs = useJobsOf(uid, "customerId");
  const reports = useReportsAbout(uid);
  const [open, setOpen] = useState<"block" | "unblock" | null>(null);
  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  if (customer === undefined) return <p aria-busy>{en.loading}</p>;
  if (!customer) return <Message kind="warning">{en.errors["not-found"]}</Message>;

  const { block } = customer;
  const isMine = !names.isReady || looksAfter(me, names.zoneOf(customer.homeAreaId));
  return (
    <div className="flex flex-col gap-6">
      <div className="flex flex-wrap items-center gap-3">
        <h2 className="text-2xl text-navy">{customer.name || en.formerUser}</h2>
        {customer.status !== "active" && <Badge kind="error">{text.status[customer.status] ?? customer.status}</Badge>}
        {isMine && customer.status !== "deleted" && (
          <div className="ml-auto flex gap-2">
            {block && <Button onClick={() => setOpen("unblock")}>{text.unblock}</Button>}
            <Button kind="secondary" onClick={() => setOpen("block")}>
              {block ? text.changeBlock : text.block}
            </Button>
          </div>
        )}
      </div>
      {!isMine && <Message kind="warning">{text.otherTown}</Message>}
      {block && (
        <Message kind="warning">
          {text.reasons[block.reasonCode] ?? block.reasonCode}.{" "}
          {block.until ? text.until(formatDateTime(block.until)) : text.open}
        </Message>
      )}
      <Panel title={text.account}>
        <Fact label={text.phone}>
          <PhoneLink phone={customer.phone} />
        </Fact>
        <Fact label={text.place}>{names.placeName(customer.homeAreaId)}</Fact>
        <Fact label={text.joined}>{formatDateTime(customer.createdAt)}</Fact>
        <Fact label={text.lateCancels}>{customer.lateCancels}</Fact>
        <Fact label={text.news}>{customer.wantsNews ? text.yes : text.no}</Fact>
        <Fact label={text.reports}>{reports.data?.length ?? "–"}</Fact>
        {customer.hasWorkerProfile && (
          <Fact label={text.alsoWorker}>
            <Link href={`/workers?id=${encodeURIComponent(uid)}`} className="font-semibold text-primary underline">
              {text.openWorker}
            </Link>
          </Fact>
        )}
      </Panel>
      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.jobs}</h3>
        <JobTable
          caption={text.jobs}
          rows={jobs.data}
          empty={text.noJobs}
          error={jobs.error}
          onRetry={() => void jobs.refetch()}
        />
      </section>
      <Link href="/customers" className="font-semibold text-primary">
        ← {text.back}
      </Link>
      {open === "block" && <BlockDialog uid={uid} onClose={() => setOpen(null)} />}
      {open === "unblock" && <UnblockDialog uid={uid} onClose={() => setOpen(null)} />}
    </div>
  );
}
