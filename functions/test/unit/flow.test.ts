import { readFileSync } from "node:fs";
import { expect, it } from "vitest";
import { addFlow, removeFlow, type FlowServices } from "../../src/dev/flow.js";
import { PEOPLE } from "../../src/dev/flow_people.js";
import { indiaDate } from "../../src/jobs/job_time.js";
import { repairRatings } from "../../src/reviews/check_ratings.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const seed = (name: string) =>
  JSON.parse(readFileSync(`../apps/mobile/assets/seed/${name}.json`, "utf8")) as ({ id: string } & Record<string, unknown>)[];

function start() {
  const store = new FakeFirestore();
  const logins = new Map<string, string>();
  const photos = new Set<string>();
  for (const { id, ...item } of seed("services")) store.docs.set(`services/${id}`, item);
  for (const { id, ...item } of seed("service_areas")) store.docs.set(`service_areas/${id}`, item);
  store.docs.set("admin_users/s_super_admin", {
    role: "super_admin",
    status: "active",
    zoneIds: [],
    displayName: "Sample",
  });
  const services: FlowServices = {
    files: {
      save: async (path) => void photos.add(path),
      remove: async (path) => void photos.delete(path),
      hide: async () => undefined,
      show: async () => undefined,
    },
    accounts: { deleteLogin: async (uid) => void logins.delete(uid), deleteFolder: async () => undefined },
    createLogin: async (uid, phone) => void logins.set(uid, phone),
  };
  return { store, services, logins, photos, db: store.asFirestore() };
}

// Shortly after midnight, in the morning, in the evening and before midnight in India.
it.each(["2026-12-25T19:00:00Z", "2026-12-26T03:40:00Z", "2026-12-26T14:00:00Z", "2026-12-26T18:20:00Z"])(
  "fills the local database with jobs in every state at %s, and takes them away",
  async (time) => {
    const now = new Date(time);
    const { store, db, services, logins, photos } = start();
    const before = new Map(store.docs);
    await addFlow(db, services, now);
    expect(logins.size).toBe(PEOPLE.length);
    expect(photos.size).toBeGreaterThan(40);

    const all = (name: string) => [...store.docs].filter(([path]) => new RegExp(`^${name}/[^/]+$`).test(path)).map(([, d]) => d);
    const states = (uid: string) =>
      all("enquiries")
        .filter((item) => item["customerId"] === uid || item["workerId"] === uid)
        .map((item) => String(item["bookingStatus"] ?? item["status"]))
        .sort();
    const everyState = [
      "awaiting_confirmation",
      "cancelled",
      "completed",
      "confirmed",
      "declined",
      "expired",
      "in_progress",
      "pending",
    ];
    expect([...new Set(states("demo_anita"))]).toEqual(everyState);
    expect(states("demo_ramesh").filter((state) => state === "pending")).toHaveLength(2);
    expect(states("demo_pooja")).toContain("disputed");
    expect(store.docs.get("users/demo_anita")?.["counters"]).toMatchObject({ openEnquiries: 1 });
    expect(store.docs.get("workers/demo_ramesh")).toMatchObject({ isListed: true, ratingCount: 3, completedJobs: 3 });
    expect(all("worker_reviews").length).toBeGreaterThanOrEqual(3);
    expect(all("workers").filter((worker) => worker["isListed"] === true)).toHaveLength(5);
    expect((await repairRatings(db, now)).repaired).toEqual([]);

    // Open enquiries can still be answered, and nothing lies in the future.
    for (const item of all("enquiries")) {
      if (item["status"] === "pending") expect((item["expiresAt"] as Date).getTime()).toBeGreaterThan(now.getTime());
      expect((item["updatedAt"] as Date).getTime()).toBeLessThanOrEqual(now.getTime());
      if (item["bookingStatus"] === "confirmed") expect(String(item["preferredDate"]) > indiaDate(now)).toBe(true);
    }
    expect(all("rate_limits").every((limit) => (limit["expireAt"] as Date) <= now)).toBe(true);

    // A second start gives the same picture again.
    await removeFlow(db, services, now);
    await addFlow(db, services, now);
    expect([...new Set(states("demo_anita"))]).toEqual(everyState);

    await removeFlow(db, services, now);
    const left = [...store.docs.keys()].filter(
      (path) => !before.has(path) && !/^(request_keys|rate_limits|stats|counters|audit_logs|app_config)\//.test(path),
    );
    expect(left).toEqual([]);
    expect(logins.size).toBe(0);
  },
  60_000,
);
