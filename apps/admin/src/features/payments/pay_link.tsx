"use client";

import Image from "next/image";
import { toDataURL } from "qrcode";
import { useState } from "react";
import { Button } from "@/components/button";
import { Dialog } from "@/components/dialog";
import { SelectField } from "@/components/field";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { usePlans } from "@/features/plans/api";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees } from "@/lib/format";
import { en } from "@/text/en";
import { usePaymentActions } from "./api";

const text = en.payments.link;

/** For a worker who needs help with paying. It opens no account. */
export function PayLinkDialog({ uid, name, onClose }: { uid: string; name: string; onClose: () => void }) {
  const plans = usePlans();
  const { createLink, stopLink } = usePaymentActions();
  const notify = useNotice();
  const [planId, setPlanId] = useState("");
  const [link, setLink] = useState<{ url: string; linkId: string; expiresAt: Date; picture: string } | null>(null);
  const [isBusy, setIsBusy] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const onSale = (plans.data ?? []).filter(({ status, tier }) => status === "active" && tier !== "free");

  const run = async (work: () => Promise<void>) => {
    setIsBusy(true);
    setError(null);
    try {
      await work();
    } catch (failure) {
      setError(failure);
    }
    setIsBusy(false);
  };
  const create = () =>
    run(async () => {
      const made = await createLink(uid, planId);
      setLink({ ...made, picture: await toDataURL(made.url, { width: 220, margin: 1 }) });
    });
  const stop = (linkId: string) =>
    run(async () => {
      await stopLink(linkId);
      notify(text.stopped);
      onClose();
    });
  const copy = (url: string) => run(async () => navigator.clipboard.writeText(url).then(() => notify(text.copied)));

  return (
    <Dialog title={text.title} onClose={onClose}>
      <div className="flex flex-col gap-5">
        <p>{text.intro(name)}</p>
        {plans.isError && <Message kind="error">{errorMessage(plans.error)}</Message>}
        {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
        {link ? (
          <>
            <Image src={link.picture} alt={text.picture} width={220} height={220} unoptimized className="self-center" />
            <p className="rounded-lg bg-canvas p-3 text-sm break-all">{link.url}</p>
            <p className="text-ink-muted">{text.ends(formatDateTime(link.expiresAt))}</p>
            <div className="flex flex-wrap justify-end gap-3">
              <Button kind="danger" isBusy={isBusy} onClick={() => void stop(link.linkId)}>
                {text.stop}
              </Button>
              <Button onClick={() => void copy(link.url)}>{text.copy}</Button>
            </div>
          </>
        ) : (
          <>
            {plans.data && onSale.length === 0 && <Message kind="warning">{en.plans.worker.noPlans}</Message>}
            <SelectField label={en.plans.worker.choose} value={planId} onChange={(event) => setPlanId(event.target.value)}>
              <option value="">–</option>
              {onSale.map((plan) => (
                <option key={plan.id} value={plan.id}>
                  {en.plans.tiers[plan.tier]} · {en.plans.days(plan.durationDays)} · {formatRupees(plan.pricePaise)}
                </option>
              ))}
            </SelectField>
            <Button className="self-end" isBusy={isBusy} disabled={planId === ""} onClick={() => void create()}>
              {text.create}
            </Button>
          </>
        )}
      </div>
    </Dialog>
  );
}
