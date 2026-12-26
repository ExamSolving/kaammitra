"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { limit, orderBy, type DocumentData } from "firebase/firestore/lite";
import { useState } from "react";
import rules from "@shared/contracts/operation_rules.json";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { ChangeForm } from "@/components/change_form";
import { DataTable, type Column } from "@/components/data_table";
import { Dialog } from "@/components/dialog";
import { CheckField, SelectField, TextArea, TextField } from "@/components/field";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { Page } from "@/components/page";
import { useStaff } from "@/features/staff_auth/session";
import { useNames } from "@/features/workers/names";
import { looksAfter, parseMobile } from "@/features/workers/worker";
import { callBackend } from "@/lib/backend";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime } from "@/lib/format";
import { FRESH, readList, toDate } from "@/lib/live";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";

const text = en.news;
const { maxTitle, maxBody } = rules.broadcast;

interface News {
  id: string;
  title: string;
  body: string;
  mode: string;
  zoneIds: string[];
  status: string;
  sentCount: number;
  by: string;
  at: Date | null;
}
const toNews = (id: string, data: DocumentData): News => ({
  id,
  title: data["title"]["en"],
  body: data["body"]["en"],
  mode: data["audience"]["mode"],
  zoneIds: data["audience"]["zoneIds"] ?? [],
  status: data["status"],
  sentCount: data["sentCount"] ?? 0,
  by: data["createdBy"]?.["name"] ?? "",
  at: toDate(data["createdAt"]),
});

export function NewsScreen() {
  const me = useStaff();
  const names = useNames();
  const list = useQuery({
    queryKey: ["news"],
    ...FRESH,
    enabled: can(me.role, "broadcasts.send"),
    queryFn: () => readList("broadcasts", toNews, orderBy("createdAt", "desc"), limit(50)),
  });
  const columns: Column<News>[] = [
    {
      header: text.message,
      className: "min-w-60",
      cell: ({ title, body }) => (
        <>
          <span className="font-semibold">{title}</span>
          <span className="block text-ink-muted">{body}</span>
        </>
      ),
    },
    {
      header: text.to,
      cell: ({ mode, zoneIds }) => (
        <>
          {text.modes[mode] ?? mode}
          <span className="block text-sm text-ink-muted">
            {zoneIds.map((id) => names.zones.find((zone) => zone.id === id)?.name.en ?? id).join(", ") || text.everywhere}
          </span>
        </>
      ),
    },
    {
      header: text.state,
      cell: ({ status, sentCount }) => (
        <Badge kind={status === "sent" ? "success" : status === "failed" ? "error" : "info"}>
          {status === "sent" ? text.sentTo(sentCount) : (text.status[status] ?? status)}
        </Badge>
      ),
    },
    { header: text.by, cell: ({ by }) => by },
    { header: text.date, cell: ({ at }) => <span className="whitespace-nowrap">{formatDateTime(at)}</span> },
  ];
  return (
    <Page title={text.title} intro={text.intro} permission="broadcasts.send">
      <NewsForm />
      <DataTable
        caption={text.title}
        columns={columns}
        rows={list.data}
        rowKey={({ id }) => id}
        empty={text.empty}
        error={list.error}
        onRetry={() => void list.refetch()}
      />
    </Page>
  );
}

const EMPTY = { titleHi: "", titleEn: "", bodyHi: "", bodyEn: "" };

