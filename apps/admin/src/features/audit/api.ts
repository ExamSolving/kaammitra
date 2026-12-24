import { useInfiniteQuery } from "@tanstack/react-query";
import {
  collection,
  getDocs,
  limit,
  orderBy,
  query,
  startAfter,
  Timestamp,
  where,
  type QueryDocumentSnapshot,
} from "firebase/firestore/lite";
import { toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";

export interface AuditEntry {
  id: string;
  actorId: string;
  actorName: string;
  action: string;
  targetType: string;
  targetId: string;
  reason: string;
  before: Record<string, unknown>;
  after: Record<string, unknown>;
  at: Date;
}

export interface AuditFilter {
  actorId: string;
  targetId: string;
  /** Days in India, for example "2027-01-15". Empty means no limit. */
  from: string;
  to: string;
}

const DAY = 24 * 60 * 60 * 1000;

/** The start of a day in India, or null when it is not a date. */
export function indiaDay(day: string): Date | null {
  const date = new Date(`${day}T00:00:00+05:30`);
  return Number.isNaN(date.getTime()) ? null : date;
}

export function auditConditions({ actorId, targetId, from, to }: AuditFilter) {
  const start = indiaDay(from);
  const end = indiaDay(to);
  return [
    ...(actorId ? [where("actorId", "==", actorId)] : []),
    ...(targetId ? [where("targetId", "==", targetId)] : []),
    ...(start ? [where("at", ">=", Timestamp.fromDate(start))] : []),
    // The last day counts completely.
    ...(end ? [where("at", "<", Timestamp.fromMillis(end.getTime() + DAY))] : []),
  ];
}

export function useAuditLog(filter: AuditFilter, pageSize = 25) {
  return useInfiniteQuery({
    queryKey: ["audit_logs", filter, pageSize],
    // New entries appear all the time, so this list is never reused for long.
    staleTime: 10_000,
    initialPageParam: null as QueryDocumentSnapshot | null,
    queryFn: async ({ pageParam }) => {
      try {
        const { docs } = await getDocs(
          query(
            collection(firebase().db, "audit_logs"),
            ...auditConditions(filter),
            orderBy("at", "desc"),
            ...(pageParam ? [startAfter(pageParam)] : []),
            limit(pageSize),
          ),
        );
        return docs;
      } catch (error) {
        throw toAppError(error);
      }
    },
    getNextPageParam: (docs) => (docs.length < pageSize ? undefined : docs.at(-1)),
    select: ({ pages }) =>
      pages.flat().map((doc): AuditEntry => {
        const data = doc.data();
        return {
          id: doc.id,
          actorId: data["actorId"],
          actorName: data["actorName"] || data["actorId"],
          action: data["action"],
          targetType: data["targetType"],
          targetId: data["targetId"],
          reason: data["reason"],
          before: data["before"] ?? {},
          after: data["after"] ?? {},
          at: (data["at"] as Timestamp).toDate(),
        };
      }),
  });
}
