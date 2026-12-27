import { readFileSync } from "node:fs";
import { join } from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { NoticeProvider } from "@/components/notice";
import { DecisionDialog } from "@/features/workers/decision_dialog";
import { draftPayload, EMPTY_DRAFT, type DraftForm } from "@/features/workers/draft";
import {
  ACCOUNT_REASONS,
  isLate,
  looksAfter,
  parseMobile,
  photoUrl,
  possibleDecisions,
  REVIEW_REASONS,
  type Decision,
  type Worker,
} from "@/features/workers/worker";
import { AppError } from "@/lib/backend";
import { errorMessage } from "@/lib/error_message";
import type { Role } from "@/lib/permissions";
import { en } from "@/text/en";

const session = vi.hoisted(() => ({ role: "moderator" as string }));
const callBackend = vi.hoisted(() => vi.fn());
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", role: session.role, zoneIds: [] }),
}));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));

const sample = (name: string) =>
  JSON.parse(readFileSync(join(import.meta.dirname, `../../../packages/contracts/samples/${name}_request.json`), "utf8"))
    .payload;

const worker: Worker = {
  uid: "w_ramesh",
  displayName: "Ramesh Kumar",
  serviceIds: ["plumber"],
  homeAreaId: null,
  verification: "submitted",
  account: "active",
  createdAt: null,
  photoPath: null,
  about: "",
  experienceYears: 12,
  languages: ["hi"],
  visitChargePaise: null,
  startingPricePaise: null,
  radiusKm: 5,
  shownServiceIds: [],
  shownPhotos: 0,
  workingHours: {},
  ratingAvg: 0,
  ratingCount: 0,
  isListed: false,
  reachedAreaIds: [],
  phone: "+919800000002",
  whatsappPhone: null,
  reasonCode: null,
  message: null,
  suspendedUntil: null,
  appeal: null,
  pendingChanges: {},
  seenAt: 1_800_000_000_000,
  check: { decidedAt: null, checkedBy: null, idType: null, method: null, notes: null, isAssisted: false },
  photos: [],
};

const show = (decision: Decision, onClose = vi.fn()) => {
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>
        <DecisionDialog decision={decision} worker={worker} onClose={onClose} />
      </NoticeProvider>
    </QueryClientProvider>,
  );
  return onClose;
};
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", { name });

beforeEach(() => {
  vi.resetAllMocks();
  session.role = "moderator";
});

it.each<[string, Partial<Worker>, Role, Decision[]]>([
  ["a new worker", {}, "moderator", ["approve", "request_changes", "reject", "suspend"]],
  ["an unfinished profile", { verification: "draft" }, "admin", ["suspend"]],
  [
    "a waiting change",
    { verification: "approved", pendingChanges: { displayName: "Ramesh" } },
    "super_admin",
    ["approve_changes", "refuse_changes", "suspend", "ban"],
  ],
  ["a suspension", { account: "suspended" }, "admin", ["reinstate", "suspend"]],
  [
    "an appeal",
    { account: "suspended", appeal: { status: "open", note: "Please" } },
    "moderator",
    ["reinstate", "refuse_appeal", "suspend"],
  ],
  ["a ban, for others", { account: "banned" }, "admin", []],
  ["a ban, for Super Admins", { account: "banned" }, "super_admin", ["reinstate"]],
])("offers the right decisions for %s", (_, changes, role, expected) => {
  expect(possibleDecisions({ ...worker, ...changes }, { role })).toEqual(expected);
});

it("has words for every reason", () => {
  expect(Object.keys(en.workers.reviewReasons)).toEqual(REVIEW_REASONS);
  expect(Object.keys(en.workers.accountReasons)).toEqual(ACCOUNT_REASONS);
});

it("explains a refusal instead of only saying no", () => {
  expect(errorMessage(new AppError("not-allowed-now", ["secondPerson"]))).toContain("somebody else must decide");
  expect(errorMessage(new AppError("permission-denied", ["days"]))).toContain("7 days");
  expect(errorMessage(new AppError("permission-denied"))).toBe(en.errors["permission-denied"]);
});

it("reads mobile numbers in every usual spelling", () => {
  for (const text of ["9800000003", "+91 98000 00003", "098000-00003", "९८०००००००३"]) {
    expect(parseMobile(text), text).toBe("+919800000003");
  }
  for (const text of ["98000", "1234567890", "Ramesh", ""]) {
    expect(parseMobile(text), text).toBeNull();
  }
});

