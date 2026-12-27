"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { ChangeForm } from "@/components/change_form";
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
import { usePaymentActions, usePayments, useRefunds, websiteUrl } from "./api";
import { DailyCheck } from "./daily_check";
import { TAB_NAMES, type Payment } from "./payment";
import { returnable } from "./refund";
import { RefundForm } from "./refund_form";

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
    {payment.refundStatus && (
      <Badge kind={payment.refundStatus === "failed" ? "error" : "neutral"}>{text.refundStates[payment.refundStatus]}</Badge>
    )}
  </div>
);

const planName = ({ tier, durationDays }: Payment) => `${en.plans.tiers[tier] ?? tier} · ${en.plans.days(durationDays)}`;

export function PaymentsScreen() {
  const params = useSearchParams();
  const { role } = useStaff();
  const tabs = can(role, "payments.reconcile") ? { ...text.tabs, compare: text.compare.title } : text.tabs;
  const tab = [...TAB_NAMES, "compare" as const].find((item) => item in tabs && item === params.get("tab")) ?? "paid";
  return (
    <Page title={text.title} intro={text.intro} permission="payments.view">
      {isEmulator && <Message kind="info">{text.testMode}</Message>}
      <Tabs label={text.title} names={tabs as Record<typeof tab, string>} current={tab} href={(name) => `/payments?tab=${name}`} />
      {tab === "compare" ? <DailyCheck isAutomatic={websiteUrl !== null && !isEmulator} /> : <PaymentList key={tab} tab={tab} />}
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
  const { role } = useStaff();
  const mayCheck = can(role, "payments.reconcile");
  const mayRefund = can(role, "payments.refund") && payment.refundStatus !== "pending" && returnable(payment).length > 0;
  const refunds = useRefunds(payment.id);
  const [open, setOpen] = useState<"refund" | "close" | null>(null);
  const { check, closeReview } = usePaymentActions();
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
  if (open === "refund") {
    return (
      <Dialog title={text.refund.title} onClose={() => setOpen(null)}>
        <RefundForm payment={payment} onClose={() => setOpen(null)} />
      </Dialog>
    );
  }
  if (open === "close") {
    return (
      <Dialog title={text.closeReview} onClose={() => setOpen(null)}>
        <ChangeForm
          onClose={() => setOpen(null)}
          saveLabel={text.closeReview}
          savedNotice={text.reviewClosed}
          onSave={(reason) => closeReview(payment.id, reason)}
        >
          <p>{text.closeText}</p>
        </ChangeForm>
      </Dialog>
    );
  }
  return (
    <Dialog title={text.detailTitle} onClose={onClose}>
      <div className="flex flex-col gap-5">
        {payment.needsReview && (
          <Message kind="warning">
            {text.reviewReasons[payment.reviewReason ?? ""] ?? payment.reviewReason}
            {payment.dispute?.respondBy && ` ${text.respondBy(formatDateTime(payment.dispute.respondBy))}`}
          </Message>
        )}
        <Panel title={formatRupees(payment.amountPaise)}>
          <Fact label={text.state}>
            <State payment={payment} />
          </Fact>
          <Fact label={text.worker}>{payment.workerName}</Fact>
          <Fact label={text.plan}>{planName(payment)}</Fact>
          <Fact label={text.receipt}>{payment.receiptNumber ?? "–"}</Fact>
          {payment.refundedPaise > 0 && <Fact label={text.returned}>{formatRupees(payment.refundedPaise)}</Fact>}
          <Fact label={text.started}>{formatDateTime(payment.createdAt)}</Fact>
          <Fact label={text.paidAt}>{formatDateTime(payment.fulfilledAt)}</Fact>
          <Fact label={text.method}>{payment.method?.toUpperCase() ?? "–"}</Fact>
          <Fact label={text.way}>{payment.isByLink ? text.byLink : text.byWebsite}</Fact>
          <Fact label={text.orderId}>{payment.razorpayOrderId ?? "–"}</Fact>
          <Fact label={text.paymentId}>{[payment.razorpayPaymentId, ...payment.duplicatePaymentIds].filter(Boolean).join("\n") || "–"}</Fact>
          <Fact label={text.ownId}>{payment.id}</Fact>
        </Panel>
        {refunds.error && <Message kind="error">{errorMessage(refunds.error)}</Message>}
        {refunds.data?.map((item) => (
          <Panel key={item.id} title={`${text.refund.title}: ${formatRupees(item.amountPaise)}`}>
            <Fact label={text.state}>{text.refund.states[item.status] ?? item.status}</Fact>
            <Fact label={text.refund.why}>{text.refund.reasons[item.reasonCode] ?? item.reasonCode}</Fact>
            {item.note && <Fact label={en.reasonLabel}>{item.note}</Fact>}
            {item.failure && <Fact label={text.refund.answer}>{item.failure}</Fact>}
            <Fact label={text.refund.plan}>{item.planEnded ? text.refund.planEnded : text.refund.planKept}</Fact>
            <Fact label={text.refund.by}>{item.by ?? "–"}</Fact>
            <Fact label={text.date}>{formatDateTime(item.createdAt)}</Fact>
            {item.razorpayRefundId && <Fact label={text.refund.id}>{item.razorpayRefundId}</Fact>}
          </Panel>
        ))}
        {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
        {(mayRefund || (mayCheck && payment.needsReview)) && (
          <div className="flex flex-wrap justify-end gap-3">
            {mayCheck && payment.needsReview && (
              <Button kind="secondary" onClick={() => setOpen("close")}>
                {text.closeReview}
              </Button>
            )}
            {mayRefund && (
              <Button kind="danger" onClick={() => setOpen("refund")}>
                {text.refund.title}
              </Button>
            )}
          </div>
        )}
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
