import { useAreas, useServices } from "@/features/catalogue/api";

/** Turns IDs into English names, and finds the town of a place. */
export function useNames() {
  const services = useServices();
  const areas = useAreas();
  const localities = areas.data?.localities ?? [];
  const placeOf = (id: string | null) => localities.find((area) => area.id === id);
  return {
    services: services.data ?? [],
    localities,
    zones: areas.data?.zones ?? [],
    serviceNames: (ids: string[]) =>
      ids.map((id) => services.data?.find((service) => service.id === id)?.name.en ?? id).join(", ") || "–",
    placeName: (id: string | null) => placeOf(id)?.name.en ?? id ?? "–",
    zoneOf: (id: string | null) => placeOf(id)?.zoneId ?? null,
    isReady: !!areas.data,
  };
}
