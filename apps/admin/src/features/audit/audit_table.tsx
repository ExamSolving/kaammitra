import { DataTable, type Column } from "@/components/data_table";
import { formatDateTime } from "@/lib/format";
import { en } from "@/text/en";
import type { AuditEntry } from "./api";
import { changesOf } from "./changes";

const text = en.audit;

interface AuditTableProps {
  entries: AuditEntry[] | undefined;
  error?: unknown;
  onRetry?: () => void;
  /** Shows every entry about one record. */
  onTarget?: (targetId: string) => void;
}

export function AuditTable({ entries, error, onRetry, onTarget }: AuditTableProps) {
  const columns: Column<AuditEntry>[] = [
    { header: text.when, cell: ({ at }) => <span className="whitespace-nowrap">{formatDateTime(at)}</span> },
    { header: text.who, cell: ({ actorName }) => actorName },
    { header: text.what, cell: ({ action }) => text.actions[action] ?? action },
    {
      header: text.target,
      cell: ({ targetId }) =>
        onTarget ? (
          <button type="button" className="text-left break-all text-primary underline" onClick={() => onTarget(targetId)}>
            {targetId}
          </button>
        ) : (
          <span className="break-all">{targetId}</span>
        ),
    },
    { header: text.reason, cell: ({ reason }) => reason, className: "min-w-40" },
    { header: text.changes, cell: (entry) => <Changes entry={entry} />, className: "min-w-40" },
  ];
  return (
    <DataTable
      caption={text.title}
      columns={columns}
      rows={entries}
      rowKey={(entry) => entry.id}
      empty={text.empty}
      error={error}
      onRetry={onRetry}
    />
  );
}

function Changes({ entry }: { entry: AuditEntry }) {
  const changes = changesOf(entry.before, entry.after);
  if (changes.length === 0) return "–";
  return (
    <details>
      <summary className="text-primary">
        {text.show} ({changes.length})
      </summary>
      <dl className="mt-2 space-y-2 text-sm">
        {changes.map(({ field, before, after }) => (
          <div key={field}>
            <dt className="text-ink-muted">{field}</dt>
            <dd>
              <del className="text-error">{before || text.nothing}</del> → <ins className="text-success no-underline">{after || text.nothing}</ins>
            </dd>
          </div>
        ))}
      </dl>
    </details>
  );
}
