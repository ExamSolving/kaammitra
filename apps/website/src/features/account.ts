import { onAuthStateChanged, type User } from "firebase/auth";
import { collection, doc, getDoc, getDocs, limit, orderBy, query, where, type DocumentData } from "firebase/firestore/lite";
import { useCallback, useEffect, useState } from "react";
import { toAppError, type AppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";

interface Name {
  hi: string;
  en: string;
}

export interface Plan {
  id: string;
  tier: string;
  name: Name;
  durationDays: number;
  pricePaise: number;
  limits: { services: number; portfolio: number; radiusKm: number; rankBoost: number; featuredDays: number };
}

export interface Offer {
  isOn: boolean;
  /** What everybody has without paying. */
  free: Plan | null;
  plans: Plan[];
}

export interface Receipt {
  id: string;
  workerId: string;
  receiptNumber: string;
  amountPaise: number;
  /** Returned so far. */
  refundedPaise: number;
  isRefundOpen: boolean;
  name: Name;
  durationDays: number;
  method: string | null;
  razorpayPaymentId: string;
  isTest: boolean;
  at: Date;
}

export interface Account {
  uid: string;
  phone: string | null;
  name: string;
  isApproved: boolean;
  /** A running plan. Null means the free plan. */
  current: { tier: string; name: Name; validUntil: Date; graceUntil: Date; isPaid: boolean } | null;
  /** A smaller plan that is paid and waits for its turn. */
  next: { tier: string; name: Name; startsAt: Date } | null;
  payments: Receipt[];
}

const toDate = (value: unknown): Date => (value as { toDate(): Date } | undefined)?.toDate?.() ?? new Date(0);

function toReceipt(id: string, data: DocumentData): Receipt {
  return {
    id,
    workerId: data["workerId"],
    receiptNumber: data["receiptNumber"],
    amountPaise: data["amountPaise"],
    refundedPaise: data["refundedPaise"] ?? 0,
    isRefundOpen: data["refundStatus"] === "pending",
    name: data["plan"]["name"],
    durationDays: data["plan"]["durationDays"],
    method: data["method"] ?? null,
    razorpayPaymentId: data["razorpayPaymentId"] ?? "",
    isTest: data["isTest"] !== false,
    at: toDate(data["fulfilledAt"]),
  };
}

/** One receipt with the name on it, or null when it is not the worker's own. */
export async function loadReceipt(uid: string, id: string): Promise<{ receipt: Receipt; workerName: string } | null> {
  const { db } = firebase();
  const [payment, worker] = await Promise.all([getDoc(doc(db, `payments/${id}`)), getDoc(doc(db, `workers/${uid}`))]);
  const data = payment.data();
  return data?.["receiptNumber"]
    ? { receipt: toReceipt(id, data), workerName: worker.data()?.["displayName"] ?? "" }
    : null;
}

/** Everybody may see the prices, also without a login. */
export async function loadOffer(): Promise<Offer> {
  const { db } = firebase();
  // One read. The backend keeps the plans on sale here, smallest first.
  const plans = (await getDoc(doc(db, "app_config/public"))).data()?.["plans"] as
    | { isOn?: boolean; offer?: Plan[] }
    | undefined;
  const offer = plans?.offer ?? [];
  return {
    isOn: plans?.isOn === true,
    free: offer.find(({ tier }) => tier === "free") ?? null,
    plans: offer.filter(({ tier }) => tier !== "free"),
  };
}

export async function loadAccount({ uid, phoneNumber }: User): Promise<Account> {
  const { db } = firebase();
  const [worker, entitlement, payments, waiting] = await Promise.all([
    getDoc(doc(db, `workers/${uid}`)),
    getDoc(doc(db, `workers/${uid}/private/entitlement`)),
    getDocs(query(collection(db, "payments"), where("workerId", "==", uid), orderBy("createdAt", "desc"), limit(50))),
    getDocs(query(collection(db, "subscriptions"), where("workerId", "==", uid), where("status", "==", "scheduled"), limit(1))),
  ]);
  const plan = entitlement.data();
  const next = waiting.docs[0]?.data();
  const graceUntil = toDate(plan?.["graceUntil"]);
  return {
    uid,
    phone: phoneNumber,
    name: worker.data()?.["displayName"] ?? "",
    isApproved: worker.data()?.["verificationStatus"] === "approved",
    current:
      plan && graceUntil > new Date()
        ? {
            tier: plan["tier"],
            name: plan["name"],
            validUntil: toDate(plan["validUntil"]),
            graceUntil,
            isPaid: plan["source"] === "payment",
          }
        : null,
    next: next ? { tier: next["tier"], name: next["name"], startsAt: toDate(next["startsAt"]) } : null,
    payments: payments.docs
      .filter((item) => item.data()["receiptNumber"])
      .map((item) => toReceipt(item.id, item.data())),
  };
}

/** Undefined while the browser still looks for a login. */
export function useUser(): User | null | undefined {
  const [user, setUser] = useState<User | null>();
  useEffect(() => onAuthStateChanged(firebase().auth, setUser), []);
  return user;
}

/** Loads once and again on request. `load` must not change on every render. */
export function useLoaded<Value>(load: (() => Promise<Value>) | null) {
  const [state, setState] = useState<{ data: Value | null; error: AppError | null }>({ data: null, error: null });
  const reload = useCallback(async () => {
    if (!load) return;
    try {
      setState({ data: await load(), error: null });
    } catch (error) {
      setState({ data: null, error: toAppError(error) });
    }
  }, [load]);
  useEffect(() => void reload(), [reload]);
  return { ...state, reload };
}
