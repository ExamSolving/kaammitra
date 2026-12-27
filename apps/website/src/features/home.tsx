"use client";

import type { User } from "firebase/auth";
import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { Button } from "@/components/button";
import { Narrow } from "@/components/frame";
import { Card, Icon, Note } from "@/components/ui";
import type { AppError } from "@/lib/backend";
import { firebase } from "@/lib/firebase";
import { formatRupees } from "@/lib/format";
import { useText } from "@/text/text";
import { loadAccount, loadOffer, useLoaded, useUser, type Account, type Offer, type Plan } from "./account";
import { PayPanel } from "./pay_panel";
import { loadQuote, paymentInAddress, putPaymentInAddress, signedInPayer, type PaymentResult } from "./payment";
import { PlanList } from "./plan_list";
import { Result } from "./result";
import { SignIn } from "./sign_in";

export function Home() {
  const user = useUser();
  const offer = useLoaded(loadOffer);
  const { text } = useText();
  if (user) return <Member key={user.uid} user={user} offer={offer} />;
  return (
    <>
      <section className="bg-navy text-white">
        <div className="mx-auto grid max-w-5xl items-center gap-8 px-4 py-10 sm:px-6 md:grid-cols-[1.2fr_1fr] md:py-16">
          <div className="flex flex-col gap-5">
            <h1 className="text-4xl leading-tight sm:text-5xl">{text.heroTitle}</h1>
            <p className="text-lg text-on-navy-muted">{text.heroText}</p>
            <ul className="flex flex-col gap-2.5">
              {text.points.map((point) => (
                <li key={point} className="flex items-center gap-3 font-medium">
                  <span className="grid size-7 place-items-center rounded-full bg-orange text-navy">
                    <Icon name="check" className="size-4" />
                  </span>
                  {point}
                </li>
              ))}
            </ul>
          </div>
          <div className="text-ink">{user === null ? <SignIn /> : <Card>{text.loading}</Card>}</div>
        </div>
      </section>
      <div className="mx-auto max-w-5xl px-4 py-10 sm:px-6">
        <OfferPart offer={offer}>
          {(data) => (
            <PlanList
              offer={data}
              account={null}
              onChoose={() => document.querySelector<HTMLInputElement>("#sign-in input")?.focus()}
            />
          )}
        </OfferPart>
      </div>
    </>
  );
}

interface Loaded<Value> {
  data: Value | null;
  error: AppError | null;
  reload: () => Promise<void>;
}

/** Asks first what this purchase would do: when it starts and what is credited. */
function ChosenPlan({
  account,
  plan,
  ...rest
}: {
  account: Account;
  plan: Plan;
  onBack: () => void;
  onResult: (paymentId: string, result: PaymentResult | null) => void;
}) {
  const { text } = useText();
  const load = useCallback(() => loadQuote(plan.id), [plan.id]);
  const quote = useLoaded(load);
  return (
    <>
      <OfferPart offer={quote}>
        {(data) => (
          <PayPanel
            payer={signedInPayer(plan.id)}
            name={account.name}
            phone={account.phone}
            plan={plan}
            amountPaise={plan.pricePaise}
            quote={data}
            {...rest}
          />
        )}
      </OfferPart>
      {!quote.data && (
        <Button kind="quiet" onClick={rest.onBack}>
          {text.back}
        </Button>
      )}
    </>
  );
}

function OfferPart<Value>({ offer, children }: { offer: Loaded<Value>; children: (data: Value) => React.ReactNode }) {
  const { text, explain } = useText();
  if (offer.error) {
    return (
      <Note kind="error">
        <div className="flex flex-wrap items-center justify-between gap-3">
          {explain(offer.error)}
          <Button kind="secondary" onClick={() => void offer.reload()}>
            {text.retry}
          </Button>
        </div>
      </Note>
    );
  }
  return offer.data ? children(offer.data) : <p aria-busy>{text.loading}</p>;
}

