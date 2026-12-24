"use client";

import { useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { convert, type CatalogueArea } from "@shared/catalogue/localities.mjs";
import { Badge } from "@/components/badge";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { TextField } from "@/components/field";
import { Message } from "@/components/message";
import { en } from "@/text/en";
import { saveArea } from "./api";
import { planImport, type ImportPlan } from "./catalogue";

const text = en.import;

/** Shows what a file would change, then saves towns first and places after. */
export function ImportDialog({ online, onClose }: { online: CatalogueArea[]; onClose: () => void }) {
  const queries = useQueryClient();
  const [problems, setProblems] = useState<string[]>([]);
  const [plan, setPlan] = useState<ImportPlan | null>(null);
  const [done, setDone] = useState(0);
  const [isSaving, setIsSaving] = useState(false);

  const areas: CatalogueArea[] = plan ? [...plan.zones, ...plan.localities.map(({ area }) => area)] : [];
  const fresh = plan?.localities.filter(({ isNew }) => isNew).length ?? 0;

  async function read(file: File | undefined) {
    if (!file) return;
    const result = convert(await file.text());
    setDone(0);
    setProblems(result.problems);
    setPlan(result.problems.length > 0 ? null : planImport(result.areas, online));
  }

  async function save(reason: string) {
    setIsSaving(true);
    try {
      // One after the other: each save raises the same version number. After an
      // error the next attempt continues where this one stopped.
      for (let index = done; index < areas.length; index += 1) {
        await saveArea(areas[index]!, reason);
        setDone(index + 1);
      }
    } finally {
      setIsSaving(false);
      await queries.invalidateQueries({ queryKey: ["service_areas"] });
    }
  }

  return (
    <Dialog title={text.title} onClose={isSaving ? () => undefined : onClose}>
      <ChangeForm
        onClose={onClose}
        canSave={areas.length > 0}
        saveLabel={text.save(areas.length - done)}
        savedNotice={text.saved}
        onSave={save}
      >
        <p>{text.intro}</p>
        <TextField
          label={text.file}
          type="file"
          accept=".csv,text/csv"
          disabled={isSaving}
          onChange={(event) => void read(event.target.files?.[0])}
        />
        {problems.length > 0 && (
          <Message kind="error">
            {text.problems}
            <ul className="mt-2 max-h-60 list-disc overflow-y-auto pl-5">
              {problems.map((problem) => (
                <li key={problem}>{problem}</li>
              ))}
            </ul>
          </Message>
        )}
        {plan && areas.length === 0 && <Message kind="info">{text.nothing}</Message>}
        {plan && areas.length > 0 && (
          <div className="flex flex-col gap-3">
            <p className="font-semibold">
              {text.summary(fresh, plan.localities.length - fresh, plan.unchanged)}{" "}
              {plan.zones.length > 0 && text.zones(plan.zones.map((zone) => zone.name.en).join(", "))}
            </p>
            <ul className="max-h-60 divide-y divide-border overflow-y-auto rounded-lg border border-border">
              {plan.localities.map(({ area, isNew }) => (
                <li key={area.id} className="flex items-center justify-between gap-3 px-4 py-2">
                  <span>
                    {area.name.en} <span lang="hi" className="text-ink-muted">{area.name.hi}</span>
                  </span>
                  <Badge kind={isNew ? "success" : "info"}>{isNew ? text.isNew : text.isChanged}</Badge>
                </li>
              ))}
            </ul>
            <p className="text-sm text-ink-muted">{text.kept}</p>
          </div>
        )}
        {isSaving && <p role="status">{text.progress(done, areas.length)}</p>}
        {!isSaving && done > 0 && done < areas.length && <Message kind="warning">{text.stopped(done)}</Message>}
      </ChangeForm>
    </Dialog>
  );
}
