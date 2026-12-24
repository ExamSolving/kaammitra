import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import type { ReactNode } from "react";
import { Providers } from "@/components/providers";
import "./globals.css";

const hind = localFont({
  variable: "--font-hind",
  src: [
    { path: "../fonts/Hind-Latin-400.woff2", weight: "400" },
    { path: "../fonts/Hind-Latin-500.woff2", weight: "500" },
    { path: "../fonts/Hind-Latin-600.woff2", weight: "600" },
  ],
});
const hindDevanagari = localFont({
  variable: "--font-hind-devanagari",
  preload: false,
  src: [
    { path: "../fonts/Hind-Devanagari-400.woff2", weight: "400" },
    { path: "../fonts/Hind-Devanagari-600.woff2", weight: "600" },
  ],
});
const anek = localFont({
  variable: "--font-anek",
  src: "../fonts/Anek-Latin-600.woff2",
  weight: "600",
});

export const metadata: Metadata = {
  title: { default: "KaamMitra Admin", template: "%s · KaamMitra Admin" },
  robots: { index: false, follow: false },
};
export const viewport: Viewport = { themeColor: "#022366" };

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={`${hind.variable} ${hindDevanagari.variable} ${anek.variable}`}>
      <body>
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
