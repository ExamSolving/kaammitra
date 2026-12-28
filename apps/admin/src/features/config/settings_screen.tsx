"use client";

import { useState, type ReactNode } from "react";
import defaultLimits from "@shared/contracts/default_limits.json";
import { Button } from "@/components/button";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea, TextField } from "@/components/field";
import { Message } from "@/components/message";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { errorMessage } from "@/lib/error_message";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { useSaveSettings, useSettings } from "./api";
import { forceUpdate, isHigher, isPhone, isVersion, settingsChange, type Settings } from "./settings";

const text = en.settings;

export function SettingsScreen() {
  const settings = useSettings(can(useStaff().role, "config.edit"));
  return (
    <Page title={text.title} intro={text.intro} permission="config.edit">
      {settings.isError && (
        <Message kind="error">
          {errorMessage(settings.error)}{" "}
          <button type="button" className="font-semibold underline" onClick={() => void settings.refetch()}>
            {en.retry}
          </button>
        </Message>
      )}
      {settings.isPending && <p className="text-ink-muted">{en.loading}</p>}
      {/* A new key starts the form again with the values that were just saved. */}
      {settings.data && <SettingsForm key={settings.dataUpdatedAt} saved={settings.data} />}
    </Page>
  );
}

const Section = ({ title, children }: { title: string; children: ReactNode }) => (
  <section className="flex flex-col gap-5 rounded-xl border border-border bg-surface p-6 shadow-card">
    <h2 className="text-xl text-navy">{title}</h2>
    {children}
  </section>
);

