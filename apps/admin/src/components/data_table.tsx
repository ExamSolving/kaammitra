import type { ReactNode } from "react";
import { errorMessage } from "@/lib/error_message";
import { en } from "@/text/en";
import { Button } from "./button";
import { Message } from "./message";

export interface Column<Row> {
  header: string;
  cell: (row: Row) => ReactNode;
  className?: string;
}

interface DataTableProps<Row> {
  /** Read by screen readers. */
  caption: string;
  columns: Column<Row>[];
  rows: Row[] | undefined;
  rowKey: (row: Row) => string;
  empty: string;
  error?: unknown;
  onRetry?: () => void;
}

/** Covers loading, empty and error, so no screen forgets them. */
export function DataTable<Row>({ caption, columns, rows, rowKey, empty, error, onRetry }: DataTableProps<Row>) {
  if (error) {
    return (
      <Message kind="error">
        <div className="flex flex-wrap items-center justify-between gap-3">
          {errorMessage(error)}
          {onRetry && (
            <Button kind="secondary" onClick={onRetry}>
              {en.retry}
            </Button>
          )}
        </div>
      </Message>
    );
  }
  return (
    <div className="overflow-x-auto rounded-xl border border-border bg-surface shadow-card">
      <table className="w-full border-collapse text-left">
        <caption className="sr-only">{caption}</caption>
        <thead>
          <tr className="border-b border-border bg-canvas text-sm text-ink-muted">
            {columns.map((column) => (
              <th key={column.header} scope="col" className="px-4 py-2.5 font-medium whitespace-nowrap">
                {column.header}
              </th>
            ))}
          </tr>
        </thead>
        <tbody aria-busy={!rows}>
          {rows?.map((row) => (
            <tr key={rowKey(row)} className="border-b border-border last:border-0 hover:bg-canvas">
              {columns.map((column) => (
                <td key={column.header} className={`px-4 py-2.5 align-top ${column.className ?? ""}`}>
                  {column.cell(row)}
                </td>
              ))}
            </tr>
          ))}
          {rows?.length === 0 && (
            <tr>
              <td colSpan={columns.length} className="px-4 py-10 text-center text-ink-muted">
                {empty}
              </td>
            </tr>
          )}
          {!rows &&
            [1, 2, 3, 4].map((line) => (
              <tr key={line} className="border-b border-border last:border-0">
                <td colSpan={columns.length} className="px-4 py-3">
                  <div className="h-5 animate-pulse rounded bg-canvas" />
                </td>
              </tr>
            ))}
        </tbody>
      </table>
    </div>
  );
}
