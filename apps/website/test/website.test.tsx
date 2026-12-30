import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { cleanup, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import tokens from "../../../design/tokens.json";
import { Frame } from "@/components/frame";
import type { Account, Offer, Plan } from "@/features/account";
import { Plans } from "@/features/home";
import { PayLink } from "@/features/pay_link";
import { ReceiptCard } from "@/features/receipt";
import { PlanList, saving } from "@/features/plan_list";
import { AppError } from "@/lib/backend";
import { formatDate, formatRupees, parseMobile } from "@/lib/format";
import { LanguageProvider, TEXTS } from "@/text/text";
import { policyFor } from "../scripts/add_csp.mjs";

const callBackend = vi.hoisted(() => vi.fn());
const pay = vi.hoisted(() => vi.fn());
vi.mock("@/lib/backend", async (original) => ({ ...(await original<object>()), callBackend }));
vi.mock("@/lib/checkout", () => ({ pay }));

const text = Object.fromEntries(Object.entries(TEXTS).map(([key, { en }]) => [key, en])) as {
  [Key in keyof typeof TEXTS]: (typeof TEXTS)[Key]["en"];
};
const show = (content: ReactNode) => render(<LanguageProvider>{content}</LanguageProvider>);
const press = (name: string) => userEvent.click(screen.getByRole("button", { name }));

const plan = (id: string, pricePaise: number): Plan => {
  const [tier = "", days] = id.split("_");
  return {
    id, tier, pricePaise,
    name: { hi: `${tier} हिन्दी`, en: tier },
    durationDays: Number(days),
    limits: { services: 2, portfolio: 10, radiusKm: 15, rankBoost: 0, featuredDays: 0 },
  };
};
const offer: Offer = {
  isOn: true,
  free: { ...plan("free_0_v1", 0), limits: { services: 1, portfolio: 1, radiusKm: 3, rankBoost: 0, featuredDays: 0 } },
  plans: [plan("starter_30_v1", 9900), plan("starter_90_v1", 26900), plan("professional_30_v1", 19900)],
};
const account: Account = { uid: "w", phone: "+919000020001", name: "Ramesh Kumar", isApproved: true, current: null, next: null, payments: [] };
const order = { paymentId: "paymentOne", orderId: "order_1", keyId: "rzp_test_x", amountPaise: 9900, currency: "INR", expiresAt: "" };
const proof = { razorpayPaymentId: "pay_1", signature: "a".repeat(64) };
const quote = { kind: "new", startsAt: "2027-05-01T06:30:00.000Z", endsAt: "2027-05-31T06:30:00.000Z", creditDays: 0 };
const paid = { state: "paid", receiptNumber: "KM/2027-28/000001", startsAt: "2026-05-01T06:30:00.000Z", validUntil: "2027-05-31T06:30:00.000Z" };
const member = (changes: Partial<Account> = {}) => {
  const onPaid = vi.fn();
  show(<Plans account={{ ...account, ...changes }} offer={{ data: offer, error: null, reload: vi.fn() }} onPaid={onPaid} />);
  return onPaid;
};

beforeEach(() => {
  vi.resetAllMocks();
  localStorage.setItem("km_language", "en");
  window.history.replaceState(null, "", "/");
});

describe("paying with a login", () => {
  it("shows the order first, then sends the proof and shows the result", async () => {
    callBackend.mockResolvedValueOnce(quote).mockResolvedValueOnce(order).mockResolvedValueOnce(paid);
    pay.mockResolvedValue(proof);
    const onPaid = member();
    await userEvent.click(screen.getAllByRole("button", { name: text.choose })[0]!);
    expect(await screen.findByText("Ramesh Kumar")).toBeTruthy();
    expect(screen.getByText("31 May 2027")).toBeTruthy();
    await userEvent.click(await screen.findByRole("button", { name: text.pay("₹99") }));

    expect(await screen.findByText(text.paidTitle)).toBeTruthy();
    expect(screen.getByText("KM/2027-28/000001")).toBeTruthy();
    // A plan, never a price.
    expect(callBackend.mock.calls).toEqual([
      ["previewPurchase", { planId: "starter_30_v1" }],
      ["createPurchaseOrder", { planId: "starter_30_v1" }],
      ["confirmPayment", { action: "confirm", paymentId: "paymentOne", ...proof }],
    ]);
    expect(window.location.search).toBe("?payment=paymentOne");
    await press(text.toPlans);
    expect(onPaid).toHaveBeenCalled();
    expect(window.location.search).toBe("");
  });

  it("never shows a failure after paying when the connection is lost", async () => {
    callBackend.mockResolvedValueOnce(quote).mockResolvedValueOnce(order).mockRejectedValue(new AppError("offline"));
    pay.mockResolvedValue(proof);
    member();
    await userEvent.click(screen.getAllByRole("button", { name: text.choose })[0]!);
    await userEvent.click(await screen.findByRole("button", { name: text.pay("₹99") }));
    expect(await screen.findByText(text.pendingTitle)).toBeTruthy();
    expect(screen.queryByText(text.failedTitle)).toBeNull();
    callBackend.mockResolvedValue(paid);
    await waitFor(() => expect(screen.getByText(text.paidTitle)).toBeTruthy(), { timeout: 6000 });
  }, 10_000);

  it("asks the backend after a closed window", async () => {
    callBackend.mockResolvedValueOnce(quote).mockResolvedValueOnce(order).mockResolvedValueOnce({ ...paid, state: "pending" });
    pay.mockResolvedValue(null);
    member();
    await userEvent.click(screen.getAllByRole("button", { name: text.choose })[0]!);
    await userEvent.click(await screen.findByRole("button", { name: text.pay("₹99") }));
    expect(await screen.findByText(text.closed)).toBeTruthy();
    callBackend.mockResolvedValueOnce({ ...paid, state: "failed" });
    await press(text.check);
    expect(await screen.findByText(text.declined)).toBeTruthy();
    callBackend.mockResolvedValueOnce(paid);
    await press(text.check);
    expect(await screen.findByText(text.paidTitle)).toBeTruthy();
  });

  it("explains a refusal, and a missing key on this computer", async () => {
    callBackend.mockResolvedValueOnce(quote).mockRejectedValueOnce(new AppError("not-allowed-now", ["razorpayKeys"]));
    member();
    await userEvent.click(screen.getAllByRole("button", { name: text.choose })[0]!);
    await userEvent.click(await screen.findByRole("button", { name: text.pay("₹99") }));
    expect((await screen.findByRole("alert")).textContent).toContain("not set up");
    expect(pay).not.toHaveBeenCalled();
  });

  it("finds the result again after a reload", async () => {
    window.history.replaceState(null, "", "/?payment=paymentOne");
    callBackend.mockResolvedValue(paid);
    member();
    expect(await screen.findByText(text.paidTitle)).toBeTruthy();
    expect(callBackend).toHaveBeenCalledWith("confirmPayment", { action: "check", paymentId: "paymentOne" });
  });

  const running = (tier: string, days: number) => ({
    tier, name: { hi: "x", en: tier }, isPaid: true,
    validUntil: new Date(Date.now() + days * 86_400_000), graceUntil: new Date(Date.now() + (days + 3) * 86_400_000),
  });
  const count = (name: string) => screen.queryAllByRole("button", { name }).length;

  it("offers what fits: renew, larger at once, smaller for later", () => {
    member({ current: running("starter", 5) });
    expect([count(text.renew), count(text.upgrade), count(text.choose)]).toEqual([1, 1, 0]);
  });

  it("offers a smaller plan for later, but only one", () => {
    const next = { tier: "starter", name: { hi: "x", en: "Next one" }, startsAt: new Date("2027-05-31T06:30:00Z") };
    member({ current: running("professional", 5) });
    expect([count(text.takeLater), count(text.renew)]).toEqual([1, 1]);
    cleanup();
    member({ current: running("professional", 5), next });
    expect(count(text.takeLater)).toBe(0);
    expect(screen.getByText(text.laterPlan)).toBeTruthy();
    expect(screen.getByText("Next one")).toBeTruthy();
  });

  it("after the end every plan starts at once", () => {
    member({ current: running("professional", -1) });
    expect([count(text.choose), count(text.takeLater)]).toEqual([2, 0]);
  });

  it("shows the extra days of an upgrade before paying", async () => {
    callBackend.mockResolvedValueOnce({ ...quote, kind: "upgrade", creditDays: 7 });
    member({ current: running("starter", 15) });
    await press(text.upgrade);
    expect(await screen.findByText(text.credit(7))).toBeTruthy();
    expect(screen.getByText(text.replaces)).toBeTruthy();
  });

  it("says when a smaller plan starts, before and after paying", async () => {
    const startsAt = new Date(Date.now() + 10 * 86_400_000).toISOString();
    callBackend
      .mockResolvedValueOnce({ ...quote, kind: "later", startsAt })
      .mockResolvedValueOnce(order)
      .mockResolvedValueOnce({ ...paid, startsAt });
    pay.mockResolvedValue(proof);
    member({ current: running("professional", 10) });
    await press(text.takeLater);
    expect(await screen.findByText(text.startsLater)).toBeTruthy();
    await press(text.pay("₹99"));
    expect(await screen.findByText(text.laterTitle)).toBeTruthy();
    expect(screen.queryByText(text.paidTitle)).toBeNull();
  });

  it("goes back when the plan is no longer possible", async () => {
    callBackend.mockRejectedValueOnce(new AppError("not-allowed-now", ["laterPlan"]));
    member();
    await userEvent.click(screen.getAllByRole("button", { name: text.choose })[0]!);
    expect((await screen.findByRole("alert")).textContent).toContain(text.laterPlan);
    await press(text.back);
    expect(screen.getByText(text.plansTitle)).toBeTruthy();
  });

  it("sends people without an approved profile to the app", () => {
    member({ isApproved: false });
    expect(screen.getByText(text.noProfile)).toBeTruthy();
    expect(screen.queryByText(text.plansTitle)).toBeNull();
  });
});

describe("a pay link", () => {
  const token = "T".repeat(43);

  it("shows whose plan it is and pays without a login", async () => {
    window.history.replaceState(null, "", `/pay#${token}`);
    callBackend
      .mockResolvedValueOnce({
        name: "Ramesh K.", plan: offer.plans[0], amountPaise: 9900,
        quote, linkExpiresAt: "2027-05-02T06:30:00.000Z",
      })
      .mockResolvedValueOnce(order)
      .mockResolvedValueOnce(paid);
    pay.mockResolvedValue(proof);
    show(<PayLink />);
    expect(await screen.findByText("Ramesh K.")).toBeTruthy();
    await userEvent.click(await screen.findByRole("button", { name: text.pay("₹99") }));
    expect(await screen.findByText(text.paidTitle)).toBeTruthy();
    expect(callBackend.mock.calls.map(([name, { action, token }]) => [name, action, token])).toEqual(
      ["open", "order", "confirm"].map((action) => ["payWithLink", action, token]),
    );
    // The secret part stays behind "#".
    expect(window.location.search).not.toContain(token);
  });

  it("explains broken, old and used links", async () => {
    window.history.replaceState(null, "", "/pay#abc");
    const { unmount } = show(<PayLink />);
    expect((await screen.findByRole("alert")).textContent).toBe(text.linkBad);
    expect(callBackend).not.toHaveBeenCalled();
    unmount();
    for (const [error, expected] of [
      [new AppError("not-found"), text.linkBad],
      [new AppError("not-allowed-now", ["linkUsed"]), text.linkUsed],
    ] as const) {
      window.history.replaceState(null, "", `/pay#${token}`);
      callBackend.mockRejectedValueOnce(error);
      const page = show(<PayLink />);
      expect((await screen.findByRole("alert")).textContent).toBe(expected);
      page.unmount();
    }
  });
});

it("shows refunds in the list and on the receipt", () => {
  const receipt = {
    id: "paymentOne", workerId: "w", receiptNumber: "KM/2027-28/000001", amountPaise: 9900, refundedPaise: 5000, isRefundOpen: false,
    name: { hi: "x", en: "Starter" }, durationDays: 30, method: "upi", razorpayPaymentId: "pay_1", isTest: true, at: new Date("2027-05-01T06:30:00Z"),
  };
  member({ payments: [receipt, { ...receipt, id: "two", refundedPaise: 0, isRefundOpen: true }] });
  expect(screen.getByText(text.refundDone("₹50"))).toBeTruthy();
  expect(screen.getByText(text.refundOpen)).toBeTruthy();
  expect(screen.getAllByRole("link", { name: text.showReceipt })[0]!.getAttribute("href")).toBe("/receipt?id=paymentOne");
  cleanup();
  show(<ReceiptCard receipt={receipt} workerName="Ramesh Kumar" />);
  for (const words of ["KM/2027-28/000001", "1 May 2027", "Starter, 30 days", "UPI", text.receiptTest, text.receiptNote]) {
    expect(screen.getByText(words)).toBeTruthy();
  }
});

it("shows prices to visitors, and nothing to buy while everything is free", async () => {
  const onChoose = vi.fn();
  const { unmount } = show(<PlanList offer={offer} account={null} onChoose={onChoose} />);
  expect(screen.getByText("₹99")).toBeTruthy();
  await press(text.days(90));
  expect(screen.getByText("₹269")).toBeTruthy();
  expect(screen.getByText(text.save("₹28"))).toBeTruthy();
  unmount();
  show(<PlanList offer={{ ...offer, isOn: false }} account={null} onChoose={onChoose} />);
  expect(screen.getByText(text.plansOff)).toBeTruthy();
  expect(screen.queryByRole("button")).toBeNull();
});

it("starts in Hindi, changes the language and remembers it", async () => {
  localStorage.removeItem("km_language");
  show(<Frame>{null}</Frame>);
  expect(screen.getByText(TEXTS.refunds.hi)).toBeTruthy();
  await press(TEXTS.languageLabel.hi);
  expect(screen.getByText(text.refunds)).toBeTruthy();
  expect(document.documentElement.lang).toBe("en");
  expect(localStorage.getItem("km_language")).toBe("en");
});

describe("small rules", () => {
  it("numbers, money and dates", () => {
    expect(["98765 43210", "+91 98765-43210", "09876543210", "919876543210"].map(parseMobile)).toEqual(
      Array(4).fill("+919876543210"),
    );
    expect(["12345", "1234567890", "98765432101", ""].map(parseMobile)).toEqual([null, null, null, null]);
    expect([9900, 123456, 100].map(formatRupees)).toEqual(["₹99", "₹1,234.56", "₹1"]);
    expect(formatDate(new Date("2027-05-31T20:00:00Z"), "en")).toBe("1 June 2027");
    expect(formatDate(new Date("2027-05-31T20:00:00Z"), "hi")).toContain("1 जून 2027");
    expect(saving(offer.plans[0]!, offer.plans)).toBe(0);
  });

  it("every text exists in both languages and in the same form", () => {
    for (const [key, { hi, en }] of Object.entries(TEXTS)) {
      expect(typeof hi, key).toBe(typeof en);
      if (typeof hi === "string") expect(hi.trim().length > 0 && (en as string).trim().length > 0, key).toBe(true);
      if (Array.isArray(hi)) expect(hi, key).toHaveLength((en as string[]).length);
    }
  });

  it("uses the colours of the design", () => {
    const css = readFileSync(join(import.meta.dirname, "../src/app/globals.css"), "utf8");
    for (const [name, value] of Object.entries(tokens.color)) {
      const variable = `--color-${name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`)}`;
      expect(css).toContain(`${variable}: ${value.toLowerCase()};`);
    }
  });

  it("lets only Razorpay and Google run code beside our own", () => {
    const policy = policyFor("<head></head><script>let a</script>", false);
    const scripts = policy.split("; ").find((part) => part.startsWith("script-src"))!;
    expect(scripts.split(" ").filter((part) => part.startsWith("https"))).toEqual([
      "https://www.google.com/recaptcha/",
      "https://www.gstatic.com/recaptcha/",
      "https://checkout.razorpay.com",
    ]);
    expect(scripts).not.toContain("unsafe");
    expect(policy).not.toContain("127.0.0.1");
  });

  it("knows no key and no secret", () => {
    const folder = join(import.meta.dirname, "../src");
    for (const file of readdirSync(folder, { recursive: true, encoding: "utf8" }).filter((name) => /\.tsx?$/.test(name))) {
      expect(readFileSync(join(folder, file), "utf8"), file).not.toMatch(/rzp_(test|live)_|KEY_SECRET/);
    }
  });
});
