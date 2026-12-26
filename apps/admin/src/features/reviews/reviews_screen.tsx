"use client";

import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { looksAfter } from "@/features/workers/worker";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useReviews } from "./api";
import { possibleReviewDecisions, type Review, type ReviewDecision, type ReviewStatus } from "./review";
import { ReviewDialog } from "./review_dialog";

const text = en.reviews;
const TABS = Object.keys(text.tabs) as ReviewStatus[];

export function ReviewsScreen() {
  const params = useSearchParams();
  const router = useRouter();
  const path = usePathname();
  const workerId = params.get("worker");
  const tab = TABS.find((item) => item === params.get("tab")) ?? "held";
  const address = (status: ReviewStatus, worker: string | null) =>
    `${path}?${new URLSearchParams({ tab: status, ...(worker && { worker }) })}`;

  return (
    <Page title={text.title} intro={text.intro} permission="reviews.moderate">
      <div role="group" aria-label={text.title} className="flex flex-wrap gap-2">
        {TABS.map((item) => (
          <Button
            key={item}
            kind={item === tab ? "primary" : "secondary"}
            aria-pressed={item === tab}
            onClick={() => router.push(address(item, workerId))}
          >
            {text.tabs[item]}
          </Button>
        ))}
      </div>
      {workerId && (
        <p>
          {text.onlyWorker}{" "}
          <Link href={address(tab, null)} className="font-semibold text-primary underline">
            {text.showAll}
          </Link>
        </p>
      )}
      <ReviewList status={tab} workerId={workerId} />
    </Page>
  );
}

function ReviewList({ status, workerId }: { status: ReviewStatus; workerId: string | null }) {
  const me = useStaff();
  const list = useReviews(status, workerId);
  const [open, setOpen] = useState<{ decision: ReviewDecision; review: Review } | null>(null);

  const columns: Column<Review>[] = [
    {
      header: text.review,
      className: "min-w-72",
      cell: (review) => (
        <>
          <p className="font-semibold">
            {text.stars(review.rating)}
            {review.isEdited && <span className="font-normal text-ink-muted"> · {text.edited}</span>}
          </p>
          {review.tags.length > 0 && (
            <p className="text-sm text-ink-muted">{review.tags.map((tag) => text.tags[tag] ?? tag).join(", ")}</p>
          )}
          <p className="whitespace-pre-wrap">{review.comment ?? text.noComment}</p>
          {review.reply && (
            <p className="mt-2 border-l-4 border-border pl-3 whitespace-pre-wrap">
              <span className="text-sm text-ink-muted">{text.reply}: </span>
              {review.reply}
            </p>
          )}
          {review.heldFor && <Badge kind="warning">{text.heldFor[review.heldFor] ?? review.heldFor}</Badge>}
          {review.removeReason && (
            <Badge kind="error">{text.reasons[review.removeReason] ?? review.removeReason}</Badge>
          )}
        </>
      ),
    },
    {
      header: text.worker,
      cell: ({ workerId: uid, workerName }) => (
        <Link href={`/workers?id=${encodeURIComponent(uid)}`} className="font-semibold text-primary underline">
          {workerName}
        </Link>
      ),
    },
    { header: text.customer, cell: ({ customerName }) => customerName },
    { header: text.date, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
    {
      header: text.decide,
      cell: (review) => (
        <div className="-my-1.5 flex flex-wrap">
          {possibleReviewDecisions(review).map((decision) => (
            <Button
              key={decision}
              kind="quiet"
              className={`px-3! ${decision === "publish" ? "" : "text-error!"}`}
              onClick={() => setOpen({ decision, review })}
            >
              {text.decisions[decision].label}
            </Button>
          ))}
        </div>
      ),
    },
  ];

  return (
    <>
      <DataTable
        caption={text.tabs[status]}
        columns={columns}
        rows={list.data?.filter(({ zoneId }) => looksAfter(me, zoneId))}
        rowKey={({ id }) => id}
        empty={text.empty[status]}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
      {list.hasNextPage && (
        <Button
          kind="secondary"
          className="self-center"
          isBusy={list.isFetchingNextPage}
          onClick={() => void list.fetchNextPage()}
        >
          {en.loadMore}
        </Button>
      )}
      {open && <ReviewDialog {...open} onClose={() => setOpen(null)} />}
    </>
  );
}
