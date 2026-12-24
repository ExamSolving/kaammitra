"use client";

import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from "react";

const NoticeContext = createContext<(message: string) => void>(() => undefined);

/** Shows a short message after something has been saved. */
export const useNotice = () => useContext(NoticeContext);

export function NoticeProvider({ children }: { children: ReactNode }) {
  const [notice, setNotice] = useState<{ message: string } | null>(null);
  const show = useCallback((message: string) => setNotice({ message }), []);

  useEffect(() => {
    if (!notice) return;
    const timer = setTimeout(() => setNotice(null), 6000);
    return () => clearTimeout(timer);
  }, [notice]);

  return (
    <NoticeContext value={show}>
      {children}
      <div role="status" className="pointer-events-none fixed inset-x-4 bottom-6 z-50 flex justify-center">
        {notice && (
          <p className="rounded-lg bg-navy px-5 py-3 text-white shadow-dialog">{notice.message}</p>
        )}
      </div>
    </NoticeContext>
  );
}
