import { createHash } from "node:crypto";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import linkSample from "@shared/contracts/samples/issue_pay_link_request.json";
import { NoticeProvider } from "@/components/notice";
import { PayLinkDialog } from "@/features/payments/pay_link";
import { RefundForm } from "@/features/payments/refund_form";
import { isEarly, limitFor, returnable, toPaise } from "@/features/payments/refund";
import refundSample from "@shared/contracts/samples/refund_payment_request.json";
import { isMissing, newLinkToken, type Payment, type Run } from "@/features/payments/payment";
import { PaymentDialog } from "@/features/payments/payments_screen";
import { AppError } from "@/lib/backend";
import { en } from "@/text/en";

const callBackend = vi.hoisted(() => vi.fn());
const me = vi.hoisted(() => ({ role: "admin" }));
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));
vi.mock("@/features/staff_auth/session", () => ({
  useStaff: () => ({ uid: "me", displayName: "Me", role: me.role, zoneIds: [] }),
}));
vi.mock("@/features/plans/api", async (original) => ({
  ...(await original<object>()),
  usePlans: () => ({
    data: [
      { id: "starter_30_v1", tier: "starter", durationDays: 30, pricePaise: 9900, status: "active" },
      { id: "starter_30_v2", tier: "starter", durationDays: 30, pricePaise: 12900, status: "draft" },
      { id: "free_0_v1", tier: "free", durationDays: 0, pricePaise: 0, status: "active" },
    ],
  }),
}));

vi.mock("@/features/payments/api", async (original) => ({
  ...(await original<object>()),
  useRefunds: () => ({ data: [], error: null }),
}));

const text = en.payments;
const show = (content: ReactNode) =>
  render(
    <QueryClientProvider client={new QueryClient()}>
      <NoticeProvider>{content}</NoticeProvider>
    </QueryClientProvider>,
  );
const press = (name: string) => userEvent.click(screen.getByRole("button", { name }));
const payment: Payment = {
  id: "paymentOne", workerId: "w_ramesh", workerName: "Ramesh Kumar", planId: "starter_30_v1", tier: "starter",
  durationDays: 30, amountPaise: 9900, status: "created", needsReview: false, reviewReason: null, receiptNumber: null,
  method: null, razorpayOrderId: "order_1", razorpayPaymentId: null, duplicatePaymentIds: [], isByLink: false,
  capturedPaise: 9900, refunds: {}, refundedPaise: 0, refundStatus: null, dispute: null,
  createdAt: null, fulfilledAt: null,
};

beforeEach(() => {
  vi.resetAllMocks();
  me.role = "admin";
});

it("makes a new secret for every link and sends only its fingerprint", async () => {
  const [one, two] = [await newLinkToken(), await newLinkToken()];
  expect(one.token).toMatch(/^[A-Za-z0-9_-]{43}$/);
  expect(one.token).not.toBe(two.token);
  expect(one.tokenHash).toBe(createHash("sha256").update(one.token).digest("hex"));
});

