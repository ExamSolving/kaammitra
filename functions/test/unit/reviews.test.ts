import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";
import type { z } from "zod";
import rules from "../../../packages/contracts/review_rules.json" with { type: "json" };
import { AppError } from "../../src/core/errors.js";
import { runSecureCall, type SecureCallOptions } from "../../src/core/secure_call.js";
import { readSettings } from "../../src/core/settings.js";
import { moderateReviewOptions } from "../../src/reviews/moderate_review.js";
import { changeTotals } from "../../src/reviews/rating_totals.js";
import { replyToReviewOptions } from "../../src/reviews/reply_to_review.js";
import { hasInsult, REVIEW_RULES } from "../../src/reviews/review_rules.js";
import { submitReviewOptions } from "../../src/reviews/submit_review.js";
import { needsSync, rankScore } from "../../src/workers/worker_listing.js";
import { newWorker } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const HOUR = 60 * 60 * 1000;
const START = new Date("2027-01-15T06:30:00.000Z");
const ID = "e_sample";
let now: Date;
let store: FakeFirestore;
let nextId = 0;

function send<Schema extends z.ZodType>(options: SecureCallOptions<Schema>, payload: unknown, uid: string) {
  const isStaff = uid.startsWith("s_");
  return runSecureCall(
    options,
    {
      data: { requestId: `request-id-number-${nextId++}`, payload },
      caller: { uid, phone: null, authTime: now.getTime() / 1000 - 60, hasSecondFactor: isStaff },
      isAppVerified: true,
    },
    {
      db: store.asFirestore(),
      loadSettings: async () => readSettings(undefined),
      now: () => now,
      isEmulator: false,
      warn: () => undefined,
    },
  );
}
const refusal = (promise: Promise<unknown>) =>
  promise.then(
    () => "none",
    (error: unknown) =>
      error instanceof AppError ? [error.code, ...(error.details.fields ?? [])].join(" ") : String(error),
  );
const sample = (name: string) =>
  JSON.parse(readFileSync(`../packages/contracts/samples/${name}_request.json`, "utf8")).payload;

const rate = (rating: number, changes: object = {}, bookingId = ID, uid = "c_anita") =>
  send(submitReviewOptions, { ...sample("submit_review"), bookingId, rating, tags: [], ...changes }, uid);
const reply = (uid = "w_ramesh", text = "Thank you.") =>
  send(replyToReviewOptions, { ...sample("reply_to_review"), text }, uid);
const moderate = (action: string, by = "s_mod", reviewId = ID) =>
  send(
    moderateReviewOptions,
    action === "remove" ? { ...sample("remove_review"), reviewId } : { action, reviewId, note: "Checked" },
    by,
  );
const get = (path: string) => store.docs.get(path) ?? {};
const review = (id = ID) => get(`reviews/${id}`);
const totals = () => {
  const { ratingAvg, ratingCount } = get("workers/w_ramesh");
  return [ratingCount, ratingAvg];
};
const messages = (uid: string) => store.in(`users/${uid}/notifications`).map(({ type }) => type);
const later = (hours: number) => (now = new Date(now.getTime() + hours * HOUR));

function addBooking(id: string, changes: object = {}) {
  store.docs.set(`bookings/${id}`, {
    customerId: "c_anita",
    workerId: "w_ramesh",
    customerFirstName: "Anita",
    serviceId: "plumber",
    zoneId: "zone",
    status: "completed",
    completedAt: START,
    reviewId: null,
    ...changes,
  });
}

beforeEach(() => {
  now = START;
  store = new FakeFirestore();
  for (const uid of ["c_anita", "c_sunita", "w_ramesh", "w_other"]) {
    store.docs.set(`users/${uid}`, { accountStatus: "active" });
  }
  store.docs.set("workers/w_ramesh", { ...newWorker(START), homeAreaId: "town", isListed: true });
  store.docs.set("service_areas/town", { zoneId: "zone" });
  const staff = { displayName: "Staff", role: "moderator", status: "active" };
  store.docs.set("admin_users/s_mod", { ...staff, zoneIds: [] });
  store.docs.set("admin_users/s_away", { ...staff, zoneIds: ["another_zone"] });
  addBooking(ID);
});

