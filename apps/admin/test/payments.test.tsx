import { createHash } from "node:crypto";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, expect, it, vi } from "vitest";
import linkSample from "@shared/contracts/samples/issue_pay_link_request.json";
import { NoticeProvider } from "@/components/notice";
import { PayLinkDialog } from "@/features/payments/pay_link";
import { newLinkToken, type Payment } from "@/features/payments/payment";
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
