"use client";

import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { SelectField } from "@/components/field";
import { Page } from "@/components/page";
import { Tabs } from "@/components/tabs";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useBookingList, useFinished, useLateCancels } from "./api";
import { frequentPairs } from "./job";
import { JobDetail } from "./job_detail";
import { JobTable } from "./job_table";

const text = en.jobs;

export function JobsScreen() {
  const params = useSearchParams();
  const id = params.get("id");
  const tab = (Object.keys(text.tabs) as (keyof typeof text.tabs)[]).find((item) => item === params.get("tab")) ?? "disputed";
  return (
    <Page title={text.title} intro={text.intro} permission="bookings.view">
      {id ? (
        <JobDetail key={id} id={id} />
      ) : (
        <>
          <Tabs label={text.title} names={text.tabs} current={tab} href={(item) => `/jobs?tab=${item}`} />
          {tab === "disputed" ? <Complaints /> : tab === "all" ? <AllJobs /> : <Unusual />}
        </>
      )}
    </Page>
  );
}

function Complaints() {
  const list = useBookingList("disputed");
  return (
    <JobTable
      caption={text.tabs.disputed}
      rows={list.data?.toSorted((a, b) => (a.disputedAt?.getTime() ?? 0) - (b.disputedAt?.getTime() ?? 0))}
      empty={text.emptyDisputed}
      error={list.error}
      onRetry={() => void list.refetch()}
      more={[
        { header: text.complaint, cell: ({ disputeReason }) => text.disputeReasons[disputeReason ?? ""] ?? disputeReason },
        { header: text.since, cell: ({ disputedAt }) => <span className="whitespace-nowrap">{formatDateTime(disputedAt)}</span> },
      ]}
    />
  );
}

const FILTERS = ["all", "confirmed", "in_progress", "awaiting_confirmation", "completed", "cancelled"];

function AllJobs() {
  const [status, setStatus] = useState("all");
  const list = useBookingList(status);
  return (
    <>
      <div className="w-64">
        <SelectField label={text.show} value={status} onChange={(event) => setStatus(event.target.value)}>
          {FILTERS.map((item) => (
            <option key={item} value={item}>
              {item === "all" ? text.showAll : text.status[item]}
            </option>
          ))}
        </SelectField>
      </div>
      <JobTable
        caption={text.tabs.all}
        rows={list.data}
        empty={text.empty}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
    </>
  );
}

/** Nothing here is proof. It only says where a call is worth it. */
function Unusual() {
  const finished = useFinished();
  const late = useLateCancels();
  const pairs = finished.data && frequentPairs(finished.data);
  const counts = new Map(pairs?.map(({ first, count }) => [first.id, count]));
  return (
    <>
      <section className="flex flex-col gap-3">
        <h2 className="text-xl text-navy">{text.pairs}</h2>
        <p className="max-w-2xl text-ink-muted">{text.pairsHint}</p>
        <JobTable
          caption={text.pairs}
          rows={pairs?.map(({ first }) => first)}
          empty={text.noPairs}
          error={finished.error}
          onRetry={() => void finished.refetch()}
          more={[{ header: text.jobsTogether, cell: ({ id }) => counts.get(id) }]}
        />
      </section>
      <section className="flex flex-col gap-3">
        <h2 className="text-xl text-navy">{text.late}</h2>
        <p className="max-w-2xl text-ink-muted">{text.lateHint}</p>
        <JobTable
          caption={text.late}
          rows={late.data}
          empty={text.noLate}
          error={late.error}
          onRetry={() => void late.refetch()}
          more={[{ header: text.cancelledBy, cell: ({ cancelledBy }) => text.roles[cancelledBy ?? ""] ?? cancelledBy }]}
        />
      </section>
    </>
  );
}
