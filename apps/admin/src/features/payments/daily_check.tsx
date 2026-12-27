"use client";

import Link from "next/link";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { TextField } from "@/components/field";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees, indiaToday } from "@/lib/format";
import { en } from "@/text/en";
import { usePaymentActions, useRuns } from "./api";
import { isMissing, type Run, type RunIssue } from "./payment";

const text = en.payments.compare;

const IssueLine = ({ issue }: { issue: RunIssue }) => (
  <li>
    <strong>{text.codes[issue.code] ?? issue.code}</strong>
    {[issue.paymentId, issue.razorpayPaymentId].filter(Boolean).map((id) => (
      <span key={id} className="block text-sm break-all text-ink-muted">
        {id}
      </span>
    ))}
    {issue.workerId && (
      <Link href={`/workers?id=${encodeURIComponent(issue.workerId)}`} className="block font-semibold text-primary underline">
        {en.payments.worker}
      </Link>
    )}
  </li>
);

/** Every day of Razorpay beside our own records. */
export function DailyCheck({ isAutomatic }: { isAutomatic: boolean }) {
  const runs = useRuns();
  const { compare } = usePaymentActions();
  const notify = useNotice();
  const [date, setDate] = useState(indiaToday());
  const [isBusy, setIsBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const start = async () => {
    setIsBusy(true);
    setError(null);
    try {
      const count = await compare(date);
      notify(count === 0 ? text.fine : text.found(count));
    } catch (failure) {
      setError(failure);
    }
    setIsBusy(false);
  };
  const columns: Column<Run>[] = [
    { header: text.day, cell: (run) => <span className="font-medium whitespace-nowrap">{run.date}</span> },
    { header: text.atRazorpay, cell: (run) => formatRupees(run.razorpayPaise) },
    { header: text.atOurs, cell: (run) => formatRupees(run.ownPaise) },
    { header: text.repaired, cell: (run) => run.fixed },
    {
      header: text.result,
      className: "min-w-64",
      cell: (run) =>
        run.issueCount === 0 ? (
          <Badge kind="success">{text.fine}</Badge>
        ) : (
          <div className="flex flex-col gap-2">
            <Badge kind="error">{text.found(run.issueCount)}</Badge>
            <ul className="flex flex-col gap-2">
              {run.issues.map((issue, index) => (
                <IssueLine key={index} issue={issue} />
              ))}
            </ul>
          </div>
        ),
    },
    { header: text.finished, cell: (run) => <span className="whitespace-nowrap">{formatDateTime(run.finishedAt)}</span> },
  ];
  return (
    <>
      <p className="max-w-3xl text-ink-muted">{text.intro}</p>
      {isAutomatic && runs.data && isMissing(runs.data) && <Message kind="error">{text.missing}</Message>}
      {!isAutomatic && <Message kind="info">{text.byHand}</Message>}
      <div className="flex flex-wrap items-end gap-4">
        <div className="w-48">
          <TextField label={text.day} type="date" max={indiaToday()} value={date} onChange={(event) => setDate(event.target.value)} />
        </div>
        <Button isBusy={isBusy} disabled={date === "" || date > indiaToday()} onClick={() => void start()}>
          {isBusy ? text.running : text.start}
        </Button>
      </div>
      {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
      <DataTable
        caption={text.title}
        columns={columns}
        rows={runs.data}
        rowKey={(run) => run.date}
        empty={text.empty}
        error={runs.error}
        onRetry={() => void runs.refetch()}
      />
    </>
  );
}
