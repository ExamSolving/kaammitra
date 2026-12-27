/**
 * Invented people for the local emulator. Their numbers are easy to type and
 * no SMS is ever sent. Nothing here exists in the live project.
 */
export const TOWN = "up_kushinagar_padrauna_padrauna_town";
export const COURT = "up_kushinagar_padrauna_district_court_area";

export const CUSTOMERS = {
  demo_anita: { phone: "+919000010001", name: "Anita Gupta", house: "House 12, Gandhi Nagar", landmark: "Near the water tank" },
  demo_pooja: { phone: "+919000010002", name: "Pooja Singh", house: "House 45, Subhash Chowk", landmark: "Opposite the school" },
  demo_rakesh: { phone: "+919000010003", name: "Rakesh Verma", house: "House 7, Station Road", landmark: "" },
} as const;

interface DemoWorker {
  phone: string;
  name: string;
  services: string[];
  years: number;
  /** Rupees. Null means "agree on the spot". */
  visit: number | null;
  start: number | null;
  about: string;
  area: string;
  radius: number;
  /** Colours of the drawn portrait: background, skin, shirt. */
  look: [string, string, string];
  isWoman?: boolean;
}

export const WORKERS = {
  demo_ramesh: {
    phone: "+919000020001",
    name: "Ramesh Kumar",
    services: ["plumber", "appliance_repair"],
    years: 12,
    visit: 50,
    start: 150,
    about: "Bathroom fitting, leaking taps and water tank work. I bring my own tools.",
    area: TOWN,
    radius: 10,
    look: ["#cfe0fb", "#b07a55", "#1f5fae"],
  },
  demo_suresh: {
    phone: "+919000020002",
    name: "सुरेश यादव",
    services: ["electrician"],
    years: 8,
    visit: null,
    start: 200,
    about: "घर की वायरिंग, पंखा और मोटर का काम।",
    area: TOWN,
    radius: 8,
    look: ["#fde9c3", "#9c6845", "#8a5200"],
  },
  demo_imran: {
    phone: "+919000020003",
    name: "Imran Ansari",
    services: ["appliance_repair", "electrician"],
    years: 6,
    visit: 100,
    start: 300,
    about: "AC, fridge and washing machine repair.",
    area: COURT,
    radius: 10,
    look: ["#d3efee", "#c08a63", "#0b6e75"],
  },
  demo_vinod: {
    phone: "+919000020004",
    name: "Vinod Maurya",
    services: ["two_wheeler_mechanic"],
    years: 15,
    visit: null,
    start: 100,
    about: "Bike service, puncture and engine work at your door.",
    area: TOWN,
    radius: 15,
    look: ["#e4dcfa", "#8d5b3c", "#5b3fb5"],
  },
  demo_ajay: {
    phone: "+919000020005",
    name: "Ajay Prasad",
    services: ["mason_painter"],
    years: 20,
    visit: null,
    start: null,
    about: "Plaster, putty and painting. Small repairs too.",
    area: TOWN,
    radius: 10,
    look: ["#fddfcc", "#a87350", "#b83f00"],
  },
  // These five are for the work of the staff in the portal.
  demo_deepak: {
    phone: "+919000020006",
    name: "Deepak Kushwaha",
    services: ["plumber"],
    years: 4,
    visit: null,
    start: 150,
    about: "",
    area: TOWN,
    radius: 5,
    look: ["#dbe5f2", "#b98058", "#355070"],
  },
  demo_sunita: {
    phone: "+919000020007",
    name: "Sunita Devi",
    services: ["mason_painter"],
    years: 7,
    visit: null,
    start: 250,
    about: "दीवार की पुताई और पुट्टी का काम।",
    area: COURT,
    radius: 5,
    look: ["#fbdde4", "#a9704c", "#c2185b"],
    isWoman: true,
  },
  demo_sanjay: {
    phone: "+919000020008",
    name: "Sanjay Sharma",
    services: ["electrician"],
    years: 3,
    visit: null,
    start: null,
    about: "",
    area: TOWN,
    radius: 5,
    look: ["#e6e9ee", "#b27c57", "#4a5568"],
  },
  demo_raju: {
    phone: "+919000020009",
    name: "Raju Gupta",
    services: ["plumber"],
    years: 9,
    visit: null,
    start: 120,
    about: "Pipes and taps.",
    area: TOWN,
    radius: 8,
    look: ["#dff0dc", "#93603f", "#2f7d4f"],
  },
} satisfies Record<string, DemoWorker>;

/** Prepared by staff. Signing in with this number shows the finished draft. */
export const PREPARED = { phone: "+919000020010", name: "Mohan Lal" };

export type CustomerId = keyof typeof CUSTOMERS;
export type WorkerId = keyof typeof WORKERS;
export const PEOPLE = [...Object.keys(CUSTOMERS), ...Object.keys(WORKERS)] as (CustomerId | WorkerId)[];
export const phoneOf = (uid: string): string | null =>
  ({ ...CUSTOMERS, ...WORKERS } as Record<string, { phone: string }>)[uid]?.phone ?? null;

/** A simple drawing instead of the picture of a real person. */
export function portrait({ look: [back, skin, shirt], isWoman }: DemoWorker): string {
  const hair = isWoman
    ? '<path d="M250 640V340a150 150 0 0 1 300 0v300z" fill="#1d1512"/>'
    : '<path d="M262 330a138 150 0 0 1 276 0v30H262z" fill="#1d1512"/>';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800"><rect width="800" height="800" fill="${back}"/>
${hair}<path d="M130 800c0-170 110-240 270-240s270 70 270 240z" fill="${shirt}"/>
<rect x="350" y="470" width="100" height="130" rx="40" fill="${skin}"/><ellipse cx="400" cy="390" rx="118" ry="140" fill="${skin}"/>
<path d="M282 350q118-90 236 0v-40q-118-110-236 0z" fill="#1d1512"/>
<circle cx="355" cy="395" r="11" fill="#1d1512"/><circle cx="445" cy="395" r="11" fill="#1d1512"/>
<path d="M352 455q48 38 96 0" stroke="#5c2f22" stroke-width="9" fill="none" stroke-linecap="round"/></svg>`;
}

/** Two drawings that look like pictures of finished work. */
export function workPicture({ look: [back, , shirt] }: DemoWorker, number: number): string {
  const tiles = Array.from({ length: 48 }, (_, i) => {
    const [x, y] = [(i % 8) * 128, Math.floor(i / 8) * 128];
    return `<rect x="${x + 4}" y="${y + 4}" width="120" height="120" rx="6" fill="${(i + number) % 5 === 0 ? shirt : back}" opacity="${(i + number) % 5 === 0 ? 0.35 : 1}"/>`;
  }).join("");
  const front =
    number === 1
      ? '<rect x="300" y="250" width="420" height="300" rx="40" fill="#fff"/><rect x="480" y="150" width="60" height="150" rx="20" fill="#9aa7b8"/><ellipse cx="510" cy="400" rx="150" ry="90" fill="#dfe7f0"/>'
      : `<rect x="340" y="130" width="340" height="500" rx="24" fill="#fff"/><rect x="380" y="180" width="260" height="180" rx="14" fill="#dfe7f0"/><circle cx="510" cy="480" r="70" fill="${shirt}" opacity="0.7"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="768"><rect width="1024" height="768" fill="#fff"/>${tiles}${front}</svg>`;
}
