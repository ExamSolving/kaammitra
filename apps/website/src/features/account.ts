import { onAuthStateChanged, type User } from "firebase/auth";
import { collection, doc, getDoc, getDocs, limit, orderBy, query, where } from "firebase/firestore/lite";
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
  sortOrder: number;
  limits: { services: number; portfolio: number; radiusKm: number; rankBoost: number; featuredDays: number };
}

export interface Offer {
  isOn: boolean;
  plans: Plan[];
}

export interface Account {
  uid: string;
  phone: string | null;
  name: string;
  isApproved: boolean;
  /** A running plan. Null means the free plan. */
  current: { tier: string; name: Name; validUntil: Date; graceUntil: Date; isPaid: boolean } | null;
  payments: { id: string; receiptNumber: string; amountPaise: number; name: Name; at: Date }[];
}

const toDate = (value: unknown): Date => (value as { toDate(): Date } | undefined)?.toDate?.() ?? new Date(0);

/** Everybody may see the prices, also without a login. */
export async function loadOffer(): Promise<Offer> {
  const { db } = firebase();
  const [config, { docs }] = await Promise.all([
    getDoc(doc(db, "app_config/public")),
    getDocs(query(collection(db, "plans"), where("status", "==", "active"))),
  ]);
  return {
    isOn: config.data()?.["plans"]?.["isOn"] === true,
    plans: docs
      .map((item) => ({ ...(item.data() as Omit<Plan, "id">), id: item.id }))
      .filter(({ tier }) => tier !== "free")
      .sort((a, b) => a.sortOrder - b.sortOrder),
  };
}

export async function loadAccount({ uid, phoneNumber }: User): Promise<Account> {
  const { db } = firebase();
  const [worker, entitlement, payments] = await Promise.all([
    getDoc(doc(db, `workers/${uid}`)),
    getDoc(doc(db, `workers/${uid}/private/entitlement`)),
    getDocs(query(collection(db, "payments"), where("workerId", "==", uid), orderBy("createdAt", "desc"), limit(20))),
  ]);
  const plan = entitlement.data();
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
    payments: payments.docs
      .filter((item) => item.data()["receiptNumber"])
      .slice(0, 5)
      .map((item) => {
        const data = item.data();
        return {
          id: item.id,
          receiptNumber: data["receiptNumber"],
          amountPaise: data["amountPaise"],
          name: data["plan"]["name"],
          at: toDate(data["fulfilledAt"]),
        };
      }),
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
