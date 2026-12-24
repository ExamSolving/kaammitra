"use client";

import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { Button } from "@/components/button";
import { SelectField, TextField } from "@/components/field";
import { Page } from "@/components/page";
import { useStaffList } from "@/features/staff/api";
import { useStaff } from "@/features/staff_auth/session";
import { can, seesWholeAuditLog } from "@/lib/permissions";
import { en } from "@/text/en";
import { useAuditLog, type AuditFilter } from "./api";
import { AuditTable } from "./audit_table";

const text = en.audit;

/** The filters are part of the address, so a view can be sent to a colleague. */
export function AuditScreen() {
  const me = useStaff();
  const router = useRouter();
  const path = usePathname();
  const params = useSearchParams();
  const seesEveryone = seesWholeAuditLog(me.role);
  const staff = useStaffList(can(me.role, "staff.manage"));

  const filter: AuditFilter = {
    // Moderators may read only their own entries, so the query must ask for them.
    actorId: seesEveryone ? (params.get("actorId") ?? "") : me.uid,
    targetId: params.get("targetId") ?? "",
    from: params.get("from") ?? "",
    to: params.get("to") ?? "",
  };
  const log = useAuditLog(filter);

  const change = (name: keyof AuditFilter, value: string) => {
    const next = new URLSearchParams(params);
    if (value) next.set(name, value);
    else next.delete(name);
    router.replace(next.size > 0 ? `${path}?${next}` : path, { scroll: false });
  };

  const people = staff.data ?? [{ uid: me.uid, displayName: text.onlyMe }];
  return (
    <Page title={text.title} intro={seesEveryone ? text.intro : text.introOwn} permission="audit.view">
      <div className="grid items-end gap-4 sm:grid-cols-2 lg:grid-cols-[1fr_1.5fr_1fr_1fr_auto]">
        {seesEveryone && (
          <SelectField label={text.who} value={filter.actorId} onChange={(event) => change("actorId", event.target.value)}>
            <option value="">{text.everyone}</option>
            {people.map(({ uid, displayName }) => (
              <option key={uid} value={uid}>
                {displayName}
              </option>
            ))}
          </SelectField>
        )}
        <TextField
          // A new key puts a clicked record into the box.
          key={filter.targetId}
          label={text.targetFilter}
          defaultValue={filter.targetId}
          onBlur={(event) => change("targetId", event.target.value.trim())}
          onKeyDown={(event) => event.key === "Enter" && event.currentTarget.blur()}
        />
        <TextField label={text.from} type="date" value={filter.from} onChange={(event) => change("from", event.target.value)} />
        <TextField label={text.to} type="date" value={filter.to} onChange={(event) => change("to", event.target.value)} />
        <Button kind="quiet" disabled={params.size === 0} onClick={() => router.replace(path, { scroll: false })}>
          {text.clear}
        </Button>
      </div>
      <AuditTable
        entries={log.data}
        error={log.error}
        onRetry={() => void log.refetch()}
        onTarget={(targetId) => change("targetId", targetId)}
      />
      {log.hasNextPage && (
        <Button kind="secondary" className="self-center" isBusy={log.isFetchingNextPage} onClick={() => void log.fetchNextPage()}>
          {en.loadMore}
        </Button>
      )}
    </Page>
  );
}
