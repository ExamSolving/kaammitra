"use client";

import { useState } from "react";
import rules from "@shared/contracts/plan_rules.json";
import { Button } from "@/components/button";
import { Icon, Note } from "@/components/ui";
import { formatRupees } from "@/lib/format";
import { useText } from "@/text/text";
import type { Account, Offer, Plan } from "./account";

/** From the smallest to the largest. */
const TIERS = rules.tiers;

/** What 90 days save against three times 30 days. */
export function saving(plan: Plan, plans: Plan[]): number {
  const month = plans.find(({ tier, durationDays }) => tier === plan.tier && durationDays === 30);
  return month ? Math.max(0, Math.round((month.pricePaise * plan.durationDays) / 30) - plan.pricePaise) : 0;
}

function Benefits({ limits }: { limits: Plan["limits"] }) {
  const { text } = useText();
  const { services, radiusKm } = rules.maxLimits;
  const lines = [
    limits.services >= services ? text.allServices : text.services(limits.services),
    text.photos(limits.portfolio),
    limits.radiusKm >= radiusKm ? text.anyDistance : text.distance(limits.radiusKm),
    limits.rankBoost > 0 && text.rank,
    limits.featuredDays > 0 && text.featured(limits.featuredDays),
  ];
  return (
    <ul className="flex flex-1 flex-col gap-2.5">
      {lines
        .filter((line) => line !== false)
        .map((line) => (
          <li key={line} className="flex gap-2">
            <Icon name="check" className="mt-0.5 size-5 text-success" />
            {line}
          </li>
        ))}
    </ul>
  );
}

interface PlanListProps {
  offer: Offer;
  /** Null for visitors: they see prices and are asked to sign in. */
  account: Account | null;
  onChoose: (plan: Plan) => void;
}

export function PlanList({ offer, account, onChoose }: PlanListProps) {
  const { text, language } = useText();
  const durations = [...new Set(offer.plans.map(({ durationDays }) => durationDays))].sort((a, b) => a - b);
  const [chosen, setChosen] = useState<number | null>(null);
  const duration = chosen ?? durations[0];
  const shown = offer.plans.filter(({ durationDays }) => durationDays === duration);
  // Only a plan that still runs: after its end every choice starts at once.
  const runs = account?.current && account.current.validUntil > new Date() ? account.current.tier : null;
  const rank = (tier: string) => TIERS.indexOf(tier);

  if (!offer.isOn) return <Note kind="info">{text.plansOff}</Note>;
  if (offer.plans.length === 0) return <Note kind="info">{text.noPlans}</Note>;
  return (
    <section className="flex flex-col gap-5">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <h2 className="text-2xl text-navy">{text.plansTitle}</h2>
        {durations.length > 1 && (
          <div role="group" aria-label={text.duration} className="flex rounded-full border border-border bg-surface p-1">
            {durations.map((days) => (
              <button
                key={days}
                type="button"
                aria-pressed={days === duration}
                onClick={() => setChosen(days)}
                className={`min-h-10 rounded-full px-5 font-semibold ${days === duration ? "bg-navy text-white" : "text-ink-muted"}`}
              >
                {text.days(days)}
              </button>
            ))}
          </div>
        )}
      </div>
      <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-[repeat(auto-fit,minmax(17rem,1fr))]">
        {offer.free && (
          <article className="flex flex-col gap-5 rounded-2xl border border-border bg-surface p-6 shadow-card">
            <header>
              <h3 className="text-xl text-orange-deep">{offer.free.name[language]}</h3>
              <p className="mt-2 font-display text-4xl font-semibold text-navy">{formatRupees(0)}</p>
            </header>
            <Benefits limits={offer.free.limits} />
            <p className="text-sm font-semibold text-success">{text.freeForAll}</p>
          </article>
        )}
        {shown.map((plan) => {
          const saved = saving(plan, offer.plans);
          const isSmaller = runs !== null && rank(plan.tier) < rank(runs);
          const isLarger = runs !== null && rank(plan.tier) > rank(runs);
          // Only one plan can wait for its turn.
          const isBlocked = isSmaller && !!account?.next;
          return (
            <article key={plan.id} className="flex flex-col gap-5 rounded-2xl border border-border bg-surface p-6 shadow-card">
              <header>
                <h3 className="text-xl text-orange-deep">{plan.name[language]}</h3>
                <p className="mt-2 flex flex-wrap items-baseline gap-x-2">
                  <span className="font-display text-4xl font-semibold text-navy">{formatRupees(plan.pricePaise)}</span>
                  <span className="text-ink-muted">/ {text.days(plan.durationDays)}</span>
                </p>
                {saved > 0 && (
                  <p className="mt-2 inline-block rounded-full bg-success-soft px-3 py-0.5 text-sm font-semibold text-success">
                    {text.save(formatRupees(saved))}
                  </p>
                )}
              </header>
              <Benefits limits={plan.limits} />
              {isBlocked ? (
                <p className="text-sm text-ink-muted">{text.laterPlan}</p>
              ) : (
                <Button kind={account ? "primary" : "secondary"} onClick={() => onChoose(plan)}>
                  {!account ? text.signInFirst : runs === plan.tier ? text.renew : isLarger ? text.upgrade : isSmaller ? text.takeLater : text.choose}
                </Button>
              )}
            </article>
          );
        })}
      </div>
      <p className="text-sm text-ink-muted">{text.fairness}</p>
    </section>
  );
}
