"use client";

import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { Button } from "@/components/button";
import { Narrow } from "@/components/frame";
import { Card, Note } from "@/components/ui";
import { formatRupees } from "@/lib/format";
import { useText } from "@/text/text";
import { loadReceipt, useLoaded, useUser, type Receipt } from "./account";
import { SignIn } from "./sign_in";

export function ReceiptPage() {
  const { text, explain } = useText();
  const user = useUser();
  const [id, setId] = useState("");
  useEffect(() => setId(new URLSearchParams(window.location.search).get("id") ?? ""), []);
  const uid = user?.uid;
  // Only real IDs: the text comes from the address and becomes part of a path.
  const load = useCallback(
    async () => ({ found: /^[A-Za-z0-9]{5,40}$/.test(id) ? await loadReceipt(uid!, id) : null }),
    [uid, id],
  );
  const loaded = useLoaded(uid && id ? load : null);
  if (user === null) {
    return (
      <Narrow>
        <SignIn />
      </Narrow>
    );
  }
  // Rules answer a stranger's receipt like one that does not exist.
  const isMissing = loaded.data?.found === null || loaded.error?.code === "unexpected";
  return (
    <Narrow>
      {isMissing ? (
        <Note kind="warning">{text.receiptMissing}</Note>
      ) : loaded.error ? (
        <Note kind="error">{explain(loaded.error)}</Note>
      ) : loaded.data?.found ? (
        <ReceiptCard {...loaded.data.found} />
      ) : (
        <p aria-busy>{text.loading}</p>
      )}
      <Link href="/" className="font-semibold text-primary print:hidden">
        ← {text.toPlans}
      </Link>
    </Narrow>
  );
}

export function ReceiptCard({ receipt, workerName }: { receipt: Receipt; workerName: string }) {
  const { text, language, date } = useText();
  const rows = [
    [text.receipt, receipt.receiptNumber],
    [text.paidOn, date(receipt.at)],
    [text.for, workerName],
    [text.plan, `${receipt.name[language]}, ${text.days(receipt.durationDays)}`],
    [text.method, receipt.method?.toUpperCase() ?? "–"],
    [text.reference, receipt.razorpayPaymentId],
  ];
  return (
    <Card className="flex flex-col gap-5">
      <h1 className="text-2xl text-navy">{text.receiptTitle}</h1>
      {receipt.isTest && <Note kind="warning">{text.receiptTest}</Note>}
      <dl className="flex flex-col gap-3">
        {rows.map(([label, value]) => (
          <div key={label} className="flex justify-between gap-6">
            <dt className="text-ink-muted">{label}</dt>
            <dd className="text-right font-semibold break-all">{value}</dd>
          </div>
        ))}
        <div className="flex items-baseline justify-between gap-6 border-t border-border pt-4">
          <dt className="text-lg font-semibold">{text.total}</dt>
          <dd className="font-display text-3xl font-semibold text-navy">{formatRupees(receipt.amountPaise)}</dd>
        </div>
      </dl>
      {receipt.refundedPaise > 0 && <Note kind="info">{text.refundDone(formatRupees(receipt.refundedPaise))}</Note>}
      <p className="text-sm text-ink-muted">{text.receiptNote}</p>
      <Button kind="secondary" className="print:hidden" onClick={() => window.print()}>
        {text.print}
      </Button>
    </Card>
  );
}
