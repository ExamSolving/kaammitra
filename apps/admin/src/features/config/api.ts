import { useQuery, useQueryClient } from "@tanstack/react-query";
import { doc, getDoc } from "firebase/firestore/lite";
import defaultLimits from "@shared/contracts/default_limits.json";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { toSettings, type SettingsChange } from "./settings";

async function loadSettings() {
  try {
    const { db } = firebase();
    const [shared, hidden] = await Promise.all([
      getDoc(doc(db, "app_config/public")),
      getDoc(doc(db, "app_config/private")),
    ]);
    return toSettings(shared.data(), hidden.data(), defaultLimits);
  } catch (error) {
    throw toAppError(error);
  }
}

export const useSettings = (enabled: boolean) =>
  useQuery({ queryKey: ["app_config"], queryFn: loadSettings, enabled });

export function useSaveSettings() {
  const queries = useQueryClient();
  return async (change: SettingsChange, reason: string) => {
    await callBackend("updateAppConfig", { ...change, reason });
    await queries.invalidateQueries({ queryKey: ["app_config"] });
  };
}