it("creates a pay link for a plan on sale, shows it and stops it", async () => {
  callBackend.mockResolvedValue({ expiresAt: "2027-05-02T06:30:00.000Z" });
  const onClose = vi.fn();
  show(<PayLinkDialog uid="w_ramesh" name="Ramesh Kumar" onClose={onClose} />);
  expect(screen.getAllByRole("option")).toHaveLength(2);
  await userEvent.selectOptions(screen.getByRole("combobox"), "starter_30_v1");
  await press(text.link.create);
  const address = await screen.findByText(/\/pay#/);
  const token = address.textContent!.split("#")[1]!;
  const [name, payload] = callBackend.mock.calls[0]!;
  expect(name).toBe("issuePayLink");
  expect(Object.keys(payload).sort()).toEqual(Object.keys(linkSample.payload).sort());
  expect(JSON.stringify(callBackend.mock.calls)).not.toContain(token);
  await press(text.link.stop);
  expect(callBackend).toHaveBeenLastCalledWith("issuePayLink", { action: "revoke", linkId: payload.tokenHash });
  expect(onClose).toHaveBeenCalled();
});

it("asks Razorpay again and explains the answer", async () => {
  callBackend.mockResolvedValueOnce({ state: "paid" });
  show(<PaymentDialog payment={payment} onClose={vi.fn()} />);
  await press(text.ask);
  expect(callBackend).toHaveBeenCalledWith("checkPayment", { paymentId: "paymentOne" });
  expect(await screen.findByText(text.answers["paid"]!)).toBeTruthy();
  callBackend.mockRejectedValueOnce(new AppError("not-allowed-now", ["razorpayKeys"]));
  await press(text.ask);
  expect((await screen.findByRole("alert")).textContent).toContain("razorpay_test_keys.sh");
});

it("explains what somebody must check", () => {
  show(
    <PaymentDialog
      payment={{ ...payment, status: "captured", needsReview: true, reviewReason: "paid_twice", duplicatePaymentIds: ["pay_2"] }}
      onClose={vi.fn()}
    />,
  );
  expect(screen.getByText(/paid this order twice/)).toBeTruthy();
  expect(screen.getByText("pay_2")).toBeTruthy();
});

const paid: Payment = {
  ...payment, status: "captured", razorpayPaymentId: "pay_1", fulfilledAt: new Date(), receiptNumber: "KM/2027-28/000001",
};
const button = (name: RegExp) => screen.getByRole<HTMLButtonElement>("button", { name });

describe("refunds", () => {
  it("returns everything and ends the plan, unless somebody chooses otherwise", async () => {
    callBackend.mockResolvedValue({ status: "pending", failure: null });
    const onClose = vi.fn();
    show(<RefundForm payment={paid} onClose={onClose} />);
    await userEvent.type(screen.getByLabelText(en.reasonLabel), "Asked early");
    await userEvent.click(button(/Return ₹99/));
    const [name, payload] = callBackend.mock.calls[0]!;
    expect(name).toBe("refundPayment");
    expect(Object.keys(payload).sort()).toEqual(Object.keys(refundSample.payload).sort());
    expect(payload).toMatchObject({ amountPaise: 9900, endPlan: true, reasonCode: "change_of_mind", razorpayPaymentId: "pay_1" });
    expect(onClose).toHaveBeenCalled();
  });

  it("a part keeps the plan, and too much cannot be sent", async () => {
    show(<RefundForm payment={paid} onClose={vi.fn()} />);
    await userEvent.type(screen.getByLabelText(en.reasonLabel), "Goodwill");
    const amount = screen.getByLabelText(text.refund.amount);
    await userEvent.clear(amount);
    await userEvent.type(amount, "49.50");
    expect(screen.getByRole<HTMLInputElement>("checkbox").checked).toBe(false);
    expect(button(/Return ₹49.5/).disabled).toBe(false);
    await userEvent.clear(amount);
    await userEvent.type(amount, "100");
    expect(screen.getByText(text.refund.wrongAmount)).toBeTruthy();
    expect(button(/^Refund$/).disabled).toBe(true);
  });

  it("starts with the second payment and never offers to end the plan for it", () => {
    show(<RefundForm payment={{ ...paid, duplicatePaymentIds: ["pay_2"] }} onClose={vi.fn()} />);
    expect(screen.getAllByRole<HTMLSelectElement>("combobox").map(({ value }) => value)).toEqual(["pay_2", "duplicate"]);
    expect(screen.queryByRole("checkbox")).toBeNull();
  });

  it("explains the limit of an admin", async () => {
    const large = { ...paid, amountPaise: 79900, capturedPaise: 79900 };
    show(<RefundForm payment={large} onClose={vi.fn()} />);
    expect(screen.getByText(text.refund.limit("₹500"))).toBeTruthy();
    expect(limitFor("super_admin", large)).toBe(Infinity);
    expect(limitFor("admin", { ...large, refunds: { pay_1: 30000 } })).toBe(20000);
  });

  it("knows amounts, what is left and the 48 hours", () => {
    expect(["99", "49.5", "49.50", " 1 ", "1.234", "-5", "abc", ""].map(toPaise)).toEqual([9900, 4950, 4950, 100, null, null, null, null]);
    expect(returnable({ ...paid, refunds: { pay_1: 9900 } })).toEqual([]);
    expect(returnable(payment)).toEqual([]);
    expect(isEarly(new Date(Date.now() - 47 * 3_600_000))).toBe(true);
    expect(isEarly(new Date(Date.now() - 49 * 3_600_000))).toBe(false);
  });

  it("offers no second refund while one is on its way", () => {
    show(<PaymentDialog payment={{ ...paid, refundStatus: "pending" }} onClose={vi.fn()} />);
    expect(screen.queryByRole("button", { name: text.refund.title })).toBeNull();
  });
});

it("closes a case with a reason", async () => {
  callBackend.mockResolvedValue({});
  show(<PaymentDialog payment={{ ...paid, needsReview: true, reviewReason: "refund_elsewhere" }} onClose={vi.fn()} />);
  await press(text.closeReview);
  await userEvent.type(screen.getByLabelText(en.reasonLabel), "Plan is right");
  await press(text.closeReview);
  expect(callBackend).toHaveBeenCalledWith("closePaymentReview", { paymentId: "paymentOne", reason: "Plan is right" });
});

it("notices when the nightly check did not run", () => {
  const run = (hours: number) => ({ finishedAt: new Date(Date.now() - hours * 3_600_000) }) as Run;
  expect([[], [run(40)], [run(40), run(20)]].map((runs) => isMissing(runs))).toEqual([true, true, false]);
});
