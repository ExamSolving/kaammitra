"use client";

import { useState } from "react";
import { Button } from "@/components/button";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextField } from "@/components/field";
import { Message } from "@/components/message";
import { Fact, Panel } from "@/components/panel";
import { websiteUrl } from "@/features/payments/api";
import { PayLinkDialog } from "@/features/payments/pay_link";
import { useStaff } from "@/features/staff_auth/session";
import type { Worker } from "@/features/workers/worker";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { useEntitlement, usePlanActions, usePlans, usePlanSwitch } from "./api";
import { planState, RULES } from "./plan";
import { LimitsText } from "./plans_screen";

const text = en.plans.worker;

/** What the worker may use now, and gifts by a Super Admin. */
export function WorkerPlan({ worker }: { worker: Worker }) {
  const { role } = useStaff();
  const mayGive = can(role, "plans.edit");
  const maySendLink = websiteUrl !== null && can(role, "payments.link");
  const plans = usePlanSwitch();
  const entitlement = useEntitlement(worker.uid);
  const [open, setOpen] = useState<"give" | "end" | "link" | null>(null);
  const error = plans.error ?? entitlement.error;
  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  if (!plans.data || entitlement.data === undefined) return <p aria-busy>{en.loading}</p>;

  const { state, until } = planState(plans.data, worker, entitlement.data);
  const hasPlan = state === "active" || state === "grace";
  const limits = hasPlan
    ? entitlement.data!.limits
    : state === "free"
      ? (plans.data.freeLimits ?? RULES.freeLimits)
      : RULES.pilotLimits;
  const hidden = text.hiddenItems(
    worker.serviceIds.length - worker.shownServiceIds.length,
    worker.photos.length - worker.shownPhotos,
  );
  const tier = en.plans.tiers[hasPlan ? entitlement.data!.tier : "free"];
  return (
    <div className="flex flex-col gap-3">
      <Panel title={text.title}>
        <Fact label={text.state}>
          {state === "pilot" || state === "trial" ? text[state] : state === "grace" ? `${tier}: ${text.grace}` : tier}
          {hasPlan && entitlement.data!.source === "staff_grant" && ` (${text.gift})`}
        </Fact>
        <Fact label={text.until}>{until ? formatDateTime(until) : text.noEnd}</Fact>
        <Fact label={text.allows}>
          <LimitsText limits={limits} />
        </Fact>
        {worker.isListed && <Fact label={text.hidden}>{hidden || text.nothingHidden}</Fact>}
      </Panel>
      {(mayGive || maySendLink) && plans.data.isOn && worker.verification === "approved" && (
        <div className="flex flex-wrap gap-3">
          {maySendLink && (
            <Button kind="secondary" onClick={() => setOpen("link")}>
              {en.payments.link.button}
            </Button>
          )}
          {mayGive && (
            <Button kind="secondary" onClick={() => setOpen("give")}>
              {text.give}
            </Button>
          )}
          {mayGive && hasPlan && entitlement.data!.source === "staff_grant" && (
            <Button kind="secondary" onClick={() => setOpen("end")}>
              {text.end}
            </Button>
          )}
        </div>
      )}
      {open === "link" && <PayLinkDialog uid={worker.uid} name={worker.displayName} onClose={() => setOpen(null)} />}
      {open === "give" && <GiveDialog uid={worker.uid} onClose={() => setOpen(null)} />}
      {open === "end" && <EndDialog uid={worker.uid} onClose={() => setOpen(null)} />}
    </div>
  );
}

export function GiveDialog({ uid, onClose }: { uid: string; onClose: () => void }) {
  const { give } = usePlanActions();
  const plans = usePlans();
  const [planId, setPlanId] = useState("");
  const [days, setDays] = useState("30");
  const onSale = (plans.data ?? []).filter(({ status, tier }) => status === "active" && tier !== "free");
  const isValid = planId !== "" && /^\d{1,3}$/.test(days) && Number(days) >= 1 && Number(days) <= 365;
  return (
    <Dialog title={text.give} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={isValid}
        saveLabel={text.give}
        savedNotice={text.given}
        onSave={(reason) => give({ action: "grant", workerId: uid, planId, days: Number(days), reason })}
      >
        <p>{text.giveText}</p>
        {plans.isError && <Message kind="error">{errorMessage(plans.error)}</Message>}
        {plans.data && onSale.length === 0 && <Message kind="warning">{text.noPlans}</Message>}
        <SelectField label={text.choose} value={planId} onChange={(event) => setPlanId(event.target.value)}>
          <option value="">–</option>
          {onSale.map((plan) => (
            <option key={plan.id} value={plan.id}>
              {en.plans.tiers[plan.tier]} · {en.plans.days(plan.durationDays)} · {formatRupees(plan.pricePaise)}
            </option>
          ))}
        </SelectField>
        <TextField
          label={text.days}
          hint={text.daysHint}
          inputMode="numeric"
          value={days}
          onChange={(event) => setDays(event.target.value.replace(/\D/g, ""))}
        />
      </ChangeForm>
    </Dialog>
  );
}

function EndDialog({ uid, onClose }: { uid: string; onClose: () => void }) {
  const { give } = usePlanActions();
  return (
    <Dialog title={text.endTitle} onClose={onClose}>
      <ChangeForm
        isDanger
        onClose={onClose}
        saveLabel={text.end}
        savedNotice={text.ended}
        onSave={(reason) => give({ action: "end", workerId: uid, reason })}
      >
        <p>{text.endText}</p>
      </ChangeForm>
    </Dialog>
  );
}
