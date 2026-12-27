import { useInfiniteQuery, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  collection,
  collectionGroup,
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
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import type { DraftForm } from "./draft";
import {
  parseMobile,
  type AccountStatus,
  type QueueEntry,
  type Verification,
  type Worker,
  type WorkerRow,
} from "./worker";

/** Others work on the same list, so it is never reused for long. */
const FRESH = { staleTime: 15_000, refetchOnWindowFocus: true } as const;

const date = (value: unknown): Date | null =>
  value && typeof value === "object" && "toDate" in value ? (value as { toDate(): Date }).toDate() : null;

async function read<Result>(load: () => Promise<Result>): Promise<Result> {
  try {
    return await load();
  } catch (error) {
    throw toAppError(error);
  }
}

export const useQueue = (enabled = true) =>
  useQuery({
    queryKey: ["workers", "queue"],
    enabled,
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const { docs } = await getDocs(
          query(collection(firebase().db, "worker_reviews"), orderBy("since"), limit(200)),
        );
        return docs.map((item): QueueEntry => {
          const data = item.data();
          return {
            uid: item.id,
            kind: data["kind"],
            displayName: data["displayName"],
            serviceIds: data["serviceIds"] ?? [],
            homeAreaId: data["homeAreaId"] ?? null,
            zoneId: data["zoneId"] ?? null,
            since: date(data["since"]) ?? new Date(0),
          };
        });
      }),
  });

const toRow = (uid: string, data: DocumentData): WorkerRow => ({
  uid,
  displayName: data["displayName"] ?? "",
  serviceIds: data["serviceIds"] ?? [],
  homeAreaId: data["homeAreaId"] ?? null,
  verification: data["verificationStatus"],
  account: data["accountStatus"],
  createdAt: date(data["createdAt"]),
});

export type WorkerFilter = "all" | Verification | Extract<AccountStatus, "suspended" | "banned">;

const PAGE = 25;

export const useWorkers = (filter: WorkerFilter, enabled: boolean) =>
  useInfiniteQuery({
    queryKey: ["workers", "list", filter],
    enabled,
    ...FRESH,
    initialPageParam: null as QueryDocumentSnapshot | null,
    queryFn: ({ pageParam }) =>
      read(async () => {
        const field = filter === "suspended" || filter === "banned" ? "accountStatus" : "verificationStatus";
        const { docs } = await getDocs(
          query(
            collection(firebase().db, "workers"),
            ...(filter === "all" ? [] : [where(field, "==", filter)]),
            orderBy("createdAt", "desc"),
            ...(pageParam ? [startAfter(pageParam)] : []),
            limit(PAGE),
          ),
        );
        return docs;
      }),
    getNextPageParam: (docs) => (docs.length < PAGE ? undefined : docs.at(-1)),
    select: ({ pages }) => pages.flat().map((item) => toRow(item.id, item.data())),
  });

/** By the whole number, or by the beginning of the name. */
export const useFoundWorkers = (text: string) =>
  useQuery({
    queryKey: ["workers", "found", text],
    enabled: text.length >= 2,
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const { db } = firebase();
        const phone = parseMobile(text);
        if (!phone) {
          const { docs } = await getDocs(
            query(collection(db, "workers"), orderBy("displayName"), startAt(text), endAt(`${text}\uf8ff`), limit(PAGE)),
          );
          return docs.map((item) => toRow(item.id, item.data()));
        }
        const contacts = await getDocs(query(collectionGroup(db, "private"), where("phone", "==", phone), limit(5)));
        const found = await Promise.all(
          contacts.docs.map((contact) => getDoc(doc(db, "workers", contact.ref.parent.parent?.id ?? "-"))),
        );
        return found.flatMap((item) => (item.exists() ? [toRow(item.id, item.data())] : []));
      }),
  });

export const useWorker = (uid: string) =>
  useQuery({
    queryKey: ["workers", "one", uid],
    ...FRESH,
    // Never change the page while somebody reads it or decides.
    refetchOnWindowFocus: false,
    queryFn: () =>
      read(async (): Promise<Worker | null> => {
        const base = doc(firebase().db, "workers", uid);
        const [worker, contact, status, verification, portfolio] = await Promise.all([
          getDoc(base),
          getDoc(doc(base, "private", "contact")),
          getDoc(doc(base, "private", "status")),
          getDoc(doc(base, "private", "verification")),
          getDocs(query(collection(base, "portfolio"), orderBy("sortOrder", "desc"))),
        ]);
        return worker.exists()
          ? toWorker(uid, worker.data(), contact.data() ?? {}, status.data() ?? {}, verification.data() ?? {}, portfolio.docs)
          : null;
      }),
  });