function SettingsForm({ saved }: { saved: Settings }) {
  const save = useSaveSettings();
  const [draft, setDraft] = useState(saved);
  const [isReviewing, setIsReviewing] = useState(false);
  const set = (values: Partial<Settings>) => setDraft({ ...draft, ...values });

  const change = settingsChange(saved, draft);
  const hasChanges = Object.keys(change).length > 0;
  const isMinTooHigh = isHigher(draft.minVersion, draft.latestVersion);
  const isNewsHalf = (draft.whatsNew.en.trim() === "") !== (draft.whatsNew.hi.trim() === "");
  const isNewVersion = draft.latestVersion !== saved.latestVersion;
  const isValid =
    isVersion(draft.minVersion) &&
    isVersion(draft.latestVersion) &&
    !isMinTooHigh &&
    !isNewsHalf &&
    isPhone(draft.supportPhone) &&
    Object.values(draft.limits).every((max) => max >= 0 && max <= 1000);

  return (
    <>
      <Section title={text.appTitle}>
        <CheckField
          label={text.maintenance}
          hint={text.maintenanceHint}
          checked={draft.maintenance}
          onChange={(event) => set({ maintenance: event.target.checked })}
        />
        <TextField
          label={text.supportPhone}
          hint={text.supportPhoneHint}
          error={isPhone(draft.supportPhone) ? null : text.phoneError}
          inputMode="tel"
          value={draft.supportPhone}
          onChange={(event) => set({ supportPhone: event.target.value.replace(/\D/g, "") })}
        />
      </Section>

      <Section title={text.updateTitle}>
        <p className="text-ink-muted">{text.updateIntro}</p>
        <div className="grid gap-5 sm:grid-cols-2">
          <TextField
            label={text.latestVersion}
            hint={text.latestVersionHint}
            error={isVersion(draft.latestVersion) ? null : text.versionError}
            value={draft.latestVersion}
            onChange={(event) => set({ latestVersion: event.target.value.trim() })}
          />
          <TextField
            label={text.minVersion}
            hint={text.minVersionHint}
            error={!isVersion(draft.minVersion) ? text.versionError : isMinTooHigh ? text.minTooHigh : null}
            value={draft.minVersion}
            onChange={(event) => set({ minVersion: event.target.value.trim() })}
          />
        </div>
        <CheckField
          label={text.force}
          hint={text.forceHint}
          disabled={!isVersion(draft.latestVersion)}
          checked={draft.minVersion === draft.latestVersion}
          onChange={(event) => set({ minVersion: forceUpdate(saved, draft, event.target.checked) })}
        />
        <div className="grid gap-5 sm:grid-cols-2">
          {(["en", "hi"] as const).map((language) => (
            <TextArea
              key={language}
              label={text.whatsNew[language]}
              hint={text.whatsNewHint}
              error={isNewsHalf && draft.whatsNew[language].trim() === "" ? text.whatsNewError : null}
              lang={language}
              rows={6}
              maxLength={1000}
              value={draft.whatsNew[language]}
              onChange={(event) => set({ whatsNew: { ...draft.whatsNew, [language]: event.target.value } })}
            />
          ))}
        </div>
        {isNewVersion && draft.whatsNew.en !== "" && draft.whatsNew.en === saved.whatsNew.en && (
          <Message kind="warning">{text.oldNews}</Message>
        )}
      </Section>

      <Section title={text.protectionTitle}>
        <SelectField
          label={text.appCheck}
          hint={text.appCheckHint}
          value={draft.appCheckMode}
          onChange={(event) => set({ appCheckMode: event.target.value as Settings["appCheckMode"] })}
        >
          {Object.entries(text.appCheckModes).map(([mode, label]) => (
            <option key={mode} value={mode}>
              {label}
            </option>
          ))}
        </SelectField>
        <div>
          <h3 className="text-lg">{text.limitsTitle}</h3>
          <p className="text-sm text-ink-muted">{text.limitsHint}</p>
        </div>
        <div className="grid gap-x-8 gap-y-4 sm:grid-cols-2 lg:grid-cols-3">
          {Object.entries(defaultLimits)
            .filter(([name]) => name in text.limits)
            .map(([name, { per }]) => (
              <TextField
                key={name}
                label={text.limits[name]!}
                hint={text.per[per as keyof typeof text.per]}
                type="number"
                min={0}
                max={1000}
                value={draft.limits[name]}
                onChange={(event) =>
                  set({ limits: { ...draft.limits, [name]: Math.trunc(Number(event.target.value)) } })
                }
              />
            ))}
        </div>
      </Section>

      <Section title={text.readOnly}>
        <dl className="grid gap-4 sm:grid-cols-2">
          <div>
            <dt className="text-ink-muted">{text.catalogueVersion}</dt>
            <dd>{saved.catalogueVersion}</dd>
          </div>
          <div>
            <dt className="text-ink-muted">{text.legalVersions}</dt>
            <dd>{text.legal(saved.legalVersions.privacy, saved.legalVersions.terms)}</dd>
          </div>
        </dl>
      </Section>

      <div className="sticky bottom-0 flex items-center justify-end gap-4 border-t border-border bg-canvas py-4">
        {!hasChanges && <p className="text-ink-muted">{text.noChanges}</p>}
        <Button disabled={!hasChanges || !isValid} onClick={() => setIsReviewing(true)}>
          {text.review}
        </Button>
      </div>

      {isReviewing && (
        <Dialog title={text.confirmTitle} onClose={() => setIsReviewing(false)}>
          <ChangeForm
            onClose={() => setIsReviewing(false)}
            savedNotice={text.saved}
            isDanger={(!saved.maintenance && draft.maintenance) || isHigher(draft.minVersion, saved.minVersion)}
            onSave={(reason) => save(change, reason)}
          >
            <Review before={saved} after={draft} />
          </ChangeForm>
        </Dialog>
      )}
    </>
  );
}

function Review({ before, after }: { before: Settings; after: Settings }) {
  const rows: [string, string, string][] = [
    [text.maintenance, before.maintenance ? text.on : text.off, after.maintenance ? text.on : text.off],
    [text.latestVersion, before.latestVersion, after.latestVersion],
    [text.minVersion, before.minVersion, after.minVersion],
    [text.whatsNew.en, before.whatsNew.en || text.none, after.whatsNew.en || text.none],
    [text.whatsNew.hi, before.whatsNew.hi || text.none, after.whatsNew.hi || text.none],
    [text.supportPhone, before.supportPhone || text.none, after.supportPhone || text.none],
    [text.appCheck, text.appCheckModes[before.appCheckMode], text.appCheckModes[after.appCheckMode]],
    ...Object.keys(before.limits).map((name): [string, string, string] => [
      text.limits[name] ?? name,
      String(before.limits[name]),
      String(after.limits[name]),
    ]),
  ];
  return (
    <ul className="divide-y divide-border rounded-lg border border-border">
      {rows
        .filter(([, old, now]) => old !== now)
        .map(([label, old, now]) => (
          <li key={label} className="flex flex-wrap justify-between gap-x-4 px-4 py-2">
            <span className="font-medium">{label}</span>
            <span className="whitespace-pre-line">
              <del className="text-ink-muted">{old}</del> → {now}
            </span>
          </li>
        ))}
    </ul>
  );
}
