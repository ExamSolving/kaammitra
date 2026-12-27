"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { TextField } from "@/components/field";
import { Message } from "@/components/message";
import { en } from "@/text/en";
import { usePlanActions } from "./api";
import { RULES } from "./plan";

const text = en.plans;

export function SwitchDialog({ isOn, onClose }: { isOn: boolean; onClose: () => void }) {
  const { turn } = usePlanActions();
  const [days, setDays] = useState("30");
  const isValid = isOn || (/^\d{1,3}$/.test(days) && Number(days) <= RULES.maxTrialDays);
  return (
    <Dialog title={isOn ? text.turnOffTitle : text.turnOnTitle} onClose={onClose}>
      <ChangeForm
        isDanger
        onClose={onClose}
        canSave={isValid}
        saveLabel={isOn ? text.turnOff : text.turnOn}
        savedNotice={isOn ? text.switchedOff : text.switchedOn}
        onSave={(reason) => turn(isOn ? { isOn: false, reason } : { isOn: true, trialDays: Number(days), reason })}
      >
        <p>{isOn ? text.turnOffText : text.turnOnText}</p>
        {!isOn && (
          <>
            <Message kind="warning">{text.gate}</Message>
            <TextField
              label={text.trialDays}
              hint={text.trialHint}
              error={isValid ? null : text.most(RULES.maxTrialDays)}
              inputMode="numeric"
              value={days}
              onChange={(event) => setDays(event.target.value.replace(/\D/g, ""))}
            />
          </>
        )}
      </ChangeForm>
    </Dialog>
  );
}
