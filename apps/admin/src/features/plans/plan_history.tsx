"use client";

import { Badge, type BadgeKind } from "@/components/badge";
import { DataTable, type Column } from "@/components/data_table";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { usePlanHistory } from "./api";
import type { PlanPeriod } from "./plan";

const text = en.plans.history;
const KINDS: Record<string, BadgeKind> = { active: "success", scheduled: "info", cancelled: "error" };

/** Every period of one worker, the newest first. */
export function PlanHistory({ uid }: { uid: string }) {
  const list = usePlanHistory(uid);
  if (list.data?.length === 0) return null;
  const columns: Column<PlanPeriod>[] = [
    { header: en.plans.plan, cell: ({ tier }) => en.plans.tiers[tier] ?? tier },
    {
      header: text.how,
      cell: ({ kind, source, creditDays }) =>
        `${source === "staff_grant" ? en.plans.worker.gift : (text.kinds[kind] ?? text.kinds["new"])}${creditDays > 0 ? ` ${text.credit(creditDays)}` : ""}`,
    },
    { header: text.from, cell: ({ startsAt }) => formatDateTime(startsAt) },
    { header: en.plans.worker.until, cell: ({ endsAt }) => formatDateTime(endsAt) },
    {
      header: en.plans.state,
      cell: ({ status }) => <Badge kind={KINDS[status] ?? "neutral"}>{text.states[status] ?? status}</Badge>,
    },
  ];
  return (
    <section className="flex flex-col gap-3">
      <h3 className="text-xl text-navy">{text.title}</h3>
      <DataTable caption={text.title} columns={columns} rows={list.data} rowKey={({ id }) => id} empty="" error={list.error} />
    </section>
  );
}
