"use client";

import { useState } from "react";
import { slug } from "@shared/catalogue/localities.mjs";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea, TextField } from "@/components/field";
import { en } from "@/text/en";
import { useSaveService, withoutMarker } from "./api";
import { splitWords, type Service, type Stored } from "./catalogue";
import { isNameComplete, NameFields } from "./name_fields";

const text = en.services;

export function ServiceDialog({
  service,
  others,
  onClose,
}: {
  /** Null for a new service. */
  service: Stored<Service> | null;
  others: Service[];
  onClose: () => void;
}) {
  const save = useSaveService();
  const [name, setName] = useState(service?.name ?? { en: "", hi: "" });
  const [iconKey, setIconKey] = useState(service?.iconKey ?? "other");
  const [words, setWords] = useState(service?.keywords.join(", ") ?? "");
  const [order, setOrder] = useState(
    String(service?.sortOrder ?? Math.max(0, ...others.map((other) => other.sortOrder)) + 1),
  );
  const [isActive, setIsActive] = useState(service?.isActive ?? true);

  // The ID is permanent, so a later change of the name does not touch it.
  const id = service?.id ?? slug(name.en);
  const isTaken = !service && others.some((other) => other.id === id);
  const canSave = isNameComplete(name) && id.length >= 3 && !isTaken && /^\d{1,3}$/.test(order);

  return (
    <Dialog title={service ? text.editTitle : text.add} onClose={onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={canSave}
        savedNotice={en.catalogue.saved}
        onSave={(reason) =>
          save(
            {
              commonProblems: [],
              ...(service && withoutMarker(service)),
              id,
              name,
              iconKey,
              keywords: splitWords(words),
              sortOrder: Number(order),
              isActive,
            },
            reason,
          )
        }
      >
        <NameFields value={name} onChange={setName} maxLength={40} error={isTaken ? text.idTaken : null} />
        <TextArea label={text.words} hint={text.wordsHint} value={words} onChange={(event) => setWords(event.target.value)} />
        <div className="grid gap-5 sm:grid-cols-2">
          <SelectField label={text.icon} value={iconKey} onChange={(event) => setIconKey(event.target.value)}>
            {Object.entries({ [iconKey]: iconKey, ...text.icons }).map(([key, label]) => (
              <option key={key} value={key}>
                {label}
              </option>
            ))}
          </SelectField>
          <TextField
            label={text.order}
            hint={text.orderHint}
            inputMode="numeric"
            required
            value={order}
            onChange={(event) => setOrder(event.target.value.replace(/\D/g, ""))}
          />
        </div>
        <CheckField
          label={en.catalogue.isActive}
          hint={en.catalogue.activeHint}
          checked={isActive}
          onChange={(event) => setIsActive(event.target.checked)}
        />
      </ChangeForm>
    </Dialog>
  );
}
