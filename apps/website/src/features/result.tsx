"use client";

import { useEffect, useRef, useState } from "react";
import { Button } from "@/components/button";
import { Card, Icon, Note } from "@/components/ui";
import { toAppError, type AppError } from "@/lib/backend";
import { useText } from "@/text/text";
import type { Payer, PaymentResult } from "./payment";

const EVERY_MS = 4000;
/** After about two minutes the worker decides when to look again. */
const MOST_LOOKS = 30;

const LOOKS = {
  paid: { icon: "check", style: "bg-success-soft text-success" },
  pending: { icon: "clock", style: "bg-primary-soft text-primary" },
  review: { icon: "clock", style: "bg-warning-soft text-warning-text" },
  failed: { icon: "cross", style: "bg-error-soft text-error" },
} as const;

/** Keeps asking the backend while a payment is being checked. */
export function Result({
  paymentId,
  first,
  check,
  onDone,
}: {
  paymentId: string;
  /** The answer right after paying, or null when it is not known yet. */
  first: PaymentResult | null;
  check: Payer["check"];
  onDone?: () => void;
}) {
  const { text, date, explain } = useText();
  const [result, setResult] = useState(first);
  const [error, setError] = useState<AppError | null>(null);
  const [looks, setLooks] = useState(0);
  const ask = useRef(check);
  useEffect(() => {
    ask.current = check;
  });

  const state = result?.state ?? "pending";
  const isWaiting = state === "pending" && looks < MOST_LOOKS;
  useEffect(() => {
    if (!isWaiting) return;
    let isOpen = true;
    const timer = setTimeout(
      () => {
        ask
          .current(paymentId)
          .then((next) => {
            if (!isOpen) return;
            setResult(next);
            setError(null);
          })
          .catch((failure: unknown) => isOpen && setError(toAppError(failure)))
          .finally(() => isOpen && setLooks((count) => count + 1));
      },
      looks === 0 ? 0 : EVERY_MS,
    );
    return () => {
      isOpen = false;
      clearTimeout(timer);
    };
  }, [isWaiting, looks, paymentId]);

  const isLater = state === "paid" && !!result?.startsAt && new Date(result.startsAt) > new Date();
  const { icon, style } = LOOKS[state];
  const title = { paid: isLater ? text.laterTitle : text.paidTitle, pending: text.pendingTitle, review: text.reviewTitle, failed: text.failedTitle }[state];
  return (
    <Card className="flex flex-col items-center gap-5 text-center">
      <span className={`grid size-20 place-items-center rounded-full ${style}`}>
        <Icon name={icon} className="size-10" />
      </span>
      <div role="status" className="flex flex-col gap-3">
        <h1 className="text-2xl text-navy">{title}</h1>
        {state === "paid" && result?.validUntil && (
          <p className="text-lg">
            {isLater
              ? text.laterText(date(new Date(result.startsAt!)), date(new Date(result.validUntil)))
              : text.paidText(date(new Date(result.validUntil)))}
          </p>
        )}
        {state === "pending" && <p className="text-ink-muted">{text.pendingText}</p>}
        {state === "failed" && <p className="text-ink-muted">{text.declined}</p>}
        {state === "review" && (
          <p className="text-ink-muted">
            {text.reviewText} <strong className="break-all text-ink">{paymentId}</strong>
          </p>
        )}
      </div>
      {state === "paid" && result?.receiptNumber && (
        <p className="rounded-xl bg-canvas px-4 py-2">
          {text.receipt} <strong>{result.receiptNumber}</strong>
        </p>
      )}
      {state === "paid" && <p className="text-ink-muted">{text.openApp}</p>}
      {error && <Note kind="error">{explain(error)}</Note>}
      {state === "pending" && !isWaiting && <Button onClick={() => setLooks(0)}>{text.check}</Button>}
      {onDone && state !== "pending" && (
        <Button kind="secondary" onClick={onDone}>
          {text.toPlans}
        </Button>
      )}
    </Card>
  );
}