function Member({ user, offer }: { user: User; offer: Loaded<Offer> }) {
  const load = useCallback(() => loadAccount(user), [user]);
  const account = useLoaded(load);
  return (
    <OfferPart offer={account}>
      {(data) => <Plans account={data} offer={offer} onPaid={() => void account.reload()} />}
    </OfferPart>
  );
}

export function Plans({ account, offer, onPaid }: { account: Account; offer: Loaded<Offer>; onPaid: () => void }) {
  const { text, date, language } = useText();
  const [plan, setPlan] = useState<Plan | null>(null);
  const [paid, setPaid] = useState<{ id: string; first: PaymentResult | null } | null>(null);

  useEffect(() => {
    const id = paymentInAddress();
    if (id) setPaid({ id, first: null });
  }, []);
  // The next page starts at its top, also on a small screen.
  useEffect(() => {
    window.scrollTo({ top: 0 });
  }, [plan, paid]);

  const { current } = account;
  if (paid) {
    return (
      <Narrow>
        <Result
          paymentId={paid.id}
          first={paid.first}
          check={signedInPayer("").check}
          onDone={() => {
            putPaymentInAddress(null);
            setPaid(null);
            setPlan(null);
            onPaid();
          }}
        />
      </Narrow>
    );
  }
  if (plan) {
    return (
      <Narrow>
        <ChosenPlan
          account={account}
          plan={plan}
          onBack={() => setPlan(null)}
          onResult={(id, first) => {
            putPaymentInAddress(id);
            setPaid({ id, first });
          }}
        />
      </Narrow>
    );
  }
  const isInGrace = current !== null && current.validUntil < new Date();
  return (
    <div className="mx-auto flex max-w-5xl flex-col gap-8 px-4 py-8 sm:px-6">
      <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl bg-navy p-6 text-white">
        <div>
          <h1 className="text-2xl">{account.name ? text.hello(account.name) : account.phone}</h1>
          {account.isApproved && offer.data?.isOn && (
            <p className="mt-1 text-on-navy-muted">
              {text.currentPlan}: <strong className="text-white">{current?.name[language] ?? text.freePlan}</strong>
              {current &&
                ` · ${isInGrace ? text.graceUntil(date(current.graceUntil)) : text.validUntil(date(current.validUntil))}`}
            </p>
          )}
          {account.next && (
            <p className="mt-1 text-on-navy-muted">
              {text.nextPlan}: <strong className="text-white">{account.next.name[language]}</strong> · {text.fromDate(date(account.next.startsAt))}
            </p>
          )}
        </div>
        <button
          type="button"
          onClick={() => void firebase().auth.signOut()}
          className="min-h-11 rounded-xl border border-white/40 px-4 font-semibold hover:bg-white/10"
        >
          {text.signOut}
        </button>
      </div>
      {account.isApproved ? (
        <OfferPart offer={offer}>{(data) => <PlanList offer={data} account={account} onChoose={setPlan} />}</OfferPart>
      ) : (
        <Note kind="warning">{text.noProfile}</Note>
      )}
      {account.payments.length > 0 && (
        <section className="flex flex-col gap-4">
          <h2 className="text-2xl text-navy">{text.receipts}</h2>
          <ul className="divide-y divide-border rounded-2xl border border-border bg-surface shadow-card">
            {account.payments.map((item) => (
              <li key={item.id} className="flex flex-wrap items-center justify-between gap-x-6 gap-y-1 px-5 py-4">
                <span>
                  <strong>{item.name[language]}</strong> · {date(item.at)}
                  <span className="block text-sm text-ink-muted">
                    {text.receipt} {item.receiptNumber}
                  </span>
                  {item.isRefundOpen && <span className="block text-sm text-warning-text">{text.refundOpen}</span>}
                  {item.refundedPaise > 0 && (
                    <span className="block text-sm text-success">{text.refundDone(formatRupees(item.refundedPaise))}</span>
                  )}
                </span>
                <span className="flex items-center gap-5">
                  <strong className="text-lg">{formatRupees(item.amountPaise)}</strong>
                  <Link href={`/receipt?id=${item.id}`} className="font-semibold text-primary underline">
                    {text.showReceipt}
                  </Link>
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  );
}
