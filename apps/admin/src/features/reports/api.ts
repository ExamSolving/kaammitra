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
  type QueryConstraint,
} from "firebase/firestore/lite";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import type { Report } from "./report";

/** Others work on the same list, so it is never reused for long. */
const FRESH = { staleTime: 15_000, refetchOnWindowFocus: true } as const;

const toReport = (id: string, data: DocumentData): Report => ({
  id,
  reporterId: data["reporterId"],
  reporterName: data["reporterName"] ?? "",
  reporterPhone: data["reporterPhone"] ?? null,
  reportedUserId: data["reportedUserId"],
  reportedName: data["reportedName"] ?? "",
  reportedPhone: data["reportedPhone"] ?? null,
  reportedRole: data["reportedRole"],
  targetType: data["targetType"],
  targetId: data["targetId"],
  reasonCode: data["reasonCode"],
  details: data["details"] ?? "",
  quote: data["quote"] ?? null,
  photoPaths: data["photoPaths"] ?? [],
  isUrgent: data["priority"] === "high",
  zoneId: data["zoneId"] ?? null,
  status: data["status"],
  isClosed: data["isClosed"] === true,
  assignedTo: data["assignedTo"]?.name ?? null,
  outcome: data["outcome"] ?? null,
  createdAt: data["createdAt"]?.toDate() ?? null,
});

async function find(...constraints: QueryConstraint[]): Promise<Report[]> {
  try {
    const { docs } = await getDocs(query(collection(firebase().db, "reports"), ...constraints));
    return docs.map((item) => toReport(item.id, item.data()));
  } catch (error) {
    throw toAppError(error);
  }
}

export const useReports = (isClosed: boolean) =>
  useQuery({
    queryKey: ["reports", "list", isClosed],
    ...FRESH,
    queryFn: () => find(where("isClosed", "==", isClosed), orderBy("createdAt", "desc"), limit(100)),
  });

/** Several reports about one person say more than one. */
export const useReportsAbout = (uid: string | undefined) =>
  useQuery({
    queryKey: ["reports", "about", uid],
    ...FRESH,
    enabled: uid !== undefined,
    queryFn: () => find(where("reportedUserId", "==", uid), limit(50)),
  });

export const useReport = (id: string) =>
  useQuery({
    queryKey: ["reports", "one", id],
    ...FRESH,
    queryFn: async () => {
      try {
        const saved = await getDoc(doc(firebase().db, "reports", id));
        return saved.exists() ? toReport(id, saved.data()) : null;
      } catch (error) {
        throw toAppError(error);
      }
    },
  });

export function useResolveReport() {
  const queries = useQueryClient();
  return async (payload: Record<string, unknown>) => {
    await callBackend("resolveReport", payload);
    await Promise.all(["reports", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })));
  };
}
