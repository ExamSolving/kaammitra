"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { Message } from "@/components/message";
import { useNotice } from "@/components/notice";
import { Page } from "@/components/page";
import { Fact, Panel } from "@/components/panel";
import { PhoneLink } from "@/components/phone_link";
import { Tabs } from "@/components/tabs";
import { useStaff } from "@/features/staff_auth/session";
import { looksAfter, photoUrl } from "@/features/workers/worker";
import { errorMessage } from "@/lib/error_message";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useReport, useReports, useReportsAbout, useResolveReport } from "./api";
import { CloseDialog } from "./close_dialog";
import { byUrgency, type Report } from "./report";

const text = en.reports;
const STATUS: Record<Report["status"], BadgeKind> = {
  open: "warning",
  in_review: "info",
  resolved: "success",
  dismissed: "neutral",
};
const LINK = "font-semibold text-primary underline";
const name = (value: string) => value || en.formerUser;

export function ReportsScreen() {
  const params = useSearchParams();
  const id = params.get("id");
  const tab = params.get("tab") === "closed" ? "closed" : "open";
  return (
    <Page title={text.title} intro={text.intro} permission="reports.resolve">
      {id ? (
        <ReportDetail key={id} id={id} />
      ) : (
        <>
          <Tabs label={text.title} names={text.tabs} current={tab} href={(item) => `/reports?tab=${item}`} />
          <ReportList key={tab} isClosed={tab === "closed"} />
        </>
      )}
    </Page>
  );
}

const ReportLink = ({ report }: { report: Report }) => (
  <Link href={`/reports?id=${encodeURIComponent(report.id)}`} className={LINK}>
    {text.reasons[report.reasonCode] ?? report.reasonCode}
  </Link>
);

const COLUMNS: Column<Report>[] = [
  {
    header: text.reason,
    cell: (report) => (
      <>
        <ReportLink report={report} />{" "}
        {report.isUrgent && !report.isClosed && <Badge kind="error">{text.urgent}</Badge>}
      </>
    ),
  },
  { header: text.about, cell: ({ reportedName, reportedRole }) => `${name(reportedName)} (${text.roles[reportedRole]})` },
  { header: text.by, cell: ({ reporterName }) => name(reporterName) },
  { header: text.date, cell: ({ createdAt }) => <span className="whitespace-nowrap">{formatDateTime(createdAt)}</span> },
  {
    header: text.state,
    cell: ({ status, assignedTo }) => (
      <>
        <Badge kind={STATUS[status]}>{text.status[status]}</Badge>
        {assignedTo && <span className="block text-sm text-ink-muted">{assignedTo}</span>}
      </>
    ),
  },
];

function ReportList({ isClosed }: { isClosed: boolean }) {
  const me = useStaff();
  const list = useReports(isClosed);
  const mine = list.data?.filter(({ zoneId }) => looksAfter(me, zoneId));
  return (
    <DataTable
      caption={text.title}
      columns={COLUMNS}
      rows={isClosed ? mine : mine?.sort(byUrgency)}
      rowKey={({ id }) => id}
      empty={isClosed ? text.emptyClosed : text.empty}
      error={list.error}
      onRetry={() => void list.refetch()}
    />
  );
}

export function ReportDetail({ id }: { id: string }) {
  const me = useStaff();
  const notify = useNotice();
  const resolve = useResolveReport();
  const { data: report, error } = useReport(id);
  const about = useReportsAbout(report?.reportedUserId);
  const [isClosing, setIsClosing] = useState(false);
  const [isTaking, setIsTaking] = useState(false);

  if (error) return <Message kind="error">{errorMessage(error)}</Message>;
  if (report === undefined) return <p aria-busy>{en.loading}</p>;
  if (!report) return <Message kind="warning">{en.errors["not-found"]}</Message>;

  const isMine = looksAfter(me, report.zoneId);
  const others = about.data?.filter((item) => item.id !== id) ?? [];
  const take = async () => {
    setIsTaking(true);
    try {
      await resolve({ action: "take", reportId: id });
    } catch (failure) {
      notify(errorMessage(failure));
    }
    setIsTaking(false);
  };

  return (
    <div className="flex flex-col gap-6">
      <div className="flex flex-wrap items-center gap-3">
        <h2 className="text-2xl text-navy">{text.reasons[report.reasonCode] ?? report.reasonCode}</h2>
        {report.isUrgent && <Badge kind="error">{text.urgent}</Badge>}
        <Badge kind={STATUS[report.status]}>{text.status[report.status]}</Badge>
        {!report.isClosed && isMine && (
          <div className="ml-auto flex gap-2">
            {report.status === "open" && (
              <Button kind="secondary" isBusy={isTaking} onClick={() => void take()}>
                {text.take}
              </Button>
            )}
            <Button onClick={() => setIsClosing(true)}>{text.close}</Button>
          </div>
        )}
      </div>
      {report.isUrgent && !report.isClosed && <Message kind="warning">{text.urgentHint}</Message>}
      {!isMine && <Message kind="warning">{text.otherTown}</Message>}

      <div className="grid gap-6 lg:grid-cols-2">
        <Panel title={text.people}>
          <Fact label={text.by}>
            {name(report.reporterName)} <PhoneLink phone={report.reporterPhone} />
          </Fact>
          <Fact label={text.about}>
            <Link
              href={`/${report.reportedRole === "worker" ? "workers" : "customers"}?id=${encodeURIComponent(report.reportedUserId)}`}
              className={LINK}
            >
              {name(report.reportedName)}
            </Link>{" "}
            <PhoneLink phone={report.reportedPhone} />
          </Fact>
          <Fact label={text.privacy}>{text.privacyHint}</Fact>
        </Panel>
        <Panel title={text.what}>
          <Fact label={text.target}>
            {report.targetType === "job" ? (
              <Link href={`/jobs?id=${encodeURIComponent(report.targetId)}`} className={LINK}>
                {text.targets.job}
              </Link>
            ) : (
              text.targets[report.targetType]
            )}
            <span className="block text-sm break-all text-ink-muted">{report.targetId}</span>
          </Fact>
          <Fact label={text.date}>{formatDateTime(report.createdAt)}</Fact>
          {report.quote && <Fact label={text.quote}>{report.quote}</Fact>}
          <Fact label={text.details}>{report.details || "–"}</Fact>
          {report.assignedTo && <Fact label={text.assignedTo}>{report.assignedTo}</Fact>}
          {report.outcome && <Fact label={text.outcome}>{text.outcomes[report.outcome] ?? report.outcome}</Fact>}
        </Panel>
      </div>

      {report.photoPaths.length > 0 && (
        <ul className="flex flex-wrap gap-3">
          {report.photoPaths.map((path) => (
            <li key={path}>
              <a href={photoUrl(path)} target="_blank" rel="noreferrer">
                <img
                  src={photoUrl(path.replace(/\.jpg$/, "_thumb.jpg"))}
                  alt={text.photo}
                  className="size-32 rounded-xl bg-canvas object-cover"
                />
              </a>
            </li>
          ))}
        </ul>
      )}

      <section className="flex flex-col gap-3">
        <h3 className="text-xl text-navy">{text.others}</h3>
        <DataTable
          caption={text.others}
          columns={COLUMNS}
          rows={about.data && others}
          rowKey={(item) => item.id}
          empty={text.noOthers}
          error={about.error}
        />
      </section>
      <Link href="/reports" className="font-semibold text-primary">
        ← {text.back}
      </Link>
      {isClosing && <CloseDialog reportId={id} onClose={() => setIsClosing(false)} />}
    </div>
  );
}