export function NewsForm() {
  const me = useStaff();
  const names = useNames();
  const notify = useNotice();
  const queries = useQueryClient();
  const [words, setWords] = useState(EMPTY);
  const [mode, setMode] = useState("customer");
  const [zoneIds, setZoneIds] = useState<string[]>([]);
  const [phone, setPhone] = useState("");
  const [error, setError] = useState<unknown>(null);
  const [isTesting, setIsTesting] = useState(false);
  const [isSending, setIsSending] = useState(false);
  const change = (field: keyof typeof EMPTY) => (event: { target: { value: string } }) =>
    setWords({ ...words, [field]: event.target.value });

  const zones = names.zones.filter(({ id }) => looksAfter(me, id));
  const needsHindi = [words.titleHi, words.bodyHi].some((item) => item !== "" && !/[\u0900-\u097f]/.test(item));
  const isComplete = !needsHindi && Object.values(words).every((item) => item.trim().length >= 3);
  const message = {
    title: { en: words.titleEn.trim(), hi: words.titleHi.trim() },
    body: { en: words.bodyEn.trim(), hi: words.bodyHi.trim() },
  };
  const mobile = parseMobile(phone);

  const test = async () => {
    setIsTesting(true);
    setError(null);
    try {
      await callBackend("sendBroadcast", { action: "test", ...message, phone: mobile });
      notify(text.testSent);
    } catch (failure) {
      setError(failure);
    }
    setIsTesting(false);
  };

  return (
    <section className="flex flex-col gap-4 rounded-xl border border-border bg-surface p-5 shadow-card">
      <h2 className="text-xl text-navy">{text.write}</h2>
      <div className="grid gap-4 sm:grid-cols-2">
        <TextField label={text.titleHi} maxLength={maxTitle} value={words.titleHi} onChange={change("titleHi")} error={needsHindi ? en.catalogue.needsHindi : null} />
        <TextField label={text.titleEn} maxLength={maxTitle} value={words.titleEn} onChange={change("titleEn")} />
        <TextArea label={text.bodyHi} maxLength={maxBody} value={words.bodyHi} onChange={change("bodyHi")} />
        <TextArea label={text.bodyEn} hint={text.bodyHint} maxLength={maxBody} value={words.bodyEn} onChange={change("bodyEn")} />
      </div>
      <SelectField label={text.to} value={mode} onChange={(event) => setMode(event.target.value)}>
        {Object.entries(text.modes).map(([value, label]) => (
          <option key={value} value={value}>
            {label}
          </option>
        ))}
      </SelectField>
      <fieldset>
        <legend className="font-medium">{text.towns}</legend>
        <p className="mb-2 text-sm text-ink-muted">{text.townsHint}</p>
        <div className="flex flex-wrap gap-x-6 gap-y-2">
          {zones.map(({ id, name }) => (
            <CheckField
              key={id}
              label={name.en}
              checked={zoneIds.includes(id)}
              onChange={(event) =>
                setZoneIds(event.target.checked ? [...zoneIds, id] : zoneIds.filter((item) => item !== id))
              }
            />
          ))}
        </div>
      </fieldset>
      {error !== null && <Message kind="error">{errorMessage(error)}</Message>}
      <div className="flex flex-wrap items-end gap-3 border-t border-border pt-4">
        <div className="w-60">
          <TextField label={text.testPhone} type="tel" value={phone} onChange={(event) => setPhone(event.target.value)} />
        </div>
        <Button kind="secondary" isBusy={isTesting} disabled={!isComplete || !mobile} onClick={() => void test()}>
          {text.test}
        </Button>
        <Button className="ml-auto" disabled={!isComplete} onClick={() => setIsSending(true)}>
          {text.send}
        </Button>
      </div>
      <p className="text-sm text-ink-muted">{text.testHint}</p>
      {isSending && (
        <Dialog title={text.sendTitle} onClose={() => setIsSending(false)}>
          <ChangeForm
            saveLabel={text.send}
            savedNotice={text.started}
            onSave={async (reason) => {
              await callBackend("sendBroadcast", { action: "send", ...message, mode, zoneIds, reason });
              setWords(EMPTY);
              await queries.invalidateQueries({ queryKey: ["news"] });
            }}
            onClose={() => setIsSending(false)}
          >
            <p>{text.sendIntro}</p>
            <blockquote className="border-l-4 border-border pl-4">
              <strong>{message.title.hi}</strong>
              <span className="block">{message.body.hi}</span>
              <strong className="mt-2 block">{message.title.en}</strong>
              <span className="block">{message.body.en}</span>
            </blockquote>
          </ChangeForm>
        </Dialog>
      )}
    </section>
  );
}
