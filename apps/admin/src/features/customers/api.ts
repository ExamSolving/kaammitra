import { useInfiniteQuery, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  collection,
  doc,
  endAt,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  startAfter,
  startAt,
  where,
  type DocumentData,
  type QueryDocumentSnapshot,
} from "firebase/firestore/lite";
import rules from "@shared/contracts/operation_rules.json";
import { parseMobile } from "@/features/workers/worker";
import { callBackend } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { FRESH, read, readList, toDate } from "@/lib/live";
import type { Role } from "@/lib/permissions";

export const BLOCK_REASONS = rules.blockReasons;
const PAGE = 25;

export interface Customer {
  uid: string;
  name: string;
  phone: string | null;
  homeAreaId: string | null;
  status: string;
  hasWorkerProfile: boolean;
  wantsNews: boolean;
  lateCancels: number;
  block: { reasonCode: string; until: Date | null; byRole: string } | null;
  createdAt: Date | null;
}

const toCustomer = (uid: string, data: DocumentData): Customer => ({
  uid,
  name: data["displayName"] ?? "",
  phone: data["phone"] ?? null,
  homeAreaId: data["homeAreaId"] ?? null,
  status: data["accountStatus"] ?? "active",
  hasWorkerProfile: data["hasWorkerProfile"] === true,
  wantsNews: data["marketingOptIn"] === true,
  lateCancels: data["counters"]?.["lateCancels"] ?? 0,
  block: data["block"]
    ? { reasonCode: data["block"]["reasonCode"], until: toDate(data["block"]["until"]), byRole: data["block"]["byRole"] }
    : null,
  createdAt: toDate(data["createdAt"]),
});

/** The newest first; or only the blocked ones. */
export const useCustomers = (isBlocked: boolean, enabled: boolean) =>
  useInfiniteQuery({
    queryKey: ["customers", "list", isBlocked],
    ...FRESH,
    enabled,
    initialPageParam: null as QueryDocumentSnapshot | null,
    queryFn: ({ pageParam }) =>
      read(async () => {
        const { docs } = await getDocs(
          query(
            collection(firebase().db, "users"),
            ...(isBlocked ? [where("accountStatus", "==", "suspended")] : []),
            orderBy("createdAt", "desc"),
            ...(pageParam ? [startAfter(pageParam)] : []),
            limit(PAGE),
          ),
        );
        return docs;
      }),
    getNextPageParam: (docs) => (docs.length < PAGE ? undefined : docs.at(-1)),
    select: ({ pages }) => pages.flat().map((item) => toCustomer(item.id, item.data())),
  });

/** By the whole number, or by the beginning of the name. */
export const useFoundCustomers = (search: string) =>
  useQuery({
    queryKey: ["customers", "found", search],
    ...FRESH,
    enabled: search.length >= 2,
    queryFn: () => {
      const phone = parseMobile(search);
      return phone
        ? readList("users", toCustomer, where("phone", "==", phone), limit(5))
        : readList(
            "users",
            toCustomer,
            orderBy("displayName"),
            startAt(search),
            endAt(`${search}\uf8ff`),
            limit(PAGE),
          );
    },
  });

export const useCustomer = (uid: string) =>
  useQuery({
    queryKey: ["customers", "one", uid],
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const saved = await getDoc(doc(firebase().db, "users", uid));
        return saved.exists() ? toCustomer(uid, saved.data()) : null;
      }),
  });

export function useCustomerStatus() {
  const queries = useQueryClient();
  return async (payload: Record<string, unknown>) => {
    await callBackend("setUserAccountStatus", payload);
    await Promise.all(["customers", "jobs", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })));
  };
}

/** Days to choose from. Null means until staff decide. */
export const blockLengths = (role: Role): (number | null)[] => {
  const all = [1, 3, 7, 30, 90, null];
  return role === "moderator" ? all.filter((days) => days !== null && days <= rules.moderatorBlockDays) : all;
};
