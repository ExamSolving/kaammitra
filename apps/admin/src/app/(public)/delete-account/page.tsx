import type { Metadata } from "next";
import { DeleteAccountForm } from "@/features/public/delete_account";
import { publicText as text } from "@/features/public/text";

export const metadata: Metadata = { title: { absolute: `${text.deleteTitle} · KaamMitra` } };

export default function DeleteAccountPage() {
  return (
    <>
      <h1 className="text-3xl text-navy">{text.deleteTitle}</h1>
      {[text.inApp, text.withoutApp].map(({ hi, en }) => (
        <div key={en}>
          <p lang="hi">{hi}</p>
          <p className="text-ink-muted">{en}</p>
        </div>
      ))}
      <DeleteAccountForm />
      <ul className="flex list-disc flex-col gap-3 pl-5">
        {text.whatHappens.map(({ hi, en }) => (
          <li key={en}>
            <p lang="hi">{hi}</p>
            <p className="text-ink-muted">{en}</p>
          </li>
        ))}
      </ul>
    </>
  );
}
