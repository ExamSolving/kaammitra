"use client";

import { useState } from "react";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { SelectField, TextField } from "@/components/field";
import { useNotice } from "@/components/notice";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { useNames } from "@/features/workers/names";
import { looksAfter } from "@/features/workers/worker";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { ALL_ZONES, STAT_FIELDS, sumUp, useStats, useStatsCall, type DayStats } from "./api";

const text = en.statistics;

export function StatisticsScreen() {
  return (
    <Page title={text.title} intro={text.intro} permission="analytics.view">
      <Statistics />
    </Page>
  );
}

function Statistics() {
  const me = useStaff();
  const names = useNames();
  const notify = useNotice();
  const { refresh, download } = useStatsCall();
  const seesAll = me.zoneIds.length === 0;
  const [chosen, setChosen] = useState("");
  const zoneId = chosen || (seesAll ? ALL_ZONES : (me.zoneIds[0] ?? ALL_ZONES));
  const [days, setDays] = useState("30");
  const [range, setRange] = useState({ from: "", to: "" });
  const [busy, setBusy] = useState<"refresh" | "download" | null>(null);
  const list = useStats(zoneId, Number(days));
  const total = list.data && sumUp(list.data);

  const run = async (name: "refresh" | "download", action: () => Promise<void>, notice: string) => {
    setBusy(name);
    try {
      await action();
      notify(notice);
    } catch (error) {
      notify(errorMessage(error));
    }
    setBusy(null);
  };

  const columns: Column<DayStats>[] = [
    { header: text.day, cell: ({ date }) => <span className="font-medium whitespace-nowrap">{date}</span> },
    ...STAT_FIELDS.map((field): Column<DayStats> => ({ header: text.fields[field], cell: (day) => day[field] ?? "–" })),
  ];
  return (
    <>
      <div className="flex flex-wrap items-end gap-4">
        <div className="w-56">
          <SelectField label={text.town} value={zoneId} onChange={(event) => setChosen(event.target.value)}>
            {seesAll && <option value={ALL_ZONES}>{text.allTowns}</option>}
            {names.zones
              .filter(({ id }) => looksAfter(me, id))
              .map(({ id, name }) => (
                <option key={id} value={id}>
                  {name.en}
                </option>
              ))}
          </SelectField>
        </div>
        <div className="w-44">
          <SelectField label={text.time} value={days} onChange={(event) => setDays(event.target.value)}>
            {["7", "30", "90"].map((item) => (
              <option key={item} value={item}>
                {text.lastDays(item)}
              </option>
            ))}
          </SelectField>
        </div>
        <Button
          kind="secondary"
          isBusy={busy === "refresh"}
          onClick={() => void run("refresh", refresh, text.refreshed)}
        >
          {text.refresh}
        </Button>
        <p className="text-sm text-ink-muted">{text.countedAt(formatDateTime(list.data?.[0]?.updatedAt ?? null))}</p>
      </div>

      {total && (
        <dl className="grid gap-3 sm:grid-cols-3 lg:grid-cols-5">
          {STAT_FIELDS.map((field) => (
            <div key={field} className="rounded-xl border border-border bg-surface p-4 shadow-card">
              <dt className="text-sm text-ink-muted">{text.fields[field]}</dt>
              <dd className="font-display text-3xl font-semibold text-navy">{total[field] ?? "–"}</dd>
            </div>
          ))}
        </dl>
      )}
      <DataTable
        caption={text.title}
        columns={columns}
        rows={list.data}
        rowKey={({ date }) => date}
        empty={text.empty}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
      <p className="max-w-2xl text-sm text-ink-muted">{text.explain}</p>

      {can(me.role, "reports.export") && (
        <section className="flex flex-wrap items-end gap-4 border-t border-border pt-5">
          <TextField label={text.from} type="date" value={range.from} onChange={(event) => setRange({ ...range, from: event.target.value })} />
          <TextField label={text.to} type="date" value={range.to} onChange={(event) => setRange({ ...range, to: event.target.value })} />
          <Button
            kind="secondary"
            isBusy={busy === "download"}
            disabled={!range.from || !range.to || range.from > range.to}
            onClick={() => void run("download", () => download(range.from, range.to, zoneId), text.downloaded)}
          >
            {text.download}
          </Button>
        </section>
      )}
    </>
  );
}
