import type { Firestore } from "firebase-admin/firestore";
import { beforeEach, describe, expect, it } from "vitest";
import { HOUR, NIGHT, QUARTER_HOUR, runSteps, type Step } from "../../src/timers.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const db = {} as Firestore;
let ran: string[] = [];
const step = (name: string, hour?: number, error?: Error): Step => ({
  name,
  ...(hour !== undefined && { hour }),
  run: async () => {
    ran.push(name);
    if (error) throw error;
  },
});

beforeEach(() => void (ran = []));

describe("timers", () => {
  it("hold every piece of work exactly once", () => {
    expect([QUARTER_HOUR, HOUR, NIGHT].map((steps) => steps.map(({ name }) => name))).toEqual([
      ["Enquiries closed"],
      ["Bookings completed", "Blocks ended", "Plans checked", "Workers reminded", "Forgotten bookings closed"],
      ["Days counted", "Ratings checked", "Ranking refreshed", "Old enquiry photos deleted", "Accounts erased"],
    ]);
  });

  it("go on after a step that fails, one after another", async () => {
    const steps = [step("one"), step("two", undefined, new Error("broken")), step("three")];
    expect(await runSteps(steps, db, new Date())).toEqual(["two"]);
    expect(ran).toEqual(["one", "two", "three"]);
  });

  it("send the morning reminder once a day, at 9:30 in India", async () => {
    for (let hour = 0; hour < 24; hour += 1) {
      // 0:00 UTC is 5:30 in India.
      await runSteps([step("morning", 9), step("always")], db, new Date(Date.UTC(2027, 4, 1, hour)));
    }
    expect(ran.filter((name) => name === "morning")).toHaveLength(1);
    expect(ran.filter((name) => name === "always")).toHaveLength(24);
    ran = [];
    await runSteps([step("morning", 9)], db, new Date("2027-05-01T04:00:00Z"));
    expect(ran).toEqual(["morning"]);
  });

  it("work with an empty database, as on the first day", async () => {
    const store = new FakeFirestore().asFirestore();
    const morning = new Date("2027-05-01T04:00:00Z");
    expect(await runSteps(QUARTER_HOUR, store, morning)).toEqual([]);
    expect(await runSteps(HOUR, store, morning)).toEqual([]);
    // Photos need the real storage.
    expect(await runSteps(NIGHT.filter(({ name }) => !name.includes("photos")), store, morning)).toEqual([]);
  });
});