it("limits a moderator to the own towns, and knows what waits too long", () => {
  expect(looksAfter({ zoneIds: [] }, null)).toBe(true);
  expect(looksAfter({ zoneIds: ["a"] }, "a")).toBe(true);
  expect(looksAfter({ zoneIds: ["a"] }, "b")).toBe(false);
  expect(looksAfter({ zoneIds: ["a"] }, null)).toBe(false);
  const day = 24 * 60 * 60 * 1000;
  expect(isLate(new Date(0), 3 * day)).toBe(true);
  expect(isLate(new Date(0), day)).toBe(false);
});

it("opens pictures from the project's own storage", () => {
  expect(photoUrl("workers/w1/profile/a.jpg")).toBe(
    "https://firebasestorage.googleapis.com/v0/b/kaammitra-c4b5f.firebasestorage.app/o/workers%2Fw1%2Fprofile%2Fa.jpg?alt=media",
  );
});

describe("a prepared profile", () => {
  const form: DraftForm = {
    ...EMPTY_DRAFT,
    phone: "98000 00003",
    displayName: " सुनील यादव ",
    languages: ["hi", "bho"],
    usesWhatsapp: false,
    serviceIds: ["plumber"],
    years: "8",
    startingPrice: "150",
    homeAreaId: "up_kushinagar_padrauna_padrauna_town",
    hasAgreed: true,
  };

  it("is sent as the backend expects it", () => {
    expect(draftPayload(form)).toEqual(sample("create_assisted_draft"));
  });

  it.each<Partial<DraftForm>>([
    { hasAgreed: false },
    { phone: "12345" },
    { serviceIds: [] },
    { years: "" },
    { startingPrice: "20000" },
    { visitCharge: "1.5" },
    { homeAreaId: "" },
  ])("is not sent with %j", (change) => {
    expect(draftPayload({ ...form, ...change })).toBeNull();
  });
});

describe("DecisionDialog", () => {
  it("approves only after every check, and sends what the backend expects", async () => {
    const user = userEvent.setup();
    const onClose = show("approve");
    for (const check of screen.getAllByRole("checkbox")) {
      expect(button("Approve").disabled).toBe(true);
      await user.click(check);
    }
    expect(button("Approve").disabled).toBe(true);
    await user.selectOptions(screen.getByLabelText("Document seen"), "voter_id");
    await user.click(button("Approve"));
    await waitFor(() => expect(onClose).toHaveBeenCalled());
    expect(callBackend).toHaveBeenCalledWith("reviewWorkerApplication", sample("approve_worker"));
  });

  it("needs a message when the reason is something else", async () => {
    const user = userEvent.setup();
    show("request_changes");
    expect(button("Ask for changes").disabled).toBe(true);
    await user.selectOptions(screen.getByLabelText("Reason"), "other");
    expect(button("Ask for changes").disabled).toBe(true);
    await user.type(screen.getByLabelText("Message to the worker"), "नई फ़ोटो भेजें");
    await user.click(button("Ask for changes"));
    expect(callBackend).toHaveBeenCalledWith("reviewWorkerApplication", {
      action: "request_changes",
      uid: "w_ramesh",
      reasonCode: "other",
      message: "नई फ़ोटो भेजें",
      note: "",
    });
  });

  it("offers moderators short suspensions only", async () => {
    const user = userEvent.setup();
    show("suspend");
    const lengths = screen.getByLabelText<HTMLSelectElement>("How long");
    expect([...lengths.options].map(({ value }) => value)).toEqual(["1", "3", "7"]);
    await user.selectOptions(screen.getByLabelText("Reason"), "no_show");
    await user.type(screen.getByLabelText("What happened"), "Two customers called");
    await user.click(button("Suspend"));
    expect(callBackend).toHaveBeenCalledWith("setWorkerAccountStatus", {
      action: "suspend",
      uid: "w_ramesh",
      reasonCode: "no_show",
      message: "",
      note: "Two customers called",
      days: 3,
    });
  });

  it("lets admins suspend without an end", async () => {
    session.role = "admin";
    const user = userEvent.setup();
    show("suspend");
    await user.selectOptions(screen.getByLabelText("How long"), "");
    await user.selectOptions(screen.getByLabelText("Reason"), "unsafe");
    await user.type(screen.getByLabelText("What happened"), "Threatened a customer");
    await user.click(button("Suspend"));
    expect(callBackend.mock.lastCall?.[1]).toMatchObject({ days: null });
  });
});
