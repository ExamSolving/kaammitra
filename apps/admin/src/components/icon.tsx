const PATHS = {
  home: "M3 11 12 3l9 8M5 9.5V20h5v-6h4v6h5V9.5",
  enquiries: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM12 7v5l3.5 2",
  jobs: "M4 8h16v11H4ZM9 8V5h6v3M4 13h16",
  customers: "M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8ZM4 21a8 8 0 0 1 16 0",
  plans: "M3 7h18v11H3ZM3 11h18M7 15h4",
  payments: "M7 4h11M7 8.5h11M7 4h3.5a4.5 4.5 0 0 1 0 9H7l7.5 7",
  news: "M4 10v4h3l7 4V6l-7 4ZM17.5 9a4 4 0 0 1 0 6",
  statistics: "M4 20h16M7 16v-5M12 16V6M17 16v-8",
  workers: "M4 20v-1.5A5.5 5.5 0 0 1 9.5 13h3M10 10a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7ZM14.5 17.5l2 2 4-4.5",
  reviews: "m12 3 2.7 5.6 6.1.8-4.5 4.3 1.1 6.1-5.4-3-5.4 3 1.1-6.1L3.2 9.4l6.1-.8Z",
  reports: "M5 21V4M5 4.5h12l-2.5 4 2.5 4H5",
  support: "M4 5h16v11H10l-4 4v-4H4ZM8.5 9h7M8.5 12h4.5",
  services: "M14.5 6.5a4 4 0 0 1 5-5l-2.6 2.6 3 3L22.5 4.5a4 4 0 0 1-5 5L8 19a2.1 2.1 0 0 1-3-3Z",
  localities: "M12 21s7-6.2 7-11.5a7 7 0 1 0-14 0C5 14.8 12 21 12 21ZM12 12a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5Z",
  staff: "M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7ZM2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 6.2M18 14.5a6.5 6.5 0 0 1 3.5 5.5",
  audit: "M6 3h9l4 4v14H6ZM14.5 3v4.5H19M9.5 12h6M9.5 16h6",
  settings: "M4 7h9M17 7h3M4 17h3M11 17h9M15 9.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5ZM9 19.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5Z",
  signOut: "M10 4H5v16h5M15 8l4 4-4 4M19 12H9",
  close: "m6 6 12 12M18 6 6 18",
} as const;

export type IconName = keyof typeof PATHS;

/** Decoration only. The words beside it carry the meaning. */
export const Icon = ({ name, className = "size-5" }: { name: IconName; className?: string }) => (
  <svg
    aria-hidden
    viewBox="0 0 24 24"
    className={`shrink-0 ${className}`}
    fill="none"
    stroke="currentColor"
    strokeWidth={1.8}
    strokeLinecap="round"
    strokeLinejoin="round"
  >
    <path d={PATHS[name]} />
  </svg>
);
