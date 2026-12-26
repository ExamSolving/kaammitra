import { readFileSync } from "node:fs";
import { join } from "node:path";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, expect, it, vi } from "vitest";
import reportRules from "@shared/contracts/report_rules.json";
import supportRules from "@shared/contracts/support_rules.json";
import { NoticeProvider } from "@/components/notice";
import { DeleteAccountForm, explain } from "@/features/public/delete_account";
import { publicText } from "@/features/public/text";
import { CloseDialog } from "@/features/reports/close_dialog";
import { byUrgency, type Report } from "@/features/reports/report";
import { isOverdue } from "@/features/support/api";
import { Answer } from "@/features/support/ticket_detail";
import { AppError } from "@/lib/backend";
import { en } from "@/text/en";

const callBackend = vi.hoisted(() => vi.fn());
const site = vi.hoisted(() => ({ sendCode: vi.fn(), requestDeletion: vi.fn() }));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));
vi.mock("@/lib/firebase", () => ({ isEmulator: true, missingSettings: [] }));
vi.mock("@/lib/public_firebase", () => site);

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

beforeEach(() => vi.resetAllMocks());

it("puts danger first, then the oldest", () => {
  const report = (id: string, isUrgent: boolean, day: number) =>
    ({ id, isUrgent, createdAt: new Date(2027, 0, day) }) as Report;
  const sorted = [report("new", false, 9), report("old", false, 1), report("danger", true, 8)].sort(byUrgency);
  expect(sorted.map(({ id }) => id)).toEqual(["danger", "old", "new"]);
});

it("closes a report only with a result and a note", async () => {
  const user = userEvent.setup();
  const onClose = vi.fn();
  show(<CloseDialog reportId="r_sample" onClose={onClose} />);
  await user.type(screen.getByLabelText(en.reports.note), "Called the worker");
  expect(button(en.reports.close).disabled).toBe(true);
  await user.selectOptions(screen.getByLabelText(en.reports.outcome), "warned");
  await user.click(button(en.reports.close));
  await waitFor(() => expect(onClose).toHaveBeenCalled());
  expect(callBackend).toHaveBeenCalledWith("resolveReport", sample("close_report"));
});

it("keeps the words of an answer after an error", async () => {
  const user = userEvent.setup();
  show(<Answer ticketId="t_sample" />);
  const box = screen.getByLabelText<HTMLTextAreaElement>(en.support.answer);
  await user.type(box, "Please open the app again.");
  callBackend.mockRejectedValueOnce(new AppError("offline"));
  await user.click(button(en.support.actions.reply));
  await screen.findByRole("alert");
  expect(box.value).toBe("Please open the app again.");
  await user.click(button(en.support.actions.reply));
  await waitFor(() => expect(box.value).toBe(""));
  expect(callBackend).toHaveBeenLastCalledWith("answerSupportTicket", sample("answer_support_ticket"));
});

it("knows what is late", () => {
  const dueAt = new Date(1000);
  expect(isOverdue({ status: "open", dueAt }, 2000)).toBe(true);
  expect(isOverdue({ status: "waiting_user", dueAt }, 2000)).toBe(false);
  expect(isOverdue({ status: "open", dueAt }, 500)).toBe(false);
});

it("has words for every reason, result and subject", () => {
  for (const code of Object.values(reportRules.reasons).flat()) expect(en.reports.reasons[code]).toBeTruthy();
  for (const code of reportRules.outcomes) expect(en.reports.outcomes[code]).toBeTruthy();
  for (const code of supportRules.categories) expect(en.support.categories[code]).toBeTruthy();
});

it("deletes an account on the website only with a code", async () => {
  const user = userEvent.setup();
  show(<DeleteAccountForm />);
  const phone = screen.getByLabelText(publicText.phone);
  await user.type(phone, "12345");
  await user.click(button(publicText.sendCode));
  expect(screen.getByText(publicText.phoneError)).toBeTruthy();
  expect(site.sendCode).not.toHaveBeenCalled();

  await user.clear(phone);
  await user.type(phone, "98000 00001");
  const confirmation = {};
  site.sendCode.mockResolvedValue(confirmation);
  await user.click(button(publicText.sendCode));
  await user.type(await screen.findByLabelText(publicText.code), "123456");
  site.requestDeletion.mockRejectedValueOnce(new AppError("profile-required"));
  await user.click(button(publicText.confirm));
  await screen.findByText(publicText.errors.noAccount);
  site.requestDeletion.mockResolvedValueOnce(undefined);
  await user.click(button(publicText.confirm));
  await screen.findByText(publicText.done.en);
  expect(site.sendCode).toHaveBeenCalledWith("+919800000001", "check");
  expect(site.requestDeletion).toHaveBeenLastCalledWith(confirmation, "123456");
});

it("explains a wrong code", () => {
  expect(explain({ code: "auth/invalid-verification-code" })).toBe(publicText.errors.code);
  expect(explain(new Error("?"))).toBe(publicText.errors.other);
});
