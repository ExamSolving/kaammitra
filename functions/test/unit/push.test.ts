import { beforeEach, describe, expect, it, vi } from "vitest";
import { jobText, PERSONAL_TYPES } from "../../src/core/job_texts.js";
import { NOTIFICATION_TEXTS } from "../../src/core/notification_texts.js";
import { notificationDocument } from "../../src/core/notifications.js";
import { deliverPush, type PushSender } from "../../src/core/push.js";
import { rankScore } from "../../src/workers/worker_listing.js";
import { newWorker } from "../../src/workers/worker_record.js";
import { FakeFirestore } from "../helpers/fake_firestore.js";

const NOW = new Date("2027-01-15T06:30:00.000Z");
const DAY = 24 * 60 * 60 * 1000;
const daysAgo = (days: number) => new Date(NOW.getTime() - days * DAY);
const sender = { send: vi.fn<PushSender["send"]>() };
const wait = vi.fn(async () => undefined);
let store: FakeFirestore;

const saved = (changes: object = {}) => ({
  ...notificationDocument(
    { uid: "u1", type: "worker_approved", target: { kind: "worker", id: "u1" }, state: "s1" },
    NOW,
  ),
  ...changes,
});
const deliver = (changes: object = {}) =>
  deliverPush(store.asFirestore(), sender, "u1", "worker_approved_u1_s1", saved(changes), NOW, wait);
const device = (id: string, token: string, days = 0) =>
  store.docs.set(`users/u1/devices/${id}`, { token, lastSeenAt: daysAgo(days) });
const devices = () => [...store.docs.keys()].filter((path) => path.includes("/devices/"));

beforeEach(() => {
  vi.resetAllMocks();
  sender.send.mockImplementation(async (messages) => messages.map(() => "sent" as const));
  store = new FakeFirestore();
  store.docs.set("users/u1", { language: "hi", marketingOptIn: false });
});

describe("messages", () => {
  it.each(Object.entries(NOTIFICATION_TEXTS))("%s fits a phone in both languages", (_, { en, hi }) => {
    for (const { title, body } of [en, hi]) {
      expect(title.length).toBeLessThanOrEqual(45);
      expect(body.length).toBeLessThanOrEqual(110);
      expect(title + body).not.toMatch(/[0-9@{}]/);
    }
    expect(hi.title).toMatch(/\p{Script=Devanagari}/u);
  });

  const about = {
    person: "Maheshwari Prasad Tripathi Shastri",
    service: { en: "AC & appliance repair", hi: "एसी और मशीन रिपेयर" },
    date: "2026-12-31",
    slot: "morning",
  };

  it.each(PERSONAL_TYPES)("%s with names fits a phone in both languages", (type) => {
    const { en, hi } = jobText(type, about) ?? NOTIFICATION_TEXTS[type];
    for (const { title, body } of [en, hi]) {
      expect(title.length).toBeLessThanOrEqual(65);
      expect(body.length).toBeLessThanOrEqual(130);
      expect(title + body).not.toMatch(/undefined|null|NaN|Tripathi Shastri/);
    }
    expect(hi.title).toMatch(/\p{Script=Devanagari}/u);
  });

  it("name the person, the service and the time", () => {
    const text = jobText("enquiry_received", { ...about, person: "Anita" });
    expect(text?.en).toEqual({
      title: "New job: AC & appliance repair",
      body: "Anita, 31 Dec, morning. Open it and answer soon.",
    });
    expect(text?.hi.body).toBe("Anita, 31 दिसंबर, सुबह। खोलकर जल्दी जवाब दें।");
  });

  it("use the general text when something is missing", () => {
    for (const change of [{ person: " " }, { service: { en: "", hi: "" } }, { date: "" }]) {
      expect(jobText("enquiry_received", { ...about, ...change })).toBeNull();
    }
    expect(jobText("worker_approved", about)).toBeNull();
  });

  it("are saved with their text, unread, for 90 days", () => {
    expect(saved()).toMatchObject({
      title: { en: "Your profile is approved" },
      readAt: null,
      expireAt: new Date(NOW.getTime() + 90 * DAY),
    });
  });
});

describe("deliverPush", () => {
  it("sends in the person's language to every phone, and only says what to open", async () => {
    device("a", "token-a");
    device("b", "token-b", 3);
    expect(await deliver()).toEqual(["sent", "sent"]);
    expect(sender.send).toHaveBeenCalledWith([
      expect.objectContaining({
        token: "token-a",
        title: "आपकी प्रोफ़ाइल मंज़ूर हो गई",
        data: { notificationId: "worker_approved_u1_s1", kind: "worker", id: "u1" },
        channel: "updates",
      }),
      expect.objectContaining({ token: "token-b" }),
    ]);
  });

  it("forgets removed apps and phones that were not used for 60 days", async () => {
    device("a", "token-a");
    device("b", "token-b", 1);
    device("c", "token-c", 61);
    sender.send.mockImplementation(async (messages) =>
      messages.map(({ token }) => (token === "token-a" ? "gone" : "failed")),
    );
    await deliver();
    expect(sender.send.mock.calls[0]?.[0]).toHaveLength(2);
    // A failure can be temporary, so that phone stays.
    expect(devices()).toEqual(["users/u1/devices/b"]);
  });

  it("tries again when Google is busy, and only for the phones that got nothing", async () => {
    device("a", "token-a");
    device("b", "token-b", 1);
    sender.send
      .mockResolvedValueOnce(["sent", "failed"])
      .mockRejectedValueOnce(new Error("network"))
      .mockResolvedValueOnce(["sent"]);
    expect(await deliver()).toEqual(["sent", "sent"]);
    expect(sender.send.mock.calls.map(([messages]) => messages.map(({ token }) => token))).toEqual([
      ["token-a", "token-b"],
      ["token-b"],
      ["token-b"],
    ]);
  });

  it("gives up after three tries and keeps the phone", async () => {
    device("a", "token-a");
    sender.send.mockRejectedValue(new Error("network"));
    expect(await deliver()).toEqual(["failed"]);
    expect(sender.send).toHaveBeenCalledTimes(3);
    expect(devices()).toHaveLength(1);
  });

  it.each([
    ["received_enquiry", "transactional", "jobs"],
    ["sent_enquiry", "transactional", "jobs"],
    ["own_plan", "transactional", "updates"],
    ["news", "marketing", "news"],
  ])("sends %s (%s) to the channel %s", async (kind, category, channel) => {
    store.docs.set("users/u1", { language: "en", marketingOptIn: true });
    device("a", "token-a");
    await deliver({ target: { kind, id: "x" }, category });
    expect(sender.send.mock.calls[0]?.[0][0]).toMatchObject({ channel });
  });

  it("does nothing without a phone, an account or a text", async () => {
    expect(await deliver()).toEqual([]);
    device("a", "token-a");
    await deliver({ title: undefined });
    store.docs.delete("users/u1");
    await deliver();
    expect(sender.send).not.toHaveBeenCalled();
  });

  it("sends offers only to people who want them", async () => {
    device("a", "token-a");
    await deliver({ category: "marketing" });
    expect(sender.send).not.toHaveBeenCalled();
    store.docs.set("users/u1", { language: "en", marketingOptIn: true });
    await deliver({ category: "marketing" });
    expect(sender.send).toHaveBeenCalledOnce();
  });
});

it("counts opening the app as activity in the ranking", () => {
  const idle = { ...newWorker(NOW), updatedAt: daysAgo(90) };
  expect(rankScore(idle, NOW, daysAgo(1))).toBeGreaterThan(rankScore(idle, NOW));
});
