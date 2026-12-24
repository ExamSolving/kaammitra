import { logger } from "firebase-functions/v2";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { firestore } from "../core/callable.js";
import { loadPlaces, needsSync, syncAllWorkers, syncWorker } from "./worker_listing.js";

/** Every change of a worker reaches the search a moment later. */
export const syncWorkerListing = onDocumentWritten("workers/{workerId}", async ({ data, params }) => {
  const after = data?.after.data();
  if (after && needsSync(data?.before.data(), after)) {
    const db = firestore();
    await syncWorker(db, params.workerId, await loadPlaces(db), new Date());
  }
});

/** A new, moved or closed place changes which workers reach it. */
export const syncAfterAreaChange = onDocumentWritten(
  { document: "service_areas/{areaId}", timeoutSeconds: 300, maxInstances: 1 },
  async ({ data }) => {
    const relevant = (area: Record<string, unknown> | undefined) =>
      JSON.stringify([area?.["type"], area?.["isActive"], area?.["centroid"]]);
    if (relevant(data?.before.data()) !== relevant(data?.after.data())) {
      logger.info("Places changed", { workers: await syncAllWorkers(firestore(), new Date()) });
    }
  },
);

/** The ranking also depends on the time since the last activity. */
export const refreshRankScores = onSchedule(
  { schedule: "10 3 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 540 },
  async () => {
    logger.info("Ranking refreshed", { workers: await syncAllWorkers(firestore(), new Date()) });
  },
);
