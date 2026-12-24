import { collection, getDocs, type DocumentData } from "firebase/firestore/lite";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import seedAreas from "@seed/service_areas.json";
import seedServices from "@seed/services.json";
import type { CatalogueArea, CatalogueLocality, CatalogueZone } from "@shared/catalogue/localities.mjs";
import { callBackend, toAppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { mergeLists, type Service, type Stored } from "./catalogue";

async function readAll(name: string): Promise<[string, DocumentData][]> {
  try {
    const { docs } = await getDocs(collection(firebase().db, name));
    return docs.map((doc) => [doc.id, doc.data()]);
  } catch (error) {
    throw toAppError(error);
  }
}

async function loadServices(): Promise<Stored<Service>[]> {
  const online = (await readAll("services")).map(([id, data]) => ({
    id,
    name: data["name"],
    iconKey: data["iconKey"],
    keywords: data["keywords"] ?? [],
    commonProblems: data["commonProblems"] ?? [],
    sortOrder: data["sortOrder"] ?? 0,
    isActive: data["isActive"] === true,
  }));
  const inApp = seedServices.map((service) => ({ ...service, commonProblems: [] }));
  return mergeLists<Service>(inApp, online).sort((a, b) => a.sortOrder - b.sortOrder);
}

async function loadAreas(): Promise<Stored<CatalogueArea>[]> {
  const online = (await readAll("service_areas")).flatMap(([id, data]): CatalogueArea[] => {
    const base = { id, name: data["name"], isActive: data["isActive"] === true };
    if (data["type"] === "zone") {
      return [{ ...base, type: "zone", parentId: data["parentId"] }];
    }
    if (data["type"] !== "locality") return [];
    const { latitude, longitude } = data["centroid"];
    return [
      {
        ...base,
        type: "locality",
        zoneId: data["zoneId"],
        aliases: data["aliases"] ?? [],
        pincodes: data["pincodes"] ?? [],
        centroid: { latitude, longitude },
      },
    ];
  });
  return mergeLists(seedAreas as CatalogueArea[], online);
}

export const useServices = (enabled = true) =>
  useQuery({ queryKey: ["services"], queryFn: loadServices, enabled });

export const useAreas = (enabled = true) =>
  useQuery({
    queryKey: ["service_areas"],
    queryFn: loadAreas,
    enabled,
    select: (areas) => ({
      zones: areas.filter((area): area is Stored<CatalogueZone> => area.type === "zone"),
      localities: areas.filter((area): area is Stored<CatalogueLocality> => area.type === "locality"),
    }),
  });

export function useSaveService() {
  const queries = useQueryClient();
  return async (service: Service, reason: string) => {
    await callBackend("upsertService", { ...service, reason });
    await queries.invalidateQueries({ queryKey: ["services"] });
  };
}

export const saveArea = (area: CatalogueArea, reason: string) =>
  callBackend("upsertServiceArea", { ...area, reason });

export function useSaveArea() {
  const queries = useQueryClient();
  /** The backend refuses a locality whose town is not online, so that goes first. */
  return async (area: CatalogueArea, reason: string, missingZone?: CatalogueZone) => {
    if (missingZone) await saveArea(missingZone, reason);
    await saveArea(area, reason);
    await queries.invalidateQueries({ queryKey: ["service_areas"] });
  };
}

/** Removes the marker that only the portal uses. */
export function withoutMarker<Item extends { isOnline: boolean }>(item: Item): Omit<Item, "isOnline"> {
  const { isOnline: _, ...rest } = item;
  return rest;
}
