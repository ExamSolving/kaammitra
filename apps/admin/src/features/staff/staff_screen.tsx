"use client";

import { useState } from "react";
import { Badge, type BadgeKind } from "@/components/badge";
import { Button } from "@/components/button";
import { DataTable, type Column } from "@/components/data_table";
import { Page } from "@/components/page";
import { useAreas } from "@/features/catalogue/api";
import { useStaff } from "@/features/staff_auth/session";
import { formatDateTime } from "@/lib/format";
import { can } from "@/lib/permissions";
import { en } from "@/text/en";
import { useStaffList, type StaffAction, type StaffMember, type StaffStatus } from "./api";
import { AccessDialog, ActionDialog } from "./staff_dialogs";

const text = en.staff;
type Action = StaffAction | "resend";
type Open = { kind: "access"; member: StaffMember | null } | { kind: Action; member: StaffMember } | null;

const STATUS: Record<StaffStatus, { badge: BadgeKind; actions: Action[] }> = {
  invited: { badge: "warning", actions: ["resend", "disable"] },
  active: { badge: "success", actions: ["reset_second_factor", "disable"] },
  disabled: { badge: "neutral", actions: ["enable"] },
};

export function StaffScreen() {
  const me = useStaff();
  const isAllowed = can(me.role, "staff.manage");
  const staff = useStaffList(isAllowed);
  const areas = useAreas(isAllowed);
  const [open, setOpen] = useState<Open>(null);
  const zones = areas.data?.zones ?? [];
  const close = () => setOpen(null);

  const columns: Column<StaffMember>[] = [
    {
      header: text.name,
      cell: (member) => (
        <>
          <span className="font-semibold">{member.displayName}</span>
          <span className="block break-all text-ink-muted">{member.email}</span>
        </>
      ),
    },
    { header: text.role, cell: ({ role }) => en.roles[role] },
    {
      header: text.zones,
      cell: ({ zoneIds }) =>
        zoneIds.map((id) => zones.find((zone) => zone.id === id)?.name.en ?? id).join(", ") || text.allZones,
    },
    {
      header: en.catalogue.status,
      cell: ({ status }) => <Badge kind={STATUS[status].badge}>{text.status[status]}</Badge>,
    },
    { header: text.lastLogin, cell: ({ lastLoginAt }) => (lastLoginAt ? formatDateTime(lastLoginAt) : text.never) },
    {
      header: en.edit,
      cell: (member) =>
        // Nobody can change their own access; the backend refuses it too.
        member.uid === me.uid ? (
          <span className="px-4 text-ink-muted">{en.you}</span>
        ) : (
          <div className="-my-1.5 flex">
            {member.status !== "disabled" && (
              <Button kind="quiet" className="px-3!" onClick={() => setOpen({ kind: "access", member })}>
                {en.edit}
              </Button>
            )}
            {STATUS[member.status].actions.map((action) => (
              <Button
                key={action}
                kind="quiet"
                className={`px-3! ${action === "disable" ? "text-error!" : ""}`}
                onClick={() => setOpen({ kind: action, member })}
              >
                {text.actions[action].label}
              </Button>
            ))}
          </div>
        ),
    },
  ];

  return (
    <Page
      title={text.title}
      intro={text.intro}
      permission="staff.manage"
      actions={<Button onClick={() => setOpen({ kind: "access", member: null })}>{text.invite}</Button>}
    >
      <DataTable
        caption={text.title}
        columns={columns}
        rows={staff.data}
        rowKey={(member) => member.uid}
        empty={text.empty}
        error={staff.error}
        onRetry={() => void staff.refetch()}
      />
      {open?.kind === "access" && <AccessDialog member={open.member} zones={zones} onClose={close} />}
      {open && open.kind !== "access" && <ActionDialog action={open.kind} member={open.member} onClose={close} />}
    </Page>
  );
}
