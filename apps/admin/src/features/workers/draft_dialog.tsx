"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea, TextField } from "@/components/field";
import { useStaff } from "@/features/staff_auth/session";
import { en } from "@/text/en";
import { useWorkerActions, type Draft } from "./api";
import { draftPayload, EMPTY_DRAFT, isPrice, type DraftForm } from "./draft";
import { useNames } from "./names";
import { looksAfter, parseMobile } from "./worker";

const text = en.workers;
const MAX_SERVICES = 3;

const toggle = (list: string[], item: string) =>
  list.includes(item) ? list.filter((other) => other !== item) : [...list, item];

export function DraftDialog({ draft, onClose }: { draft: Draft | null; onClose: () => void }) {
  const staff = useStaff();
  const names = useNames();
  const { saveDraft } = useWorkerActions();
  const [form, setForm] = useState<DraftForm>(draft?.form ?? EMPTY_DRAFT);
  const change = (changes: Partial<DraftForm>) => setForm({ ...form, ...changes });
  const payload = draftPayload(form);
  const priceError = (value: string) => (isPrice(value) ? null : text.rupeesError);

  return (
    <Dialog title={draft ? text.editDraft : text.prepare} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={payload !== null}
        savedNotice={text.draftSaved}
        onClose={onClose}
        onSave={async () => {
          if (payload) await saveDraft(payload);
        }}
      >
        <p className="text-ink-muted">{text.prepareIntro}</p>
        <div className="grid gap-5 sm:grid-cols-2">
          <TextField
            label={text.mobile}
            hint={text.mobileHint}
            error={form.phone.length >= 10 && !parseMobile(form.phone) ? text.mobileError : null}
            type="tel"
            autoComplete="off"
            disabled={!!draft}
            maxLength={16}
            value={form.phone}
            onChange={(event) => change({ phone: event.target.value })}
          />
          <TextField
            label={text.name}
            autoComplete="off"
            maxLength={60}
            value={form.displayName}
            onChange={(event) => change({ displayName: event.target.value })}
          />
        </div>
        <CheckField
          label={text.usesWhatsapp}
          checked={form.usesWhatsapp}
          onChange={(event) => change({ usesWhatsapp: event.target.checked })}
        />
        <fieldset>
          <legend className="mb-2 font-medium">{text.chooseServices}</legend>
          <div className="grid gap-2 sm:grid-cols-2">
            {names.services
              .filter((service) => service.isOnline && service.isActive)
              .map((service) => {
                const place = form.serviceIds.indexOf(service.id);
                return (
                  <CheckField
                    key={service.id}
                    label={place >= 0 ? `${service.name.en} (${place + 1})` : service.name.en}
                    checked={place >= 0}
                    disabled={place < 0 && form.serviceIds.length >= MAX_SERVICES}
                    onChange={() => change({ serviceIds: toggle(form.serviceIds, service.id) })}
                  />
                );
              })}
          </div>
        </fieldset>
        <fieldset>
          <legend className="mb-2 font-medium">{text.chooseLanguages}</legend>
          <div className="flex flex-wrap gap-5">
            {Object.entries(text.languageNames).map(([code, name]) => (
              <CheckField
                key={code}
                label={name}
                checked={form.languages.includes(code)}
                onChange={() => change({ languages: toggle(form.languages, code) })}
              />
            ))}
          </div>
        </fieldset>
        <div className="grid gap-5 sm:grid-cols-3">
          <TextField
            label={text.yearsLabel}
            inputMode="numeric"
            maxLength={2}
            value={form.years}
            onChange={(event) => change({ years: event.target.value })}
          />
          <TextField
            label={text.visitCharge}
            hint={text.rupees}
            error={priceError(form.visitCharge)}
            inputMode="numeric"
            maxLength={5}
            value={form.visitCharge}
            onChange={(event) => change({ visitCharge: event.target.value })}
          />
          <TextField
            label={text.startingPrice}
            hint={text.rupees}
            error={priceError(form.startingPrice)}
            inputMode="numeric"
            maxLength={5}
            value={form.startingPrice}
            onChange={(event) => change({ startingPrice: event.target.value })}
          />
        </div>
        <div className="grid gap-5 sm:grid-cols-2">
          <SelectField label={text.place} value={form.homeAreaId} onChange={(event) => change({ homeAreaId: event.target.value })}>
            <option value="">{text.chooseArea}</option>
            {names.zones
              .filter((zone) => looksAfter(staff, zone.id))
              .map((zone) => (
                <optgroup key={zone.id} label={zone.name.en}>
                  {names.localities
                    .filter((area) => area.zoneId === zone.id && area.isOnline && area.isActive)
                    .map((area) => (
                      <option key={area.id} value={area.id}>
                        {area.name.en}
                      </option>
                    ))}
                </optgroup>
              ))}
          </SelectField>
          <SelectField label={text.radiusLabel} value={form.radiusKm} onChange={(event) => change({ radiusKm: Number(event.target.value) })}>
            {[...new Set([2, 5, 10, 15, 20, form.radiusKm])]
              .sort((a, b) => a - b)
              .map((km) => (
                <option key={km} value={km}>
                  {text.km(km)}
                </option>
              ))}
          </SelectField>
        </div>
        <TextArea
          label={text.about}
          hint={text.aboutHint}
          maxLength={300}
          value={form.about}
          onChange={(event) => change({ about: event.target.value })}
        />
        <CheckField
          label={text.agreed}
          hint={text.agreedHint}
          checked={form.hasAgreed}
          onChange={(event) => change({ hasAgreed: event.target.checked })}
        />
      </ChangeForm>
    </Dialog>
  );
}

export function DeleteDraftDialog({ draft, onClose }: { draft: Draft; onClose: () => void }) {
  const { saveDraft } = useWorkerActions();
  return (
    <Dialog title={`${text.remove}: ${draft.displayName}`} onClose={onClose}>
      <ChangeForm
        isDanger
        saveLabel={text.remove}
        savedNotice={text.removed}
        onClose={onClose}
        onSave={(reason) => saveDraft({ action: "delete", phone: draft.phone, reason })}
      >
        <p>{text.removeText(draft.displayName)}</p>
      </ChangeForm>
    </Dialog>
  );
}