describe("totals", () => {
  it("match the reviews after many changes", async () => {
    // The same steps on real records and on a plain list.
    const list = new Map<string, number>();
    const check = () => {
      const stars = [...list.values()];
      const sum = stars.reduce((all, item) => all + item, 0);
      expect(totals()).toEqual([
        stars.length,
        stars.length === 0 ? 0 : Math.round((sum / stars.length) * 100) / 100,
      ]);
    };
    for (let i = 0; i < 8; i++) {
      const uid = `c_${i}00`;
      const id = `b_${i}00`;
      store.docs.set(`users/${uid}`, { accountStatus: "active" });
      addBooking(id, { customerId: uid });
      await rate((i % 5) + 1, {}, id, uid);
      list.set(id, (i % 5) + 1);
      check();
      if (i % 2 === 0) {
        await rate(5 - (i % 5), {}, id, uid);
        list.set(id, 5 - (i % 5));
        check();
      }
      if (i % 3 === 0) {
        await moderate("remove", "s_mod", id);
        list.delete(id);
        check();
      }
      if (i === 6) {
        await moderate("publish", "s_mod", id);
        list.set(id, 5 - (i % 5));
        check();
      }
    }
  });

  it("start with nothing and never fall below it", () => {
    const empty = changeTotals({}, { remove: 5, add: null });
    expect(empty).toMatchObject({ ratingCount: 0, ratingAvg: 0 });
    const three = [5, 5, 4].reduce(
      (worker, add) => changeTotals(worker, { remove: null, add: add as 4 | 5 }),
      empty,
    );
    expect(three).toEqual({
      ratingBreakdown: { 1: 0, 2: 0, 3: 0, 4: 1, 5: 2 },
      ratingCount: 3,
      ratingAvg: 4.67,
    });
  });

  it("change the ranking", async () => {
    const before = get("workers/w_ramesh");
    await rate(5);
    const after = get("workers/w_ramesh");
    expect(needsSync(before, after)).toBe(true);
    expect(rankScore(after, now)).toBeGreaterThan(rankScore(before, now));
  });
});

describe("a review", () => {
  it("is saved once for the job, and the worker hears about it", async () => {
    expect(await rate(5, { tags: ["on_time"] })).toEqual({ status: "published" });
    expect(review()).toMatchObject({
      workerId: "w_ramesh",
      customerFirstName: "Anita",
      rating: 5,
      tags: ["on_time"],
      reply: null,
      isEdited: false,
    });
    expect(get(`bookings/${ID}`)["reviewId"]).toBe(ID);
    expect(messages("w_ramesh")).toEqual(["review_received"]);
  });

  it("needs a completed job of this customer, within 30 days", async () => {
    expect(await refusal(rate(5, {}, ID, "c_sunita"))).toBe("not-found");
    expect(await refusal(rate(5, {}, ID, "w_ramesh"))).toBe("not-found");
    expect(await refusal(rate(5, {}, "e_missing"))).toBe("not-found");
    for (const status of ["confirmed", "in_progress", "awaiting_confirmation", "disputed", "cancelled"]) {
      addBooking(ID, { status });
      expect(await refusal(rate(5))).toBe("not-allowed-now status");
    }
    addBooking(ID);
    later(30 * 24 + 1);
    expect(await refusal(rate(5))).toBe("not-allowed-now completedAt");
    expect(totals()).toEqual([0, 0]);
  });

  it("can be corrected once within 48 hours", async () => {
    await rate(2);
    later(47);
    await rate(4, { comment: "He came back and repaired it." });
    expect(review()).toMatchObject({ rating: 4, isEdited: true, createdAt: START });
    expect(totals()).toEqual([1, 4]);
    expect(await refusal(rate(5))).toBe("not-allowed-now editableUntil");
    // One message, not two.
    expect(messages("w_ramesh")).toHaveLength(1);

    addBooking("e_second");
    await rate(3, {}, "e_second");
    later(48);
    expect(await refusal(rate(5, {}, "e_second"))).toBe("not-allowed-now editableUntil");
  });

  it("accepts only sensible values", async () => {
    expect(await refusal(rate(0))).toMatch(/^invalid-input/);
    expect(await refusal(rate(4.5))).toMatch(/^invalid-input/);
    expect(await refusal(rate(5, { tags: ["late"] }))).toBe("invalid-input tags");
    expect(await refusal(rate(5, { comment: "Call 98000 00001" }))).toBe("invalid-input comment");
    expect(await rate(1, { tags: ["late", "poor_work"], comment: "" })).toEqual({ status: "published" });
    expect(review()["comment"]).toBeNull();
  });

  it("waits for staff when it contains an insult, and counts only then", async () => {
    expect(await rate(1, { comment: "What a bastard" })).toEqual({ status: "held" });
    expect(totals()).toEqual([0, 0]);
    expect(messages("w_ramesh")).toEqual([]);
    await moderate("publish");
    expect(review()).toMatchObject({ status: "published", heldFor: null });
    expect(totals()).toEqual([1, 1]);
    expect(messages("w_ramesh")).toEqual(["review_received"]);
  });

  it("knows insults from names", () => {
    expect(["Harami aadmi", "वह हरामी है", "so shit!", "bastards"].map(hasInsult)).toEqual([true, true, true, true]);
    expect(["Shital ji ne achha kaam kiya", "बहुत अच्छा काम", "Bad work, late"].some(hasInsult)).toBe(false);
  });

  it("waits for staff from the third one of the same two people", async () => {
    for (const [index, id] of ["b_100", "b_200", "b_300"].entries()) {
      addBooking(id);
      expect(await rate(5, {}, id)).toEqual({ status: index < 2 ? "published" : "held" });
    }
    expect(totals()).toEqual([2, 5]);
  });

  it("uses the shared rules", () => expect(rules).toEqual(REVIEW_RULES));
});

