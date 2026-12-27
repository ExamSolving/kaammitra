import { useQuery, useQueryClient } from "@tanstack/react-query";
import { doc, getDoc, limit, orderBy, where } from "firebase/firestore/lite";
import { callBackend } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { FRESH, read, readList, toDate } from "@/lib/live";
import { sortPlans, type Entitlement, type Plan, type PlanPeriod, type PlanSwitch } from "./plan";

export const usePlans = (enabled = true) =>
  useQuery({
    queryKey: ["plans", "versions"],
    enabled,
    ...FRESH,
    queryFn: async () => sortPlans(await readList("plans", (id, data) => ({ ...(data as Omit<Plan, "id">), id }))),
  });

export const usePlanSwitch = (enabled = true) =>
  useQuery({
    queryKey: ["plans", "switch"],
    enabled,
    ...FRESH,
    queryFn: () =>
      read(async (): Promise<PlanSwitch> => {
        const plans = (await getDoc(doc(firebase().db, "app_config/public"))).data()?.["plans"] ?? {};
        return {
          isOn: plans["isOn"] === true,
          startedAt: toDate(plans["startedAt"]),
          trialUntil: toDate(plans["trialUntil"]),
          freeLimits: plans["freeLimits"] ?? null,
        };
      }),
  });

export const useEntitlement = (uid: string) =>
  useQuery({
    queryKey: ["plans", "worker", uid],
    ...FRESH,
    queryFn: () =>
      read(async (): Promise<Entitlement | null> => {
        const data = (await getDoc(doc(firebase().db, `workers/${uid}/private/entitlement`))).data();
        return data
          ? {
              planId: data["planId"],
              tier: data["tier"],
              limits: data["limits"],
              validUntil: toDate(data["validUntil"]),
              graceUntil: toDate(data["graceUntil"]),
              source: data["source"],
            }
          : null;
      }),
  });

export const usePlanHistory = (uid: string) =>
  useQuery({
    queryKey: ["plans", "history", uid],
    ...FRESH,
    queryFn: () =>
      readList(
        "subscriptions",
        (id, data): PlanPeriod => ({
          id,
          tier: data["tier"],
          kind: data["kind"] ?? "new",
          source: data["source"],
          status: data["status"],
          creditDays: data["creditDays"] ?? 0,
          startsAt: toDate(data["startsAt"]),
          endsAt: toDate(data["endsAt"]),
        }),
        where("workerId", "==", uid),
        orderBy("createdAt", "desc"),
        limit(20),
      ),
  });

export function usePlanActions() {
  const queries = useQueryClient();
  const send = (name: string) => async (payload: Record<string, unknown>) => {
    await callBackend(name, payload);
    await Promise.all(
      ["plans", "workers", "audit_logs"].map((key) => queries.invalidateQueries({ queryKey: [key] })),
    );
  };
  return { change: send("upsertPlan"), turn: send("switchPlans"), give: send("grantPlan") };
}
