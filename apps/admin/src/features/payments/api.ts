import { useInfiniteQuery, useQueryClient } from "@tanstack/react-query";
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
import { FRESH, read, toDate } from "@/lib/live";
import { newLinkToken, type Payment, type PaymentTab } from "./payment";

/**
 * The website where workers pay. Payments work only with test money on this
 * computer until module M19, so the live portal has no address yet.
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
    isByLink: data["initiatedVia"] === "pay_link",
    createdAt: toDate(data["createdAt"]),
    fulfilledAt: toDate(data["fulfilledAt"]),
  };
}

const CONDITIONS = {
  paid: () => [where("status", "==", "captured")],
  review: () => [where("needsReview", "==", true)],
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
    stopLink: async (linkId: string) => {
      await callBackend("issuePayLink", { action: "revoke", linkId });
      await refresh();
    },
  };
}
