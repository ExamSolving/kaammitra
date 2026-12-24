"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useState, type ReactNode } from "react";
import { SessionProvider } from "@/features/staff_auth/session";
import { toAppError } from "@/lib/backend";
import { NoticeProvider } from "./notice";

export function Providers({ children }: { children: ReactNode }) {
  const [client] = useState(
    () =>
      new QueryClient({
        defaultOptions: {
          queries: {
            // Every read costs money, so data is reused for five minutes.
            staleTime: 5 * 60 * 1000,
            refetchOnWindowFocus: false,
            retry: (count, error) => count < 2 && toAppError(error).code === "offline",
          },
        },
      }),
  );
  return (
    <QueryClientProvider client={client}>
      <NoticeProvider>
        <SessionProvider>{children}</SessionProvider>
      </NoticeProvider>
    </QueryClientProvider>
  );
}
