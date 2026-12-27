"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextField } from "@/components/field";
import { en } from "@/text/en";
import { usePlanActions } from "./api";
import { isInRange, NUMBER_FIELDS, RULES, toForm, toPayload, type Plan, type PlanForm } from "./plan";

const text = en.plans;
const LABELS = {
  services: text.services,
  portfolio: text.portfolio,
  radiusKm: text.radius,
  rankBoost: text.rankBoost,
  featuredDays: text.featuredDays,
};
const FIRST: PlanForm = toForm({
  tier: "starter",
  durationDays: 30,
  pricePaise: 9900,
  name: { en: "", hi: "" },
  limits: RULES.freeLimits,
});

export function PlanDialog({ plan, known, onClose }: { plan: Plan | null; known: Plan[]; onClose: () => void }) {
  const { change } = usePlanActions();
  /** The newest version is the best start for the next one. */
  const latest = (tier: string, days: number) => known.find((item) => item.tier === tier && item.durationDays === days);
  const start = (tier: string, days: number): PlanForm => {
    const earlier = latest(tier, tier === "free" ? 0 : days);
    if (earlier) return { ...toForm(earlier), durationDays: days };
    return { ...FIRST, tier, durationDays: days, price: tier === "free" ? "0" : "" };
  };
  const [form, setForm] = useState<PlanForm>(() => (plan ? toForm(plan) : start("starter", 30)));
  const set = (values: Partial<PlanForm>) => setForm({ ...form, ...values });
  const isFree = form.tier === "free";
  const payload = toPayload(form, plan?.id ?? null);

  return (
    <Dialog title={plan ? text.editTitle : text.addTitle} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={payload !== null}
        savedNotice={text.saved}
        onSave={(reason) => change({ ...payload, reason })}
      >
        {!plan && <p>{text.addText}</p>}
        <div className="grid gap-5 sm:grid-cols-3">
          <SelectField
            label={text.tier}
            value={form.tier}
            disabled={!!plan}
            onChange={(event) => setForm(start(event.target.value, form.durationDays || 30))}
          >
            {RULES.tiers.map((tier) => (
              <option key={tier} value={tier}>
                {text.tiers[tier]}
              </option>
            ))}
          </SelectField>
          <SelectField
            label={text.period}
            value={isFree ? 0 : form.durationDays}
            disabled={!!plan || isFree}
            onChange={(event) => setForm(start(form.tier, Number(event.target.value)))}
          >
            {(isFree ? [0] : RULES.durations).map((days) => (
              <option key={days} value={days}>
                {text.days(days)}
              </option>
            ))}
          </SelectField>
          <TextField
            label={text.priceRupees}
            hint={text.priceHint}
            inputMode="numeric"
            disabled={isFree}
            required
            value={form.price}
            onChange={(event) => set({ price: event.target.value.replace(/\D/g, "") })}
          />
        </div>
        <div className="grid gap-5 sm:grid-cols-2">
          <TextField
            label={text.nameEn}
            maxLength={40}
            required
            value={form.nameEn}
            onChange={(event) => set({ nameEn: event.target.value })}
          />
          <TextField
            label={text.nameHi}
            maxLength={40}
            required
            value={form.nameHi}
            onChange={(event) => set({ nameHi: event.target.value })}
          />
        </div>
        <div className="grid gap-5 sm:grid-cols-3">
          {NUMBER_FIELDS.filter((field) => !isFree || (field !== "rankBoost" && field !== "featuredDays")).map((field) => (
            <TextField
              key={field}
              label={LABELS[field]}
              hint={field === "rankBoost" ? text.rankHint : text.most(RULES.maxLimits[field])}
              error={form[field] === "" || isInRange(field, form[field]) ? null : text.most(RULES.maxLimits[field])}
              inputMode="numeric"
              required
              value={form[field]}
              onChange={(event) => set({ [field]: event.target.value.replace(/\D/g, "") })}
            />
          ))}
          <SelectField
            label={text.analytics}
            value={form.analytics}
            onChange={(event) => set({ analytics: event.target.value })}
          >
            {RULES.analytics.map((level) => (
              <option key={level} value={level}>
                {text.analyticsLevels[level]}
              </option>
            ))}
          </SelectField>
        </div>
      </ChangeForm>
    </Dialog>
  );
}
