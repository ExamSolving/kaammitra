"use client";

import Link from "next/link";
import { useState, type ReactNode } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { Message } from "@/components/message";
import { Fact, Panel } from "@/components/panel";
import { useAuditLog } from "@/features/audit/api";
import { AuditTable } from "@/features/audit/audit_table";
import { useJobsOf } from "@/features/jobs/api";
import { JobTable } from "@/features/jobs/job_table";
import { PlanHistory } from "@/features/plans/plan_history";
import { WorkerPlan } from "@/features/plans/worker_plan";
import { useStaff } from "@/features/staff_auth/session";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees } from "@/lib/format";
import { can } from "@/lib/permissions";
import { seesWholeAuditLog } from "@/lib/permissions";
import { en } from "@/text/en";
import { useWorker } from "./api";
import { DecisionDialog, DECISIONS, VERIFICATION_BADGE } from "./decision_dialog";
import { useNames } from "./names";
import { formatPhone, looksAfter, photoUrl, possibleDecisions, type Decision, type Worker } from "./worker";

const text = en.workers;
const MAIN: Decision[] = ["approve", "approve_changes", "reinstate"];

export function WorkerDetail({ uid }: { uid: string }) {
  const { data, error, refetch } = useWorker(uid);
  if (error) {
    return (
      <Message kind="error">
        <div className="flex flex-wrap items-center justify-between gap-3">
          {errorMessage(error)}
          <Button kind="secondary" onClick={() => void refetch()}>
            {en.retry}
          </Button>
        </div>
      </Message>
    );
  }
  if (data === undefined) return <p aria-busy>{en.loading}</p>;
  return data ? <Content worker={data} /> : <Message kind="warning">{en.errors["not-found"]}</Message>;
}

