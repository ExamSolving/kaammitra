"use client";

import { useCallback, useEffect, useState } from "react";
import { Narrow } from "@/components/frame";
import { Card, Note } from "@/components/ui";
import { callBackend } from "@/lib/backend";
import { useText } from "@/text/text";
import { useLoaded } from "./account";
import { PayPanel } from "./pay_panel";
import { linkPayer, paymentInAddress, putPaymentInAddress, type PaymentResult } from "./payment";
import { Result } from "./result";

export interface OpenLink {
  name: string;
  plan: { name: { hi: string; en: string }; durationDays: number };
  amountPaise: number;
  endsAt: string;
  linkExpiresAt: string;
}

/**
 * The secret part stands behind "#" in the address. Browsers never send that
 * part to a web server, so it is in no log.
 */
export function PayLink() {
  const { text, date, explain } = useText();
  const [token, setToken] = useState<string>();
  const [paid, setPaid] = useState<{ id: string; first: PaymentResult | null } | null>(null);
  useEffect(() => {
    const read = () => setToken(window.location.hash.slice(1));
    read();
    const id = paymentInAddress();
    if (id) setPaid({ id, first: null });
    window.addEventListener("hashchange", read);
    return () => window.removeEventListener("hashchange", read);
  }, []);

  const isToken = token !== undefined && /^[A-Za-z0-9_-]{43}$/.test(token);
  const load = useCallback(() => callBackend<OpenLink>("payWithLink", { action: "open", token }), [token]);
  const link = useLoaded(isToken && !paid ? load : null);

  if (paid && token) {
    return (
      <Narrow>
        <Result paymentId={paid.id} first={paid.first} check={linkPayer(token).check} />
      </Narrow>
    );
  }
  const isBad = (token !== undefined && !isToken) || link.error?.code === "not-found" || link.error?.code === "invalid-input";
  if (isBad || link.error) {
    return (
      <Narrow>
        <Note kind="error">{isBad ? text.linkBad : explain(link.error!)}</Note>
      </Narrow>
    );
  }
  if (!link.data || !token) {
    return (
      <Narrow>
        <Card>{text.loading}</Card>
      </Narrow>
    );
  }
  const { name, plan, amountPaise, endsAt, linkExpiresAt } = link.data;
  return (
    <Narrow>
      <header>
        <p className="text-2xl font-semibold text-navy">{text.linkTitle}</p>
        <p className="mt-1 text-ink-muted">
          {text.linkText} {text.linkEnds(date(new Date(linkExpiresAt)))}
        </p>
      </header>
      <PayPanel
        payer={linkPayer(token)}
        name={name}
        phone={null}
        plan={plan}
        amountPaise={amountPaise}
        timing={text.paidText(date(new Date(endsAt)))}
        onResult={(id, first) => {
          putPaymentInAddress(id);
          setPaid({ id, first });
        }}
      />
    </Narrow>
  );
}
