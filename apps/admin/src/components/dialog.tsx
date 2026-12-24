"use client";

import { useEffect, useId, useRef, type ReactNode } from "react";
import { en } from "@/text/en";
import { Icon } from "./icon";

/** The browser keeps the keyboard inside and closes it with Escape. */
export function Dialog({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();

  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    return () => dialog?.close();
  }, []);

  return (
    <dialog
      ref={ref}
      aria-labelledby={id}
      onCancel={(event) => {
        event.preventDefault();
        onClose();
      }}
      className="m-auto max-h-[90dvh] w-[min(40rem,calc(100vw-2rem))] overflow-y-auto rounded-2xl bg-surface p-0 text-ink shadow-dialog"
    >
      <header className="sticky top-0 z-10 flex items-center justify-between gap-4 border-b border-border bg-surface px-6 py-4">
        <h2 id={id} className="text-xl">
          {title}
        </h2>
        <button type="button" onClick={onClose} aria-label={en.close} className="rounded-lg p-2 hover:bg-canvas">
          <Icon name="close" />
        </button>
      </header>
      <div className="p-6">{children}</div>
    </dialog>
  );
}