function Content({ worker }: { worker: Worker }) {
  const me = useStaff();
  const names = useNames();
  const [open, setOpen] = useState<Decision | null>(null);
  const log = useAuditLog(
    { actorId: seesWholeAuditLog(me.role) ? "" : me.uid, targetId: worker.uid, from: "", to: "" },
    10,
  );
  const jobs = useJobsOf(worker.uid, "workerId");
  const isStopped = worker.account === "suspended" || worker.account === "banned";
  const isMine = !names.isReady || looksAfter(me, names.zoneOf(worker.homeAreaId));
  const decisions = isMine ? possibleDecisions(worker, me) : [];

  return (
    <div className="flex flex-col gap-6">
      <section className="flex flex-wrap items-start gap-5 rounded-xl border border-border bg-surface p-5 shadow-card">
        <Picture path={isStopped ? null : worker.photoPath} label={text.photo} className="size-28" />
        <div className="min-w-60 flex-1">
          <h2 className="text-2xl text-navy">{worker.displayName}</h2>
          <p>{names.serviceNames(worker.serviceIds)}</p>
          <p className="text-ink-muted">{names.placeName(worker.homeAreaId)}</p>
          <div className="mt-2 flex flex-wrap gap-2">
            <Badge kind={VERIFICATION_BADGE[worker.verification]}>{text.verification[worker.verification]}</Badge>
            {worker.account !== "active" && (
              <Badge kind={isStopped ? "error" : "neutral"}>{text.account[worker.account]}</Badge>
            )}
          </div>
          <p className="mt-2 text-sm text-ink-muted">{worker.isListed ? text.listed : text.notListed}</p>
          <Link
            href={`/reviews?tab=published&worker=${encodeURIComponent(worker.uid)}`}
            className="font-semibold text-primary underline"
          >
            {text.rating(worker.ratingAvg, worker.ratingCount)}
          </Link>
        </div>
        <div className="flex flex-wrap gap-2">
          {decisions.map((decision) => (
            <Button
              key={decision}
              kind={MAIN.includes(decision) ? "primary" : "secondary"}
              onClick={() => setOpen(decision)}
            >
              {decision === "suspend" && worker.account === "suspended" ? text.change : DECISIONS[decision].label}
            </Button>
          ))}
        </div>
      </section>

      {!isMine && <Message kind="warning">{text.otherTown}</Message>}
      {isStopped && (
        <Message kind="warning">
          {worker.account === "banned"
            ? text.bannedText
            : worker.suspendedUntil
              ? text.suspendedUntil(formatDateTime(worker.suspendedUntil))
              : text.suspendedOpen}{" "}
          {text.photosHidden}
        </Message>
      )}
      {worker.appeal?.status === "open" && (
        <Message kind="info">
          <h3>{text.appealTitle}</h3>
          <p className="whitespace-pre-wrap">{worker.appeal.note}</p>
        </Message>
      )}
      {!isStopped && worker.verification === "approved" && Object.keys(worker.pendingChanges).length > 0 && (
        <PendingChanges worker={worker} serviceNames={names.serviceNames} />
      )}

      <div className="grid gap-6 lg:grid-cols-2">
        <Panel title={text.details}>
          <Fact label={text.experience}>
            {worker.experienceYears === null ? "–" : text.years(worker.experienceYears)}
          </Fact>
          <Fact label={text.visitCharge}>{price(worker.visitChargePaise)}</Fact>
          <Fact label={text.startingPrice}>{price(worker.startingPricePaise)}</Fact>
          <Fact label={text.languages}>
            {worker.languages.map((code) => text.languageNames[code] ?? code).join(", ") || "–"}
          </Fact>
          <Fact label={text.radius}>{worker.radiusKm === null ? "–" : text.km(worker.radiusKm)}</Fact>
          {worker.isListed && (
            <Fact label={text.foundIn}>
              {worker.reachedAreaIds.map(names.placeName).join(", ") || text.foundNowhere}
            </Fact>
          )}
          <Fact label={text.hours}>
            {Object.entries(text.days)
              .filter(([day]) => worker.workingHours[day])
              .map(([day, name]) => `${name} ${worker.workingHours[day]?.join("–")}`)
              .join(", ") || "–"}
          </Fact>
          <Fact label={text.about}>{worker.about || "–"}</Fact>
        </Panel>
        <div className="flex flex-col gap-6">
          <Panel title={text.contact}>
            <Fact label={text.phone}>
              {worker.phone ? (
                <a className="font-semibold text-primary underline" href={`tel:${worker.phone}`}>
                  {formatPhone(worker.phone)}
                </a>
              ) : (
                "–"
              )}
            </Fact>
            <Fact label={text.whatsapp}>
              {worker.whatsappPhone ? formatPhone(worker.whatsappPhone) : text.noWhatsapp}
            </Fact>
          </Panel>
          <WorkerPlan worker={worker} />
          {(worker.check.decidedAt || worker.check.isAssisted || worker.reasonCode || worker.message) && (
            <Panel title={text.check}>
              {worker.check.isAssisted && <p className="col-span-2">{text.assisted}</p>}
              {worker.check.decidedAt && (
                <>
                  <Fact label={text.checkedOn}>{formatDateTime(worker.check.decidedAt)}</Fact>
                  <Fact label={text.idType}>
                    {worker.check.idType ? (text.idTypes[worker.check.idType] ?? worker.check.idType) : "–"}
                  </Fact>
                  <Fact label={text.method}>
                    {worker.check.method ? (text.methods[worker.check.method] ?? worker.check.method) : "–"}
                  </Fact>
                  <Fact label={text.notes}>{worker.check.notes ?? "–"}</Fact>
                </>
              )}
              {worker.reasonCode && (
                <Fact label={text.reasonSent}>
                  {text.reviewReasons[worker.reasonCode] ?? text.accountReasons[worker.reasonCode] ?? worker.reasonCode}
                </Fact>
              )}
              {worker.message && <Fact label={text.messageSent}>{worker.message}</Fact>}
            </Panel>
          )}
        </div>
      </div>

      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.workPhotos}</h3>
        {worker.photos.length === 0 && <p className="text-ink-muted">{text.noWorkPhotos}</p>}
        {!isStopped && worker.photos.length > 0 && (
          <ul className="flex flex-wrap gap-3">
            {worker.photos.map((photo) => (
              <li key={photo.id}>
                <a href={photoUrl(photo.path)} target="_blank" rel="noreferrer">
                  <Picture path={photo.thumbPath} label={names.serviceNames([photo.serviceId])} className="size-32" />
                </a>
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.jobs}</h3>
        <JobTable
          caption={text.jobs}
          rows={jobs.data}
          empty={en.customers.noJobs}
          error={jobs.error}
          onRetry={() => void jobs.refetch()}
        />
      </section>

      {can(me.role, "payments.view") && <PlanHistory uid={worker.uid} />}
      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.history}</h3>
        <AuditTable entries={log.data} error={log.error} onRetry={() => void log.refetch()} />
      </section>
      <Link href="/workers" className="font-semibold text-primary">
        ← {text.back}
      </Link>
      {open && <DecisionDialog decision={open} worker={worker} onClose={() => setOpen(null)} />}
    </div>
  );
}

/** Old and new next to each other. */
function PendingChanges({
  worker,
  serviceNames,
}: {
  worker: Worker;
  serviceNames: (ids: string[]) => string;
}) {
  const view = (field: string, value: unknown): ReactNode => {
    if (field === "photoPath") {
      return <Picture path={typeof value === "string" ? value : null} label={text.photo} className="size-40" />;
    }
    return field === "serviceIds" ? serviceNames((value as string[] | undefined) ?? []) : String(value ?? "–");
  };
  return (
    <section className="rounded-xl border border-primary bg-primary-soft p-5">
      <h3 className="text-xl text-navy">{text.changesTitle}</h3>
      <p className="mb-4 text-ink-muted">{text.changesIntro}</p>
      {/* The other fields of a change, such as the small picture, follow from these. */}
      {Object.keys(text.fields)
        .filter((field) => field in worker.pendingChanges)
        .map((field) => (
          <dl key={field} className="grid gap-3 border-t border-border py-3 sm:grid-cols-[8rem_1fr_1fr]">
            <dt className="font-semibold">{text.fields[field]}</dt>
            <dd>
              <span className="block text-sm text-ink-muted">{text.now}</span>
              {view(field, worker[field as "displayName" | "serviceIds" | "photoPath"])}
            </dd>
            <dd>
              <span className="block text-sm text-ink-muted">{text.wanted}</span>
              {view(field, worker.pendingChanges[field])}
            </dd>
          </dl>
        ))}
    </section>
  );
}

const price = (paise: number | null) => (paise === null ? text.askPrice : formatRupees(paise));

/** Next.js cannot shrink pictures in a static site, so this is a plain image. */
const Picture = ({ path, label, className }: { path: string | null; label: string; className: string }) => (
  <div className={`shrink-0 overflow-hidden rounded-xl bg-canvas ${className}`}>
    {path && <img src={photoUrl(path)} alt={label} loading="lazy" className="size-full object-cover" />}
  </div>
);