describe("the worker's answer", () => {
  it("is possible once and ends the time for corrections", async () => {
    await rate(3);
    expect(await refusal(reply("w_other"))).toBe("not-found");
    expect(await refusal(reply("w_ramesh", "You bastard"))).toBe("invalid-input text");
    await reply();
    expect(review()).toMatchObject({ reply: { text: "Thank you.", at: now } });
    expect(messages("c_anita")).toEqual(["review_answered"]);
    expect(await refusal(reply())).toBe("not-allowed-now reply");
    expect(await refusal(rate(1))).toBe("not-allowed-now editableUntil");
    expect(totals()).toEqual([1, 3]);
  });

  it("is refused for a review that is not public", async () => {
    await rate(1, { comment: "bastard" });
    expect(await refusal(reply())).toBe("not-found");
  });

  it("cannot be written again after staff removed it", async () => {
    await rate(3);
    await reply();
    await moderate("remove_reply");
    expect(review()).toMatchObject({ reply: null, status: "published" });
    expect(messages("w_ramesh")).toContain("reply_removed");
    expect(await refusal(reply())).toBe("not-allowed-now reply");
  });
});

describe("staff", () => {
  it("remove a review with a reason, and its effect", async () => {
    await rate(1);
    await moderate("remove");
    expect(review()).toMatchObject({ status: "removed", removeReason: "abusive" });
    expect(totals()).toEqual([0, 0]);
    expect(messages("c_anita")).toEqual(["review_removed"]);
    expect(store.in("audit_logs")).toEqual([
      expect.objectContaining({ action: "review.remove", targetId: ID, reason: "abusive: Insults in the comment" }),
    ]);
    // The author cannot simply write it again.
    expect(await refusal(rate(1))).toBe("not-allowed-now editableUntil");
    expect(await refusal(moderate("remove"))).toBe("not-allowed-now status");
    await moderate("publish");
    expect(totals()).toEqual([1, 1]);
  });

  it("need the permission and the town", async () => {
    await rate(1);
    expect(await refusal(moderate("remove", "c_anita"))).not.toBe("none");
    expect(await refusal(moderate("remove", "s_away"))).toBe("permission-denied zoneId");
    expect(await refusal(moderate("remove_reply"))).toBe("not-allowed-now reply");
    expect(await refusal(moderate("publish"))).toBe("not-allowed-now status");
    expect(totals()).toEqual([1, 1]);
  });
});
