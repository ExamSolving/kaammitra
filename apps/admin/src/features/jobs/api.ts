import { useQuery, useQueryClient } from "@tanstack/react-query";
import { doc, getDoc, limit, orderBy, where, type DocumentData, type QueryConstraint } from "firebase/firestore/lite";
import { callBackend } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { FRESH, read, readList, toDate } from "@/lib/live";
import { toBooking, toEnquiry, type Booking, type Enquiry } from "./job";

const PAGE = 100;

/** Enquiries in one state. Those that wait: the oldest first. */
export const useEnquiries = (status: "pending" | "expired") =>
  useQuery({
    queryKey: ["jobs", "enquiries", status],
    ...FRESH,
    // Minutes count here.
    refetchInterval: status === "pending" ? 60_000 : false,
    queryFn: () =>
      readList(
        "enquiries",
        toEnquiry,
        where("status", "==", status),
        orderBy("createdAt", status === "pending" ? "asc" : "desc"),
        limit(PAGE),
      ),
  });

const useBookings = (key: string, ...constraints: QueryConstraint[]) =>
  useQuery({
    queryKey: ["jobs", "bookings", key],
    ...FRESH,
    queryFn: () => readList("bookings", toBooking, ...constraints),
  });

export const useBookingList = (status: string) =>
  useBookings(
    status,
    ...(status === "all" ? [] : [where("status", "==", status)]),
    orderBy("createdAt", "desc"),
    limit(PAGE),
  );

/** Cancelled in the last moment, by either side. */
export const useLateCancels = () =>
  useBookings("late", where("isLateCancel", "==", true), orderBy("cancelledAt", "desc"), limit(PAGE));

/** The latest finished work, for finding unusual pairs. */
export const useFinished = () =>
  useBookings("finished", where("status", "==", "completed"), orderBy("completedAt", "desc"), limit(300));

/** Everything that one person sent or received. */
export const useJobsOf = (uid: string, side: "customerId" | "workerId") =>
  useQuery({
    queryKey: ["jobs", "of", side, uid],
    ...FRESH,
    queryFn: () => readList("enquiries", toEnquiry, where(side, "==", uid), orderBy("createdAt", "desc"), limit(50)),
  });

export interface JobEvent {
  id: string;
  type: string;
  role: string;
  note: string | null;
  at: Date | null;
}
const toEvent = (id: string, data: DocumentData): JobEvent => ({
  id,
  type: data["type"],
  role: data["actorRole"],
  note: data["note"] ?? null,
  at: toDate(data["at"]),
});

export interface JobDetails {
  enquiry: Enquiry;
  booking: Booking | null;
  events: JobEvent[];
}

export const useJob = (id: string) =>
  useQuery({
    queryKey: ["jobs", "one", id],
    ...FRESH,
    queryFn: async (): Promise<JobDetails | null> => {
      const { db } = firebase();
      const [enquiry, booking] = await read(() =>
        Promise.all([getDoc(doc(db, "enquiries", id)), getDoc(doc(db, "bookings", id))]),
      );
      if (!enquiry.exists()) return null;
      const events = await Promise.all(
        [`enquiries/${id}/events`, ...(booking.exists() ? [`bookings/${id}/events`] : [])].map((path) =>
          readList(path, toEvent),
        ),
      );
      return {
        enquiry: toEnquiry(id, enquiry.data()),
        booking: booking.exists() ? toBooking(id, booking.data()) : null,
        events: events.flat().sort((a, b) => (a.at?.getTime() ?? 0) - (b.at?.getTime() ?? 0)),
      };
    },
  });

/** Numbers of both people, read only when somebody wants to call. */
export const usePhones = (customerId: string, workerId: string) =>
  useQuery({
    queryKey: ["jobs", "phones", customerId, workerId],
    staleTime: 60_000,
    queryFn: () =>
      read(async () => {
        const { db } = firebase();
        const [customer, worker] = await Promise.all([
          getDoc(doc(db, "users", customerId)),
          getDoc(doc(db, "workers", workerId, "private", "contact")),
        ]);
        return {
          customer: (customer.data()?.["phone"] ?? null) as string | null,
          worker: (worker.data()?.["phone"] ?? null) as string | null,
        };
      }),
  });

export function useJobCall() {
  const queries = useQueryClient();
  return async (name: "noteFollowUp" | "resolveBookingDispute", payload: Record<string, unknown>) => {
    await callBackend(name, payload);
    await Promise.all(["jobs", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })));
  };
}
