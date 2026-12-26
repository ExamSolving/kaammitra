import { useQuery, useQueryClient } from "@tanstack/react-query";
import { limit, orderBy, where, type DocumentData } from "firebase/firestore/lite";
import { callBackend } from "@/lib/backend";
import { FRESH, readList, toDate } from "@/lib/live";

export const ALL_ZONES = "all";
/** The same order as in the file for Excel. */
export const STAT_FIELDS = [
  "newCustomers",
  "newWorkers",
  "listedWorkers",
  "contacts",
  "enquiries",
  "accepted",
  "declined",
  "expired",
  "completed",
  "cancelled",
  "disputed",
  "reviews",
  "reports",
] as const;
export type StatField = (typeof STAT_FIELDS)[number];

export type DayStats = { date: string; updatedAt: Date | null } & Record<StatField, number | null>;

const toStats = (_id: string, data: DocumentData): DayStats => ({
  date: data["date"],
  updatedAt: toDate(data["updatedAt"]),
  ...(Object.fromEntries(STAT_FIELDS.map((field) => [field, data[field] ?? null])) as Record<StatField, number | null>),
});

/** The newest first. */
export const useStats = (zoneId: string, days: number) =>
  useQuery({
    queryKey: ["stats", zoneId, days],
    ...FRESH,
    queryFn: () => readList("stats", toStats, where("zoneId", "==", zoneId), orderBy("date", "desc"), limit(days)),
  });

/** The number of visible workers is a state, so the latest one counts. */
export function sumUp(days: DayStats[]): Record<StatField, number | null> {
  return Object.fromEntries(
    STAT_FIELDS.map((field) => [
      field,
      field === "listedWorkers"
        ? (days.find((day) => day[field] !== null)?.[field] ?? null)
        : days.reduce((sum, day) => sum + (day[field] ?? 0), 0),
    ]),
  ) as Record<StatField, number | null>;
}

export function useStatsCall() {
  const queries = useQueryClient();
  return {
    refresh: async () => {
      await callBackend("refreshStats");
      await queries.invalidateQueries({ queryKey: ["stats"] });
    },
    download: async (from: string, to: string, zoneId: string) => {
      const { csv } = await callBackend<{ csv: string }>("exportReport", { from, to, zoneId });
      // Excel needs the mark at the start to read the file as UTF-8.
      const url = URL.createObjectURL(new Blob([`\ufeff${csv}`], { type: "text/csv" }));
      const link = document.createElement("a");
      link.href = url;
      link.download = `kaammitra_${zoneId}_${from}_${to}.csv`;
      link.click();
      URL.revokeObjectURL(url);
      await queries.invalidateQueries({ queryKey: ["audit_logs"] });
    },
  };
}
