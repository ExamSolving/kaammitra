import { useInfiniteQuery, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  collection,
  doc,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  startAfter,
  where,
  type QueryDocumentSnapshot,
} from "firebase/firestore/lite";
import { callBackend } from "@/lib/backend";
import { firebase, isEmulator } from "@/lib/firebase";
import { FRESH, read, readList, toDate } from "@/lib/live";
import { newLinkToken, type Payment, type PaymentTab, type Refund, type Run } from "./payment";

/**
 * The website where workers pay. The live portal gets an address together with
 * PAYMENTS_ARE_LIVE in functions/src/payments/mode.ts.
 */
export const websiteUrl = isEmulator ? "http://localhost:3001" : null;

const PAGE = 25;

function toPayment(item: QueryDocumentSnapshot, workerName: string): Payment {
  const data = item.data();
  return {
    id: item.id,
    workerId: data["workerId"],
    workerName,
    planId: data["productRef"]?.planId ?? "",
    tier: data["plan"]?.tier ?? "",
    durationDays: data["plan"]?.durationDays ?? 0,
    amountPaise: data["amountPaise"],
    status: data["status"],
    needsReview: data["needsReview"] === true,
    reviewReason: data["reviewReason"] ?? null,
    receiptNumber: data["receiptNumber"] ?? null,
    method: data["method"] ?? null,
    razorpayOrderId: data["razorpayOrderId"] ?? null,
    razorpayPaymentId: data["razorpayPaymentId"] ?? null,
    duplicatePaymentIds: data["duplicatePaymentIds"] ?? [],
    capturedPaise: data["capturedPaise"] ?? data["amountPaise"],
    refunds: data["refunds"] ?? {},
    refundedPaise: data["refundedPaise"] ?? 0,
    refundStatus: data["refundStatus"] ?? null,
    dispute: data["dispute"] ? { state: data["dispute"].state, respondBy: toDate(data["dispute"].respondBy) } : null,
    isByLink: data["initiatedVia"] === "pay_link",
    createdAt: toDate(data["createdAt"]),
    fulfilledAt: toDate(data["fulfilledAt"]),
  };
}

const CONDITIONS = {
  paid: () => [where("status", "==", "captured")],
  review: () => [where("needsReview", "==", true)],
  refunds: () => [where("hasRefund", "==", true)],
  all: () => [],
} satisfies Record<PaymentTab, () => unknown[]>;

export const usePayments = (tab: PaymentTab) =>
  useInfiniteQuery({
    queryKey: ["payments", tab],
    ...FRESH,
    initialPageParam: null as QueryDocumentSnapshot | null,
    queryFn: ({ pageParam }) =>
      read(async () => {
        const { db } = firebase();
        const { docs } = await getDocs(
          query(
            collection(db, "payments"),
            ...CONDITIONS[tab](),
            orderBy("createdAt", "desc"),
            ...(pageParam ? [startAfter(pageParam)] : []),
            limit(PAGE),
          ),
        );
        // A payment holds no name, so nothing has to be erased from it later.
        const uids = [...new Set(docs.map((item) => String(item.data()["workerId"])))];
        const names = new Map(
          await Promise.all(
            uids.map(async (uid) => {
              const worker = await getDoc(doc(db, "workers", uid));
              return [uid, worker.data()?.["displayName"] || uid] as const;
            }),
          ),
        );
        return { docs, rows: docs.map((item) => toPayment(item, names.get(item.data()["workerId"]) ?? "")) };
      }),
    getNextPageParam: ({ docs }) => (docs.length < PAGE ? undefined : docs.at(-1)),
    select: ({ pages }) => pages.flatMap(({ rows }) => rows),
  });

/** For the home page. */
export const usePaymentsToCheck = () =>
  useQuery({
    queryKey: ["payments", "to_check"],
    ...FRESH,
    queryFn: () => readList("payments", (id) => id, where("needsReview", "==", true), limit(100)),
  });

export const useRefunds = (paymentId: string) =>
  useQuery({
    queryKey: ["payments", "refunds_of", paymentId],
    ...FRESH,
    queryFn: () =>
      readList(
        `payments/${paymentId}/refunds`,
        (id, data): Refund => ({
          id,
          razorpayRefundId: data["razorpayRefundId"] ?? null,
          amountPaise: data["amountPaise"],
          reasonCode: data["reasonCode"],
          note: data["note"] ?? null,
          status: data["status"],
          failure: data["failure"] ?? null,
          planEnded: data["planEnded"] === true,
          by: data["requestedByName"] ?? null,
          createdAt: toDate(data["createdAt"]),
        }),
        orderBy("createdAt", "desc"),
      ),
  });

export const useRuns = () =>
  useQuery({
    queryKey: ["payments", "runs"],
    ...FRESH,
    queryFn: () =>
      readList(
        "reconciliation_runs",
        (_, data): Run => ({ ...(data as Omit<Run, "finishedAt">), finishedAt: toDate(data["finishedAt"]) }),
        orderBy("date", "desc"),
        limit(30),
      ),
  });

export function usePaymentActions() {
  const queries = useQueryClient();
  const refresh = () =>
    Promise.all(
      ["payments", "plans", "workers", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })),
    );
  return {
    /** Asks Razorpay and saves what it says. */
    check: async (paymentId: string) => {
      const { state } = await callBackend<{ state: string }>("checkPayment", { paymentId });
      await refresh();
      return state;
    },
    /** The backend sees only a fingerprint of the token, never the link. */
    createLink: async (workerId: string, planId: string) => {
      const { token, tokenHash } = await newLinkToken();
      const { expiresAt } = await callBackend<{ expiresAt: string }>("issuePayLink", {
        action: "create",
        workerId,
        planId,
        tokenHash,
      });
      await refresh();
      return { url: `${websiteUrl}/pay#${token}`, linkId: tokenHash, expiresAt: new Date(expiresAt) };
    },
    refund: async (payload: Record<string, unknown>) => {
      const result = await callBackend<{ status: string; failure: string | null }>("refundPayment", payload);
      await refresh();
      return result;
    },
    closeReview: async (paymentId: string, reason: string) => {
      await callBackend("closePaymentReview", { paymentId, reason });
      await refresh();
    },
    /** Returns how many differences are left. */
    compare: async (date: string) => {
      const { issueCount } = await callBackend<{ issueCount: number }>("runReconciliation", { date });
      await refresh();
      return issueCount;
    },
    stopLink: async (linkId: string) => {
      await callBackend("issuePayLink", { action: "revoke", linkId });
      await refresh();
    },
  };
}
