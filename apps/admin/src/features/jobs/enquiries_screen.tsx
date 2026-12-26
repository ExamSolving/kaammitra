"use client";

import { useSearchParams } from "next/navigation";
import { useState } from "react";
import { Badge } from "@/components/badge";
import { Button } from "@/components/button";
import { Page } from "@/components/page";
import { Tabs } from "@/components/tabs";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import { useEnquiries } from "./api";
import { CallDialog } from "./dialogs";
import { byWaiting, minutesSince, needsCall, type Enquiry } from "./job";
import { JobTable } from "./job_table";

const text = en.enquiries;

/** Nobody should wait for an answer without somebody of the team knowing. */
export function EnquiriesScreen() {
  const tab = useSearchParams().get("tab") === "expired" ? "expired" : "pending";
  return (
    <Page title={text.title} intro={text.intro} permission="enquiries.view">
      <Tabs label={text.title} names={text.tabs} current={tab} href={(item) => `/enquiries?tab=${item}`} />
      <EnquiryList key={tab} status={tab} />
    </Page>
  );
}

function EnquiryList({ status }: { status: "pending" | "expired" }) {
  const list = useEnquiries(status);
  const [open, setOpen] = useState<Enquiry | null>(null);
  const isPending = status === "pending";
  return (
    <>
      <JobTable
        caption={text.tabs[status]}
        rows={isPending ? list.data?.toSorted(byWaiting) : list.data}
        empty={text.empty[status]}
        error={list.error}
        onRetry={() => void list.refetch()}
        more={[
          {
            header: text.waits,
            cell: (enquiry) => (
              <>
                {isPending && <span className="block">{text.minutes(minutesSince(enquiry.createdAt))}</span>}
                {enquiry.isUrgent && <Badge kind="error">{text.urgent}</Badge>}{" "}
                {isPending && needsCall(enquiry) && <Badge kind="warning">{text.callNow}</Badge>}
                {enquiry.followedUpAt && (
                  <span className="block text-sm text-ink-muted">{text.calledAt(formatDateTime(enquiry.followedUpAt))}</span>
                )}
              </>
            ),
          },
          {
            header: text.help,
            cell: (enquiry) => (
              <Button kind="quiet" className="px-3!" onClick={() => setOpen(enquiry)}>
                {en.jobs.call}
              </Button>
            ),
          },
        ]}
      />
      {open && <CallDialog job={open} onClose={() => setOpen(null)} />}
    </>
  );
}
