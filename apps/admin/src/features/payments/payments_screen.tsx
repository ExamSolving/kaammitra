"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { Dialog } from "@/components/dialog";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { Page } from "@/components/page";
import { Fact, Panel } from "@/components/panel";
import { Tabs } from "@/components/tabs";
import { useStaff } from "@/features/staff_auth/session";
import { errorMessage } from "@/lib/error_message";
import { isEmulator } from "@/lib/firebase";
import { formatDateTime, formatRupees } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { usePaymentActions, usePayments } from "./api";
import { TAB_NAMES, type Payment } from "./payment";

const text = en.payments;
const KINDS: Record<string, BadgeKind> = {
  captured: "success",
  failed: "error",
  needs_review: "warning",
  created: "info",
};

const State = ({ payment }: { payment: Payment }) => (
  <div className="flex flex-wrap gap-1.5">
    <Badge kind={KINDS[payment.status] ?? "neutral"}>{text.states[payment.status] ?? payment.status}</Badge>
    {payment.needsReview && payment.status !== "needs_review" && <Badge kind="warning">{text.states["needs_review"]}</Badge>}
  </div>
);

const planName = ({ tier, durationDays }: Payment) => `${en.plans.tiers[tier] ?? tier} · ${en.plans.days(durationDays)}`;

export function PaymentsScreen() {
  const params = useSearchParams();
  const tab = TAB_NAMES.find((item) => item === params.get("tab")) ?? "paid";
  return (
    <Page title={text.title} intro={text.intro} permission="payments.view">
      {isEmulator && <Message kind="info">{text.testMode}</Message>}
      <Tabs label={text.title} names={text.tabs} current={tab} href={(name) => `/payments?tab=${name}`} />
      <PaymentList key={tab} tab={tab} />
    </Page>
  );
}

function PaymentList({ tab }: { tab: (typeof TAB_NAMES)[number] }) {
  const list = usePayments(tab);
  const [openId, setOpenId] = useState<string | null>(null);
  const open = list.data?.find(({ id }) => id === openId);
  const columns: Column<Payment>[] = [
    { header: text.date, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
    {
      header: text.worker,
      cell: ({ workerId, workerName }) => (
        <Link href={`/workers?id=${encodeURIComponent(workerId)}`} className="font-semibold text-primary underline">
          {workerName}
        </Link>
      ),
    },
    { header: text.plan, cell: planName },
    { header: text.amount, cell: ({ amountPaise }) => <span className="font-semibold">{formatRupees(amountPaise)}</span> },
    { header: text.state, cell: (payment) => <State payment={payment} /> },
    { header: text.receipt, cell: ({ receiptNumber }) => receiptNumber ?? "–" },
    {
      header: text.details,
      cell: ({ id }) => (
        <Button kind="quiet" className="-my-1.5 px-3!" onClick={() => setOpenId(id)}>
          {text.open}
        </Button>
      ),
    },
  ];
  return (
    <>
      <DataTable
        caption={text.tabs[tab]}
        columns={columns}
        rows={list.data}
        rowKey={({ id }) => id}
        empty={text.empty[tab]}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
      {list.hasNextPage && (
        <Button kind="secondary" className="self-center" isBusy={list.isFetchingNextPage} onClick={() => void list.fetchNextPage()}>
          {en.loadMore}
        </Button>
      )}
      {open && <PaymentDialog payment={open} onClose={() => setOpenId(null)} />}
    </>
  );
}

export function PaymentDialog({ payment, onClose }: { payment: Payment; onClose: () => void }) {
  const mayCheck = can(useStaff().role, "payments.reconcile");
  const { check } = usePaymentActions();
  const notify = useNotice();
  const [isBusy, setIsBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const ask = async () => {
    setIsBusy(true);
    setError(null);
    try {
      const state = await check(payment.id);
      notify(text.answers[state] ?? state);
    } catch (failure) {
      setError(failure);
    }
    setIsBusy(false);
  };
  return (
    <Dialog title={text.detailTitle} onClose={onClose}>
      <div className="flex flex-col gap-5">
        {payment.needsReview && (
          <Message kind="warning">
            {text.reviewReasons[payment.reviewReason ?? ""] ?? payment.reviewReason} {text.untilM19}
          </Message>
        )}
        <Panel title={formatRupees(payment.amountPaise)}>
          <Fact label={text.state}>
            <State payment={payment} />
          </Fact>
          <Fact label={text.worker}>{payment.workerName}</Fact>
          <Fact label={text.plan}>{planName(payment)}</Fact>
          <Fact label={text.receipt}>{payment.receiptNumber ?? "–"}</Fact>
          <Fact label={text.started}>{formatDateTime(payment.createdAt)}</Fact>
          <Fact label={text.paidAt}>{formatDateTime(payment.fulfilledAt)}</Fact>
          <Fact label={text.method}>{payment.method?.toUpperCase() ?? "–"}</Fact>
          <Fact label={text.way}>{payment.isByLink ? text.byLink : text.byWebsite}</Fact>
          <Fact label={text.orderId}>{payment.razorpayOrderId ?? "–"}</Fact>
          <Fact label={text.paymentId}>{[payment.razorpayPaymentId, ...payment.duplicatePaymentIds].filter(Boolean).join("\n") || "–"}</Fact>
          <Fact label={text.ownId}>{payment.id}</Fact>
        </Panel>
        {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
        {mayCheck && (
          <div className="flex flex-wrap items-center justify-between gap-3">
            <p className="max-w-sm text-sm text-ink-muted">{text.askHint}</p>
            <Button kind="secondary" isBusy={isBusy} onClick={() => void ask()}>
              {text.ask}
            </Button>
          </div>
        )}
      </div>
    </Dialog>
  );
}
