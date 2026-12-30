import { readFileSync } from "node:fs";
import { join } from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, expect, it, vi } from "vitest";
import cases from "@shared/contracts/plan_rights.json";
import { NoticeProvider } from "@/components/notice";
import { planState, sortPlans, type Entitlement, type Plan } from "@/features/plans/plan";
import { PlansScreen } from "@/features/plans/plans_screen";
import { GiveDialog } from "@/features/plans/worker_plan";
import { en } from "@/text/en";

const callBackend = vi.hoisted(() => vi.fn());
const data = vi.hoisted(() => ({ role: "super_admin", isOn: false, plans: [] as unknown[] }));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", displayName: "Me", role: data.role, zoneIds: [] }),
}));
vi.mock("@/features/plans/api", async (original) => ({
  ...(await original<object>()),
  usePlans: () => ({ data: data.plans, error: null }),
  usePlanSwitch: () => ({ data: { isOn: data.isOn, startedAt: null, trialUntil: null, freeLimits: null } }),
}));

const text = en.plans;
const show = (content: ReactNode) =>
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>{content}</NoticeProvider>
    </QueryClientProvider>,
  );
const sample = (name: string) =>
  JSON.parse(readFileSync(join(import.meta.dirname, `../../../packages/contracts/samples/${name}_request.json`), "utf8")).payload;
const plan = (id: string, changes: Partial<Plan> = {}): Plan => {
  const { tier, durationDays, pricePaise, name, limits } = sample("save_plan");
  return { id, tier, durationDays, pricePaise, name, limits, status: "active", sortOrder: 130, ...changes };
};
const dialog = () => within(screen.getByRole("dialog"));

beforeEach(() => {
  vi.resetAllMocks();
  Object.assign(data, { role: "super_admin", isOn: false, plans: [] });
});

it.each(cases)("names the state like the backend: $name", (example) => {
  const time = (value: string | null | undefined) => (value ? new Date(value) : null);
  const { plans, entitlement } = example;
  const { state, until } = planState(
    { isOn: plans?.isOn === true, startedAt: time(plans?.startedAt), trialUntil: time(plans?.trialUntil), freeLimits: null },
    { createdAt: time(example.workerCreatedAt) },
    entitlement
      ? ({ ...entitlement, validUntil: time(entitlement.validUntil), graceUntil: time(entitlement.graceUntil) } as Entitlement)
      : null,
    new Date(example.now),
  );
  expect([state, until]).toEqual([example.expected.state, time(example.expected.until)]);
});

it("sorts by plan, state and version", () => {
  const sorted = sortPlans([
    plan("starter_30_v1", { status: "retired" }),
    plan("starter_30_v10", { status: "draft" }),
    plan("professional_30_v1", { sortOrder: 230 }),
    plan("starter_30_v9"),
    plan("starter_30_v2", { status: "retired" }),
  ]);
  expect(sorted.map(({ id }) => id)).toEqual([
    "starter_30_v9",
    "starter_30_v10",
    "starter_30_v2",
    "starter_30_v1",
    "professional_30_v1",
  ]);
});

it("creates a plan version", async () => {
  const user = userEvent.setup();
  const wanted = sample("save_plan");
  show(<PlansScreen />);
  await user.click(screen.getByRole("button", { name: text.add }));
  const fill = async (label: string, value: string) => {
    const field = dialog().getByLabelText(label);
    await user.clear(field);
    await user.type(field, value);
  };
  await fill(text.nameEn, wanted.name.en);
  await fill(text.nameHi, wanted.name.hi);
  await fill(text.priceRupees, "99");
  await fill(text.services, "31");
  await fill(text.portfolio, "8");
  await fill(text.radius, "10");
  await fill(text.rankBoost, "4");
  await user.selectOptions(dialog().getByLabelText(text.analytics), "summary");
  await fill(en.reasonLabel, wanted.reason);
  const save = dialog().getByRole<HTMLButtonElement>("button", { name: en.save });
  expect(save.disabled).toBe(true);
  await fill(text.services, "2");
  await user.click(save);
  await waitFor(() => expect(callBackend).toHaveBeenCalledWith("upsertPlan", wanted));
});

it("switches plans on only after a warning, a trial and a reason", async () => {
  const user = userEvent.setup();
  const wanted = sample("switch_plans");
  show(<PlansScreen />);
  await user.click(screen.getByRole("button", { name: text.turnOn }));
  expect(dialog().getByText(text.gate)).toBeTruthy();
  const days = dialog().getByLabelText(text.trialDays);
  await user.clear(days);
  await user.type(days, "181");
  await user.type(dialog().getByLabelText(en.reasonLabel), wanted.reason);
  const turnOn = dialog().getByRole<HTMLButtonElement>("button", { name: text.turnOn });
  expect(turnOn.disabled).toBe(true);
  await user.clear(days);
  await user.type(days, "30");
  await user.click(turnOn);
  await waitFor(() => expect(callBackend).toHaveBeenCalledWith("switchPlans", wanted));
});

it("offers a change only for drafts, and nothing to an admin", async () => {
  data.plans = [
    plan("free_0_v1", { tier: "free" }),
    plan("starter_30_v1"),
    plan("starter_30_v2", { status: "draft" }),
    plan("starter_30_v0", { status: "retired" }),
  ];
  const { unmount } = show(<PlansScreen />);
  expect(screen.getAllByRole("button", { name: text.edit })).toHaveLength(1);
  expect(screen.getAllByRole("button", { name: text.activate })).toHaveLength(1);
  expect(screen.getAllByRole("button", { name: text.retire })).toHaveLength(1);
  unmount();
  data.role = "admin";
  show(<PlansScreen />);
  expect(screen.queryAllByRole("button")).toHaveLength(0);
  expect(screen.getByText(text.onlySuper)).toBeTruthy();
});

it("gives a plan that is on sale", async () => {
  const user = userEvent.setup();
  const wanted = sample("grant_plan");
  data.plans = [plan("professional_30_v1", { tier: "professional" }), plan("starter_30_v2", { status: "draft" }), plan("free_0_v1", { tier: "free" })];
  const onClose = vi.fn();
  show(<GiveDialog uid="w_ramesh" onClose={onClose} />);
  const choice = screen.getByLabelText<HTMLSelectElement>(text.worker.choose);
  expect([...choice.options].map(({ value }) => value)).toEqual(["", "professional_30_v1"]);
  await user.selectOptions(choice, "professional_30_v1");
  await user.type(screen.getByLabelText(en.reasonLabel), wanted.reason);
  await user.click(screen.getByRole("button", { name: text.worker.give }));
  await waitFor(() => expect(onClose).toHaveBeenCalled());
  expect(callBackend).toHaveBeenCalledWith("grantPlan", wanted);
});