function toWorker(
  uid: string,
  data: DocumentData,
  contact: DocumentData,
  status: DocumentData,
  verification: DocumentData,
  photos: QueryDocumentSnapshot[],
): Worker {
  return {
    ...toRow(uid, data),
    photoPath: data["photoPath"] ?? null,
    about: data["about"] ?? "",
    experienceYears: data["experienceYears"] ?? null,
    languages: data["languages"] ?? [],
    visitChargePaise: data["visitChargePaise"] ?? null,
    startingPricePaise: data["startingPricePaise"] ?? null,
    radiusKm: data["radiusKm"] ?? null,
    shownServiceIds: data["shownServiceIds"] ?? data["serviceIds"] ?? [],
    shownPhotos: data["shownPhotos"] ?? photos.length,
    workingHours: data["workingHours"] ?? {},
    ratingAvg: data["ratingAvg"] ?? 0,
    ratingCount: data["ratingCount"] ?? 0,
    isListed: data["isListed"] === true,
    // One key "any|place" for each place, see functions/src/workers/worker_listing.ts.
    reachedAreaIds: ((data["searchKeys"] ?? []) as string[])
      .filter((key) => key.startsWith("any|"))
      .map((key) => key.slice(4)),
    phone: contact["phone"] ?? null,
    whatsappPhone: contact["whatsappPhone"] ?? null,
    reasonCode: status["statusReasonCode"] ?? null,
    message: status["messageToWorker"] ?? null,
    suspendedUntil: date(status["suspendedUntil"]),
    appeal: status["appealStatus"] ? { status: status["appealStatus"], note: status["appealNote"] ?? "" } : null,
    pendingChanges: status["pendingChanges"] ?? {},
    seenAt: date(status["updatedAt"])?.getTime() ?? 0,
    check: {
      decidedAt: date(verification["decidedAt"]),
      checkedBy: verification["checkedBy"] ?? null,
      idType: verification["idType"] ?? null,
      method: verification["method"] ?? null,
      notes: verification["notes"] ?? null,
      isAssisted: !!verification["assistedBy"],
    },
    photos: photos.map((photo) => {
      const item = photo.data();
      return { id: photo.id, path: item["path"], thumbPath: item["thumbPath"], serviceId: item["serviceId"] };
    }),
  };
}

export interface Draft {
  phone: string;
  displayName: string;
  serviceIds: string[];
  homeAreaId: string;
  expireAt: Date | null;
  form: DraftForm;
}

const rupees = (value: unknown) => (typeof value === "number" ? String(value / 100) : "");

export const useDrafts = (enabled: boolean) =>
  useQuery({
    queryKey: ["workers", "drafts"],
    enabled,
    ...FRESH,
    queryFn: () =>
      read(async () => {
        const { docs } = await getDocs(
          query(collection(firebase().db, "assisted_drafts"), orderBy("updatedAt", "desc"), limit(100)),
        );
        return docs.map((item): Draft => {
          const data = item.data();
          return {
            phone: item.id,
            displayName: data["displayName"],
            serviceIds: data["serviceIds"],
            homeAreaId: data["homeAreaId"],
            expireAt: date(data["expireAt"]),
            form: {
              phone: item.id.replace("+91", ""),
              displayName: data["displayName"],
              languages: data["languages"],
              usesWhatsapp: data["whatsappPhone"] !== null,
              serviceIds: data["serviceIds"],
              years: String(data["experienceYears"]),
              visitCharge: rupees(data["visitChargePaise"]),
              startingPrice: rupees(data["startingPricePaise"]),
              about: data["about"],
              homeAreaId: data["homeAreaId"],
              radiusKm: data["radiusKm"],
              // Asked again for every change.
              hasAgreed: false,
            },
          };
        });
      }),
  });

export function useWorkerActions() {
  const queries = useQueryClient();
  const send = (name: string) => async (payload: Record<string, unknown>) => {
    await callBackend(name, payload);
    await Promise.all([
      queries.invalidateQueries({ queryKey: ["workers"] }),
      queries.invalidateQueries({ queryKey: ["audit_logs"] }),
    ]);
  };
  return {
    review: send("reviewWorkerApplication"),
    setAccount: send("setWorkerAccountStatus"),
    saveDraft: send("createAssistedDraft"),
  };
}
