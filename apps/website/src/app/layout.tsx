import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import type { ReactNode } from "react";
import { Frame } from "@/components/frame";
import { isEmulator } from "@/lib/firebase";
import { LanguageProvider } from "@/text/text";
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
  title: { default: "KaamMitra · कामगारों के प्लान", template: "%s · KaamMitra" },
  description: "KaamMitra के कामगारों के लिए प्लान और सुरक्षित पेमेंट",
  // Opens for search engines together with real payments (M19).
  robots: { index: false, follow: false },
};
export const viewport: Viewport = { themeColor: "#022366" };

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="hi" className={`${hind.variable} ${hindDevanagari.variable} ${anek.variable}`}>
      <body>
        {isEmulator && (
          <p className="bg-warning-soft px-4 py-1 text-center text-sm text-warning-text">
            जाँच मोड: असली पैसा नहीं कटता · Test mode: no real money is taken
          </p>
        )}
        <LanguageProvider>
          <Frame>{children}</Frame>
        </LanguageProvider>
      </body>
    </html>
  );
}
