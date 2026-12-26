import Link from "next/link";

/** Each tab has its own address, so it can be sent to a colleague. */
export const Tabs = <Name extends string>({
  label,
  names,
  current,
  href,
}: {
  label: string;
  names: Record<Name, string>;
  current: Name;
  href: (name: Name) => string;
}) => (
  <nav aria-label={label} className="flex flex-wrap gap-2">
    {(Object.keys(names) as Name[]).map((name) => (
      <Link
        key={name}
        href={href(name)}
        aria-current={name === current ? "page" : undefined}
        className={`inline-flex min-h-10 items-center rounded-lg px-4 font-semibold ${
          name === current ? "bg-primary text-white" : "border border-border bg-surface hover:border-primary"
        }`}
      >
        {names[name]}
      </Link>
    ))}
  </nav>
);
