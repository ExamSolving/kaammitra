import { useInfiniteQuery, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  collection,
  getDocs,
  limit,
  orderBy,
  query,
  startAfter,
  where,
  type QueryDocumentSnapshot,
} from "firebase/firestore/lite";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import type { Review, ReviewStatus } from "./review";

/** Others work on the same list, so it is never reused for long. */
const FRESH = { staleTime: 15_000, refetchOnWindowFocus: true } as const;
const PAGE = 25;

function toReview(item: QueryDocumentSnapshot): Review {
  const data = item.data();
  return {
    id: item.id,
    workerId: data["workerId"],
    workerName: data["workerName"] || data["workerId"],
    customerName: data["customerFirstName"] ?? "",
    zoneId: data["zoneId"] ?? null,
    rating: data["rating"],
    tags: data["tags"] ?? [],
    comment: data["comment"] ?? null,
    reply: data["reply"]?.text ?? null,
    status: data["status"],
    heldFor: data["heldFor"] ?? null,
    removeReason: data["removeReason"] ?? null,
    isEdited: data["isEdited"] === true,
    createdAt: data["createdAt"]?.toDate() ?? null,
  };
}

/** The newest first, of everybody or of one worker. */
export const useReviews = (status: ReviewStatus, workerId: string | null) =>
  useInfiniteQuery({
    queryKey: ["reviews", "list", status, workerId],
    ...FRESH,
    initialPageParam: null as QueryDocumentSnapshot | null,
    queryFn: async ({ pageParam }) => {
      try {
        const { docs } = await getDocs(
          query(
            collection(firebase().db, "reviews"),
            ...(workerId ? [where("workerId", "==", workerId)] : []),
            where("status", "==", status),
            orderBy("createdAt", "desc"),
            ...(pageParam ? [startAfter(pageParam)] : []),
            limit(PAGE),
          ),
        );
        return docs;
      } catch (error) {
        throw toAppError(error);
      }
    },
    getNextPageParam: (docs) => (docs.length < PAGE ? undefined : docs.at(-1)),
    select: ({ pages }) => pages.flat().map(toReview),
  });

/** For the home page. */
export const useHeldReviews = () =>
  useQuery({
    queryKey: ["reviews", "held"],
    ...FRESH,
    queryFn: async () => {
      try {
        const { docs } = await getDocs(
          query(collection(firebase().db, "reviews"), where("status", "==", "held"), limit(100)),
        );
        return docs.map(toReview);
      } catch (error) {
        throw toAppError(error);
      }
    },
  });

export function useModerateReview() {
  const queries = useQueryClient();
  return async (payload: Record<string, unknown>) => {
    await callBackend("moderateReview", payload);
    await Promise.all(
      ["reviews", "workers", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })),
    );
  };
}
