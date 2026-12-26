"use client";

import Link from "next/link";
import { useState } from "react";
import { Button } from "@/components/button";
import { Message } from "@/components/message";
import { Fact, Panel } from "@/components/panel";
import { useStaff } from "@/features/staff_auth/session";
import { useNames } from "@/features/workers/names";
import { looksAfter, photoUrl } from "@/features/workers/worker";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees } from "@/lib/format";
import { en } from "@/text/en";
import { useJob } from "./api";
import { CallDialog, DecideDialog, Phones } from "./dialogs";
import { CustomerLink, JobBadge, WorkerLink } from "./job_table";

const text = en.jobs;

export function JobDetail({ id }: { id: string }) {
  const me = useStaff();
  const names = useNames();
  const { data, error } = useJob(id);
  const [open, setOpen] = useState<"call" | "decide" | null>(null);
  const [showsPhones, setShowsPhones] = useState(false);
  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  if (data === undefined) return <p aria-busy>{en.loading}</p>;
  if (!data) return <Message kind="warning">{en.errors["not-found"]}</Message>;

  const { enquiry, booking, events } = data;
  const job = booking ?? enquiry;
  const isMine = looksAfter(me, job.zoneId);
  const isDisputed = booking?.status === "disputed";
  const why = booking?.cancelReason ?? enquiry.reason;
  return (
    <div className="flex flex-col gap-6">
      <div className="flex flex-wrap items-center gap-3">
        <h2 className="text-2xl text-navy">{names.serviceNames([job.serviceId])}</h2>
        <JobBadge status={job.status} />
        {isMine && (
          <div className="ml-auto flex gap-2">
            {enquiry.status === "pending" && <Button onClick={() => setOpen("call")}>{text.call}</Button>}
            {isDisputed && <Button onClick={() => setOpen("decide")}>{text.decide}</Button>}
          </div>
        )}
      </div>
      {!isMine && <Message kind="warning">{text.otherTown}</Message>}
      <div className="grid gap-6 lg:grid-cols-2">
        <Panel title={text.job}>
          <Fact label={text.place}>{names.placeName(job.areaId)}</Fact>
          <Fact label={text.when}>
            {job.date}, {text.slots[job.slot] ?? job.slot}
          </Fact>
          <Fact label={text.problem}>{enquiry.description || "–"}</Fact>
          {booking?.disputeReason && (
            <Fact label={text.complaint}>{text.disputeReasons[booking.disputeReason] ?? booking.disputeReason}</Fact>
          )}
          {why && <Fact label={text.reason}>{text.reasons[why] ?? why}</Fact>}
          {booking && booking.amountPaise !== null && (
            <Fact label={text.amount}>{formatRupees(booking.amountPaise)}</Fact>
          )}
        </Panel>
        <Panel title={text.people}>
          <Fact label={text.customer}>
            <CustomerLink job={job} />
          </Fact>
          <Fact label={text.worker}>
            <WorkerLink job={job} />
          </Fact>
          <Fact label={text.phones}>
            {showsPhones ? (
              <Phones job={job} />
            ) : (
              <Button kind="quiet" className="-ml-4" onClick={() => setShowsPhones(true)}>
                {text.showPhones}
              </Button>
            )}
          </Fact>
        </Panel>
      </div>
      {enquiry.photoPaths.length > 0 && (
        <ul className="flex flex-wrap gap-3">
          {enquiry.photoPaths.map((path) => (
            <li key={path}>
              <a href={photoUrl(path)} target="_blank" rel="noreferrer">
                <img
                  src={photoUrl(path.replace(/\.jpg$/, "_thumb.jpg"))}
                  alt={text.photo}
                  className="size-32 rounded-xl bg-canvas object-cover"
                />
              </a>
            </li>
          ))}
        </ul>
      )}
      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.history}</h3>
        <ol className="flex flex-col gap-2">
          {events.map((event) => (
            <li key={event.id} className="rounded-lg border border-border bg-surface px-4 py-2">
              <span className="text-sm text-ink-muted">
                {formatDateTime(event.at)} · {text.roles[event.role] ?? event.role}
              </span>
              <span className="block font-medium">{text.events[event.type] ?? event.type}</span>
              {event.note && <span className="block whitespace-pre-wrap">{text.reasons[event.note] ?? event.note}</span>}
            </li>
          ))}
        </ol>
      </section>
      <Link href="/jobs" className="font-semibold text-primary">
        ← {text.back}
      </Link>
      {open === "call" && <CallDialog job={job} onClose={() => setOpen(null)} />}
      {open === "decide" && <DecideDialog job={job} onClose={() => setOpen(null)} />}
    </div>
  );
}
