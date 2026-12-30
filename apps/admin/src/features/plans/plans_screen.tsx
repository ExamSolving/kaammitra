"use client";

import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { Button } from "@/components/button";
import { ChangeForm } from "@/components/change_form";
import { DataTable, type Column } from "@/components/data_table";
import { Dialog } from "@/components/dialog";
import { Message } from "@/components/message";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime, formatRupees } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { usePlanActions, usePlans, usePlanSwitch } from "./api";
import { isUnlimited, versionOf, type Limits, type Plan, type PlanSwitch } from "./plan";
import { PlanDialog } from "./plan_dialog";
import { SwitchDialog } from "./switch_dialog";

const text = en.plans;
const BADGE: Record<Plan["status"], BadgeKind> = { draft: "warning", active: "success", retired: "neutral" };

type Open =
  | { kind: "switch" | "recommended" | "new" }
  | { kind: "edit" | "activate" | "retire"; plan: Plan };

export const LimitsText = ({ limits }: { limits: Limits }) => (
  <>
    <span className="block">{text.summary(
        isUnlimited("services", limits.services) ? null : limits.services,
        limits.portfolio,
        isUnlimited("radiusKm", limits.radiusKm) ? null : limits.radiusKm,
      )}</span>
    {(limits.rankBoost > 0 || limits.featuredDays > 0) && (
      <span className="block text-sm text-ink-muted">{text.extras(limits.rankBoost, limits.featuredDays)}</span>
    )}
  </>
);

export function PlansScreen() {
  const { role } = useStaff();
  const mayView = can(role, "payments.view");
  const mayEdit = can(role, "plans.edit");
  const plans = usePlans(mayView);
  const state = usePlanSwitch(mayView);
  const [open, setOpen] = useState<Open | null>(null);
  const close = () => setOpen(null);

  const columns: Column<Plan>[] = [
    {
      header: text.plan,
      cell: ({ tier, name }) => (
        <>
          <span className="block font-semibold">{text.tiers[tier] ?? tier}</span>
          <span className="block text-sm text-ink-muted">{name.hi}</span>
        </>
      ),
    },
    { header: text.period, cell: ({ durationDays }) => text.days(durationDays), className: "whitespace-nowrap" },
    { header: text.price, cell: ({ pricePaise }) => formatRupees(pricePaise), className: "font-semibold" },
    { header: text.allows, cell: ({ limits }) => <LimitsText limits={limits} />, className: "min-w-56" },
    { header: text.version, cell: ({ id }) => versionOf(id) },
    { header: text.state, cell: ({ status }) => <Badge kind={BADGE[status]}>{text.states[status]}</Badge> },
    ...(mayEdit
      ? [
          {
            header: "",
            cell: (plan: Plan) => (
              <div className="flex justify-end gap-2">
                {plan.status === "draft" && (
                  <>
                    <Button kind="secondary" onClick={() => setOpen({ kind: "edit", plan })}>
                      {text.edit}
                    </Button>
                    <Button onClick={() => setOpen({ kind: "activate", plan })}>{text.activate}</Button>
                  </>
                )}
                {plan.status === "active" && plan.tier !== "free" && (
                  <Button kind="secondary" onClick={() => setOpen({ kind: "retire", plan })}>
                    {text.retire}
                  </Button>
                )}
              </div>
            ),
          },
        ]
      : []),
  ];

  return (
    <Page
      title={text.title}
      intro={text.intro}
      permission="payments.view"
      actions={
        mayEdit && (
          <>
            <Button kind="secondary" onClick={() => setOpen({ kind: "recommended" })}>
              {text.recommended}
            </Button>
            <Button onClick={() => setOpen({ kind: "new" })}>{text.add}</Button>
          </>
        )
      }
    >
      {!mayEdit && <Message kind="info">{text.onlySuper}</Message>}
      {state.isError && <Message kind="error">{errorMessage(state.error)}</Message>}
      {state.data && (
        <SwitchCard plans={state.data} mayEdit={mayEdit} onTurn={() => setOpen({ kind: "switch" })} />
      )}
      <DataTable
        caption={text.title}
        columns={columns}
        rows={plans.data}
        rowKey={({ id }) => id}
        empty={text.empty}
        error={plans.error}
        onRetry={() => void plans.refetch()}
      />

      {open?.kind === "switch" && state.data && <SwitchDialog isOn={state.data.isOn} onClose={close} />}
      {open?.kind === "new" && <PlanDialog plan={null} known={plans.data ?? []} onClose={close} />}
      {open?.kind === "edit" && <PlanDialog plan={open.plan} known={plans.data ?? []} onClose={close} />}
      {(open?.kind === "recommended" || open?.kind === "activate" || open?.kind === "retire") && (
        <ConfirmDialog open={open} onClose={close} />
      )}
    </Page>
  );
}

function SwitchCard({ plans, mayEdit, onTurn }: { plans: PlanSwitch; mayEdit: boolean; onTurn: () => void }) {
  return (
    <section className="flex flex-wrap items-center justify-between gap-4 rounded-xl border border-border bg-surface p-5 shadow-card">
      <div className="max-w-2xl">
        <h2 className="mb-1 flex items-center gap-3 text-xl text-navy">
          {text.switchTitle}
          <Badge kind={plans.isOn ? "success" : "neutral"}>{plans.isOn ? text.onBadge : text.offBadge}</Badge>
        </h2>
        {plans.isOn ? (
          <p>
            {text.onText(formatDateTime(plans.startedAt))}{" "}
            {plans.trialUntil && plans.trialUntil > new Date()
              ? text.trialText(formatDateTime(plans.trialUntil))
              : text.trialOver}
          </p>
        ) : (
          <p>{text.offText}</p>
        )}
      </div>
      {mayEdit && (
        <Button kind={plans.isOn ? "secondary" : "primary"} onClick={onTurn}>
          {plans.isOn ? text.turnOff : text.turnOn}
        </Button>
      )}
    </section>
  );
}

function ConfirmDialog({
  open,
  onClose,
}: {
  open: { kind: "recommended" } | { kind: "activate" | "retire"; plan: Plan } | Open;
  onClose: () => void;
}) {
  const { change } = usePlanActions();
  const plan = "plan" in open ? open.plan : null;
  const words = {
    recommended: [text.recommendedTitle, text.recommendedText, text.recommendedDone, text.recommended],
    activate: [text.activateTitle, text.activateText, text.activated, text.activate],
    retire: [text.retireTitle, text.retireText, text.retired, text.retire],
  }[open.kind as "recommended" | "activate" | "retire"];
  const [title, intro, saved, label] = words as [string, string, string, string];
  return (
    <Dialog title={title} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        savedNotice={saved}
        saveLabel={label}
        isDanger={open.kind === "retire"}
        onSave={(reason) =>
          change(plan ? { action: open.kind, planId: plan.id, reason } : { action: "use_recommended", reason })
        }
      >
        {plan && (
          <div className="rounded-lg border border-border bg-canvas px-4 py-3">
            <p className="font-semibold">
              {text.tiers[plan.tier]} · {text.days(plan.durationDays)} · {formatRupees(plan.pricePaise)}
            </p>
            <LimitsText limits={plan.limits} />
          </div>
        )}
        <p>{intro}</p>
        {open.kind === "activate" && plan?.tier === "free" && <Message kind="warning">{text.activateFree}</Message>}
      </ChangeForm>
    </Dialog>
  );
}
