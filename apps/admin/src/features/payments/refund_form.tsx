"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { CheckField, SelectField, TextField } from "@/components/field";
import { Message } from "@/components/message";
import { useStaff } from "@/features/staff_auth/session";
import { formatRupees } from "@/lib/format";
import { en } from "@/text/en";
import { usePaymentActions } from "./api";
import type { Payment } from "./payment";
import { isEarly, limitFor, REFUND_RULES, returnable, toPaise } from "./refund";

const text = en.payments.refund;

export function RefundForm({ payment, onClose }: { payment: Payment; onClose: () => void }) {
  const { role } = useStaff();
  const { refund } = usePaymentActions();
  const options = returnable(payment);
  // A second payment is the usual reason, so it comes first.
  const [target, setTarget] = useState((options.find(({ isExtra }) => isExtra) ?? options[0])?.razorpayPaymentId ?? "");
  const chosen = options.find(({ razorpayPaymentId }) => razorpayPaymentId === target);
  const left = chosen?.leftPaise ?? 0;
  const [rupees, setRupees] = useState<string | null>(null);
  const [reasonCode, setReasonCode] = useState(chosen?.isExtra ? "duplicate" : "change_of_mind");
  const mayEnd = chosen?.isExtra === false && payment.fulfilledAt !== null;
  const [wantsEnd, setWantsEnd] = useState<boolean | null>(null);

  const amount = rupees === null ? left : toPaise(rupees);
  const limit = limitFor(role, payment);
  const isValid = amount !== null && amount >= REFUND_RULES.minPaise && amount <= left;
  const isTooMuch = isValid && amount > limit;
  const endPlan = mayEnd && (wantsEnd ?? amount === left);
  return (
    <ChangeForm
      isDanger
      onClose={onClose}
      saveLabel={isValid ? text.save(formatRupees(amount)) : text.title}
      savedNotice={text.sent}
      canSave={isValid && !isTooMuch}
      onSave={async (reason) => {
        const { status, failure } = await refund({
          paymentId: payment.id,
          razorpayPaymentId: target,
          amountPaise: amount,
          reasonCode,
          endPlan,
          reason,
        });
        return status === "failed" ? text.refused(failure ?? "") : status === "requested" ? text.waiting : undefined;
      }}
    >
      {options.length > 1 && (
        <SelectField label={text.which} value={target} onChange={(event) => setTarget(event.target.value)}>
          {options.map((option) => (
            <option key={option.razorpayPaymentId} value={option.razorpayPaymentId}>
              {option.isExtra ? text.second : text.first} · {option.razorpayPaymentId}
            </option>
          ))}
        </SelectField>
      )}
      <SelectField label={text.why} value={reasonCode} onChange={(event) => setReasonCode(event.target.value)}>
        {REFUND_RULES.reasons.map((code) => (
          <option key={code} value={code}>
            {text.reasons[code]}
          </option>
        ))}
      </SelectField>
      {reasonCode === "change_of_mind" && !isEarly(payment.fulfilledAt) && <Message kind="warning">{text.late}</Message>}
      <TextField
        label={text.amount}
        hint={text.most(formatRupees(left))}
        error={!isValid ? text.wrongAmount : isTooMuch ? text.limit(formatRupees(limit)) : null}
        inputMode="decimal"
        value={rupees ?? String(left / 100)}
        onChange={(event) => setRupees(event.target.value)}
      />
      {mayEnd && (
        <CheckField label={text.endPlan} hint={text.endHint} checked={endPlan} onChange={(event) => setWantsEnd(event.target.checked)} />
      )}
      <p className="text-sm text-ink-muted">{text.bank}</p>
    </ChangeForm>
  );
}
