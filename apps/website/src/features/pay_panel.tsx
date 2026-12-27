"use client";

import Link from "next/link";
import { useState } from "react";
import { Button } from "@/components/button";
import { Card, Icon, Note } from "@/components/ui";
import { toAppError } from "@/lib/backend";
import { pay } from "@/lib/checkout";
import { formatRupees } from "@/lib/format";
import { useText } from "@/text/text";
import type { Payer, PaymentResult, Quote } from "./payment";

interface PayPanelProps {
  payer: Payer;
  /** Shown before paying, so nobody pays for the wrong person. */
  name: string;
  phone: string | null;
  plan: { name: { hi: string; en: string }; durationDays: number };
  amountPaise: number;
  quote: Quote;
  onResult: (paymentId: string, result: PaymentResult | null) => void;
  onBack?: () => void;
}

export function PayPanel({ payer, name, phone, plan, amountPaise, quote, onResult, onBack }: PayPanelProps) {
  const { text, language, date, explain } = useText();
  const [isBusy, setIsBusy] = useState(false);
  const [note, setNote] = useState<{ kind: "error" | "warning"; text: string } | null>(null);
  /** An order whose window was closed. */
  const [openId, setOpenId] = useState<string | null>(null);
  const planName = `${plan.name[language]}, ${text.days(plan.durationDays)}`;

  const run = async (work: () => Promise<void>) => {
    setIsBusy(true);
    setNote(null);
    try {
      await work();
    } catch (error) {
      setNote({ kind: "error", text: explain(toAppError(error)) });
    }
    setIsBusy(false);
  };

  const lookAgain = async (paymentId: string) => {
    const result = await payer.check(paymentId);
    if (result.state === "paid" || result.state === "review") onResult(paymentId, result);
    else setNote({ kind: "warning", text: result.state === "failed" ? text.declined : text.closed });
  };

  const start = () =>
    run(async () => {
      const order = await payer.order();
      const proof = await pay(order, { description: planName, phone, language });
      setOpenId(order.paymentId);
      if (!proof) {
        await lookAgain(order.paymentId);
        return;
      }
      // The money may be gone, so an error here must never look like a failure.
      onResult(order.paymentId, await payer.confirm(order.paymentId, proof).catch(() => null));
    });

  const endsAt = date(new Date(quote.endsAt));
  const rows = [
    [text.for, name],
    [text.plan, planName],
    [text.starts, quote.kind === "later" ? date(new Date(quote.startsAt)) : text.atOnce],
    [text.ends, endsAt],
  ];
  const timing = [
    { new: text.startsNow, renewal: text.addedAtEnd, upgrade: text.replaces, later: text.startsLater }[quote.kind],
    ...(quote.creditDays > 0 ? [text.credit(quote.creditDays)] : []),
  ];
  return (
    <Card className="flex flex-col gap-5">
      <h1 className="text-2xl text-navy">{text.summary}</h1>
      <dl className="flex flex-col gap-3">
        {rows.map(([label, value]) => (
          <div key={label} className="flex justify-between gap-6">
            <dt className="text-ink-muted">{label}</dt>
            <dd className="text-right font-semibold">{value}</dd>
          </div>
        ))}
        <div className="flex items-baseline justify-between gap-6 border-t border-border pt-4">
          <dt className="text-lg font-semibold">{text.total}</dt>
          <dd className="font-display text-3xl font-semibold text-navy">{formatRupees(amountPaise)}</dd>
        </div>
      </dl>
      <ul className="flex flex-col gap-2 text-ink-muted">
        {[...timing, text.once].map((line) => (
          <li key={line} className="flex gap-2">
            <Icon name="check" className="mt-0.5 size-5 text-success" />
            {line}
          </li>
        ))}
      </ul>
      {note && <Note kind={note.kind}>{note.text}</Note>}
      <div className="flex flex-col gap-3">
        {openId && (
          <Button isBusy={isBusy} onClick={() => void run(() => lookAgain(openId))}>
            {text.check}
          </Button>
        )}
        <Button kind={openId ? "secondary" : "primary"} isBusy={isBusy} onClick={() => void start()} className="text-lg">
          {isBusy ? text.opening : text.pay(formatRupees(amountPaise))}
        </Button>
        {onBack && (
          <Button kind="quiet" disabled={isBusy} onClick={onBack}>
            {text.back}
          </Button>
        )}
      </div>
      <p className="flex gap-3 rounded-xl bg-canvas p-4 text-sm text-ink-muted">
        <Icon name="shield" className="size-6 text-primary" />
        {text.warning}
      </p>
      <p className="text-sm text-ink-muted">
        {text.agree}{" "}
        <Link href="/terms" target="_blank" className="font-semibold text-primary underline">
          {text.terms}
        </Link>
        {" · "}
        <Link href="/refunds" target="_blank" className="font-semibold text-primary underline">
          {text.refunds}
        </Link>
      </p>
    </Card>
  );
}
