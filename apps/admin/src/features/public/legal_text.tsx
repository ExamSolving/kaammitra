import notices from "@legal/notices_v1.json";

/** The same texts as in the app, in both languages. */
export const LegalText = ({ id }: { id: keyof typeof notices }) =>
  notices[id].map(({ title, body }) => (
    <section key={title.en} className="flex flex-col gap-2">
      <h2 lang="hi" className="text-xl text-navy">
        {title.hi}
      </h2>
      <p lang="hi">{body.hi}</p>
      <h3 className="font-semibold">{title.en}</h3>
      <p className="text-ink-muted">{body.en}</p>
    </section>
  ));
