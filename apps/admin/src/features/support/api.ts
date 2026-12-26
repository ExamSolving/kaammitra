import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  collection,
  doc,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  where,
  type DocumentData,
} from "firebase/firestore/lite";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";

/** Others work on the same list, so it is never reused for long. */
const FRESH = { staleTime: 15_000, refetchOnWindowFocus: true } as const;

export interface Ticket {
  id: string;
  number: string;
  userId: string;
  userName: string;
  phone: string | null;
  category: string;
  firstText: string;
  status: "open" | "waiting_user" | "resolved";
  isClosed: boolean;
  assignedTo: string | null;
  dueAt: Date | null;
  createdAt: Date | null;
}

export interface TicketMessage {
  id: string;
  isStaff: boolean;
  /** Only staff see it. */
  isInternal: boolean;
  text: string;
  at: Date | null;
}

export interface DeletionRequest {
  uid: string;
  userName: string;
  phone: string | null;
  status: "pending" | "processing" | "cancelled" | "completed";
  via: "app" | "website";
  requestedAt: Date | null;
  scheduledFor: Date | null;
  blockedReason: string | null;
}

const toTicket = (id: string, data: DocumentData): Ticket => ({
  id,
  number: data["number"],
  userId: data["userId"],
  userName: data["userName"] ?? "",
  phone: data["phone"] ?? null,
  category: data["category"],
  firstText: data["firstText"] ?? "",
  status: data["status"],
  isClosed: data["isClosed"] === true,
  assignedTo: data["assignedTo"]?.name ?? null,
  dueAt: data["dueAt"]?.toDate() ?? null,
  createdAt: data["createdAt"]?.toDate() ?? null,
});

async function read<Result>(work: () => Promise<Result>): Promise<Result> {
  try {
    return await work();
  } catch (error) {
    throw toAppError(error);
  }
}

export const useTickets = (isClosed: boolean) =>
  useQuery({
    queryKey: ["support", "list", isClosed],
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const { docs } = await getDocs(
          query(
            collection(firebase().db, "support_tickets"),
            where("isClosed", "==", isClosed),
            orderBy("createdAt", "desc"),
            limit(100),
          ),
        );
        return docs.map((item) => toTicket(item.id, item.data()));
      }),
  });

export const useTicket = (id: string) =>
  useQuery({
    queryKey: ["support", "one", id],
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const base = doc(firebase().db, "support_tickets", id);
        const [ticket, messages] = await Promise.all([getDoc(base), getDocs(collection(base, "messages"))]);
        return ticket.exists()
          ? {
              ticket: toTicket(id, ticket.data()),
              // The ID is the number of the message.
              messages: messages.docs
                .map((item): TicketMessage => {
                  const data = item.data();
                  return {
                    id: item.id,
                    isStaff: data["senderRole"] === "staff",
                    isInternal: data["isInternal"] === true,
                    text: data["text"],
                    at: data["at"]?.toDate() ?? null,
                  };
                })
                .sort((a, b) => (a.id < b.id ? -1 : 1)),
            }
          : null;
      }),
  });

/** What is still to do, the next one first. */
export const useDeletionRequests = () =>
  useQuery({
    queryKey: ["deletions"],
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const requests = collection(firebase().db, "deletion_requests");
        const lists = await Promise.all(
          ["processing", "pending"].map((status) =>
            getDocs(query(requests, where("status", "==", status), orderBy("scheduledFor"), limit(100))),
          ),
        );
        return lists
          .flatMap(({ docs }) => docs)
          .map((item): DeletionRequest => {
            const data = item.data();
            return {
              uid: item.id,
              userName: data["userName"] ?? "",
              phone: data["phone"] ?? null,
              status: data["status"],
              via: data["requestedVia"],
              requestedAt: data["requestedAt"]?.toDate() ?? null,
              scheduledFor: data["scheduledFor"]?.toDate() ?? null,
              blockedReason: data["blockedReason"] ?? null,
            };
          });
      }),
  });

export function useSupportCall() {
  const queries = useQueryClient();
  return async (name: "answerSupportTicket" | "finishAccountDeletion", payload: Record<string, unknown>) => {
    try {
      await callBackend(name, payload);
    } finally {
      // An interrupted deletion has changed something too.
      await Promise.all(
        ["support", "deletions", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })),
      );
    }
  };
}

/** Nobody has answered in time. A question that waits for the person is fine. */
export const isOverdue = ({ status, dueAt }: Pick<Ticket, "status" | "dueAt">, now = Date.now()): boolean =>
  status === "open" && dueAt !== null && dueAt.getTime() < now;
