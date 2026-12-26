import { readFileSync } from "node:fs";
import { join } from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import bookingRules from "@shared/contracts/booking_rules.json";
import enquiryRules from "@shared/contracts/enquiry_rules.json";
import rules from "@shared/contracts/operation_rules.json";
import { NoticeProvider } from "@/components/notice";
import { BlockDialog } from "@/features/customers/block_dialog";
import { CallDialog, DecideDialog } from "@/features/jobs/dialogs";
import { byWaiting, frequentPairs, needsCall, type Booking, type Enquiry } from "@/features/jobs/job";
import { NewsForm } from "@/features/news/news_screen";
import { STAT_FIELDS, sumUp, type DayStats } from "@/features/statistics/api";
import { en } from "@/text/en";

const callBackend = vi.hoisted(() => vi.fn());
const session = vi.hoisted(() => ({ role: "moderator" }));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", displayName: "Me", role: session.role, zoneIds: [] }),
}));
vi.mock("@/features/workers/names", () => ({
  useNames: () => ({ zones: [{ id: "zone", name: { en: "Padrauna" } }] }),
}));
vi.mock("@/features/jobs/api", async (original) => ({
  ...(await original<object>()),
  usePhones: () => ({ data: { customer: "+919800000001", worker: "+919800000002" }, error: null }),
}));

const show = (content: ReactNode) =>
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>{content}</NoticeProvider>
    </QueryClientProvider>,
  );
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", { name });
const sample = (name: string) =>
  JSON.parse(
    readFileSync(join(import.meta.dirname, `../../../packages/contracts/samples/${name}_request.json`), "utf8"),
  ).payload;
const job = { id: "e_sample", customerId: "c", customerName: "Anita", workerId: "w", workerName: "Ramesh" } as Booking;

beforeEach(() => {
  vi.resetAllMocks();
  session.role = "moderator";
});

describe("lists", () => {
  it("ask for a call after 30 minutes, once", () => {
    const now = Date.now();
    const sent = (minutes: number) => new Date(now - minutes * 60_000);
    expect(needsCall({ createdAt: sent(29), followedUpAt: null }, now)).toBe(false);
    expect(needsCall({ createdAt: sent(30), followedUpAt: null }, now)).toBe(true);
    expect(needsCall({ createdAt: sent(90), followedUpAt: sent(5) }, now)).toBe(false);
    const enquiry = (id: string, isUrgent: boolean, minutes: number) =>
      ({ id, isUrgent, createdAt: sent(minutes) }) as Enquiry;
    const sorted = [enquiry("new", false, 1), enquiry("old", false, 9), enquiry("urgent", true, 2)].sort(byWaiting);
    expect(sorted.map(({ id }) => id)).toEqual(["urgent", "old", "new"]);
  });

  it("find the same two people", () => {
    const work = (id: string, customerId: string) => ({ ...job, id, customerId });
    const pairs = frequentPairs([work("1", "a"), work("2", "b"), work("3", "a"), work("4", "a"), work("5", "b")]);
    expect(pairs.map(({ first, count }) => [first.id, count])).toEqual([["1", 3]]);
  });

  it("add up the days, but not the visible workers", () => {
    const day = (listedWorkers: number | null, enquiries: number) =>
      ({ ...Object.fromEntries(STAT_FIELDS.map((field) => [field, 0])), listedWorkers, enquiries }) as DayStats;
    expect(sumUp([day(null, 2), day(12, 3), day(9, 1)])).toMatchObject({ listedWorkers: 12, enquiries: 6 });
  });
});

describe("dialogs", () => {
  it("show both numbers and save the note of a call", async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();
    show(<CallDialog job={job} onClose={onClose} />);
    expect(screen.getByText("+91 98000 00002")).toBeTruthy();
    await user.type(screen.getByLabelText(en.jobs.callNote), "Worker answers in the evening");
    await user.click(button(en.jobs.callSave));
    await waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(callBackend).toHaveBeenCalledWith("noteFollowUp", sample("note_follow_up"));
  });

  it("decide about a complaint only with a result and a note", async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();
    show(<DecideDialog job={job} onClose={onClose} />);
    await user.type(screen.getByLabelText(en.jobs.decideNote), "Both agree now");
    expect(button(en.jobs.decide).disabled).toBe(true);
    await user.selectOptions(screen.getByLabelText(en.jobs.outcome), "completed");
    await user.click(button(en.jobs.decide));
    await waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(callBackend).toHaveBeenCalledWith("resolveBookingDispute", sample("resolve_dispute"));
  });

  it("offer a moderator at most 7 days", async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();
    show(<BlockDialog uid="c_anita" onClose={onClose} />);
    const lengths = screen.getByLabelText<HTMLSelectElement>(en.customers.length);
    expect([...lengths.options].map(({ value }) => value)).toEqual(["1", "3", "7"]);
    await user.selectOptions(screen.getByLabelText(en.customers.reason), "false_enquiries");
    await user.type(screen.getByLabelText(en.customers.evidence), "Five false enquiries");
    await user.click(button(en.customers.block));
    await waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(callBackend).toHaveBeenCalledWith("setUserAccountStatus", sample("block_customer"));
  });
});

it("sends news only when it is written in both languages", async () => {
  const user = userEvent.setup();
  const { title, body, reason } = sample("send_broadcast");
  show(<NewsForm />);
  await user.type(screen.getByLabelText(en.news.titleEn), title.en);
  await user.type(screen.getByLabelText(en.news.bodyEn), body.en);
  await user.type(screen.getByLabelText(en.news.bodyHi), body.hi);
  await user.type(screen.getByLabelText(en.news.titleHi), "New workers");
  expect(button(en.news.send).disabled).toBe(true);
  await user.clear(screen.getByLabelText(en.news.titleHi));
  await user.type(screen.getByLabelText(en.news.titleHi), title.hi);
  await user.click(screen.getByLabelText("Padrauna"));
  await user.click(button(en.news.send));
  await user.type(screen.getByLabelText(en.reasonLabel), reason);
  await user.click(screen.getAllByRole("button", { name: en.news.send }).at(-1)!);
  await waitFor(() => expect(callBackend).toHaveBeenCalledWith("sendBroadcast", sample("send_broadcast")));
});

it("has words for every reason and result", () => {
  for (const code of rules.blockReasons) expect(en.customers.reasons[code]).toBeTruthy();
  for (const code of rules.disputeOutcomes) expect(en.jobs.outcomes[code]).toBeTruthy();
  for (const code of bookingRules.disputeReasons) expect(en.jobs.disputeReasons[code]).toBeTruthy();
  for (const code of [
    ...enquiryRules.declineReasons,
    ...enquiryRules.cancelReasons,
    ...bookingRules.customerCancelReasons,
    ...bookingRules.workerCancelReasons,
  ]) {
    expect(en.jobs.reasons[code]).toBeTruthy();
  }
});
