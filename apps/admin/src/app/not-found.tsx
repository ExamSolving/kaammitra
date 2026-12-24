import Link from "next/link";
import { en } from "@/text/en";

export default function NotFound() {
  return (
    <main className="grid min-h-dvh place-content-center gap-4 text-center">
      <h1 className="text-2xl text-navy">{en.notFound}</h1>
      <Link href="/" className="font-semibold text-primary underline">
        {en.goHome}
      </Link>
    </main>
  );
}
