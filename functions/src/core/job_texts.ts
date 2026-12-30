import type { NotificationType } from "./notification_texts.js";

type Language = "en" | "hi";
type Text = { title: string; body: string };

/** What a message about a job may tell: never a phone number or an address. */
export interface JobAbout {
  /** The other person. */
  person: string;
  service: { en: string; hi: string };
  /** yyyy-mm-dd */
  date: string;
  slot: string;
}

interface Words {
  who: string;
  service: string;
  when: string;
}

const MONTHS: Record<Language, string[]> = {
  en: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
  hi: ["जनवरी", "फ़रवरी", "मार्च", "अप्रैल", "मई", "जून", "जुलाई", "अगस्त", "सितंबर", "अक्टूबर", "नवंबर", "दिसंबर"],
};
const SLOTS: Record<Language, Record<string, string>> = {
  en: { morning: "morning", afternoon: "afternoon", evening: "evening" },
  hi: { morning: "सुबह", afternoon: "दोपहर", evening: "शाम" },
};
const LONGEST_NAME = 24;

const JOB_TEXTS: Partial<Record<NotificationType, Record<Language, (words: Words) => Text>>> = {
  enquiry_received: {
    en: ({ who, service, when }) => ({ title: `New job: ${service}`, body: `${who}, ${when}. Open it and answer soon.` }),
    hi: ({ who, service, when }) => ({ title: `नया काम: ${service}`, body: `${who}, ${when}। खोलकर जल्दी जवाब दें।` }),
  },
  enquiry_urgent: {
    en: ({ who, service }) => ({ title: `Urgent: ${service}`, body: `${who} needs help quickly. Open it and answer now.` }),
    hi: ({ who, service }) => ({ title: `ज़रूरी काम: ${service}`, body: `${who} को जल्दी मदद चाहिए। खोलकर अभी जवाब दें।` }),
  },
  enquiry_accepted: {
    en: ({ who, service, when }) => ({ title: `${who} accepted your job`, body: `${service}, ${when}. Open it to call and agree on the details.` }),
    hi: ({ who, service, when }) => ({ title: `${who} ने आपका काम स्वीकार किया`, body: `${service}, ${when}। बात करके बाक़ी बातें तय करने के लिए खोलें।` }),
  },
  enquiry_declined: {
    en: ({ who, service, when }) => ({ title: `${who} cannot come`, body: `${service}, ${when}. Open it to find another worker.` }),
    hi: ({ who, service, when }) => ({ title: `${who} नहीं आ सकते`, body: `${service}, ${when}। दूसरा कारीगर ढूँढने के लिए खोलें।` }),
  },
  enquiry_expired: {
    en: ({ who, service }) => ({ title: `${who} did not answer`, body: `${service}. Open it to find another worker.` }),
    hi: ({ who, service }) => ({ title: `${who} ने जवाब नहीं दिया`, body: `${service}। दूसरा कारीगर ढूँढने के लिए खोलें।` }),
  },
  enquiry_missed: {
    en: ({ who, service }) => ({ title: "You missed a job request", body: `${who}, ${service}. Quick answers bring you more work.` }),
    hi: ({ who, service }) => ({ title: "काम का एक अनुरोध छूट गया", body: `${who}, ${service}। जल्दी जवाब देने से ज़्यादा काम मिलता है।` }),
  },
  enquiry_cancelled: {
    en: ({ who, service, when }) => ({ title: `${who} cancelled the request`, body: `${service}, ${when}. It needs no answer any more.` }),
    hi: ({ who, service, when }) => ({ title: `${who} ने अनुरोध रद्द किया`, body: `${service}, ${when}। अब जवाब की ज़रूरत नहीं है।` }),
  },
  booking_started: {
    en: ({ who, service }) => ({ title: `${who} has started the work`, body: `${service}. Open the job to follow it.` }),
    hi: ({ who, service }) => ({ title: `${who} ने काम शुरू कर दिया`, body: `${service}। जानकारी के लिए काम खोलें।` }),
  },
  booking_done: {
    en: ({ who, service }) => ({ title: `${who} says the work is done`, body: `${service}. Please confirm it, or tell us if something is wrong.` }),
    hi: ({ who, service }) => ({ title: `${who} ने काम पूरा बताया है`, body: `${service}। पुष्टि करें, या कोई दिक़्क़त हो तो बताएँ।` }),
  },
  booking_completed: {
    en: ({ who, service }) => ({ title: `${who} confirmed the work`, body: `${service} is completed. Thank you for using KaamMitra.` }),
    hi: ({ who, service }) => ({ title: `${who} ने काम की पुष्टि की`, body: `${service} का काम पूरा हुआ। KaamMitra इस्तेमाल करने के लिए धन्यवाद।` }),
  },
  booking_disputed: {
    en: ({ who, service }) => ({ title: `${who} reports a problem`, body: `${service}. Open the job and call to settle it.` }),
    hi: ({ who, service }) => ({ title: `${who} ने दिक़्क़त बताई है`, body: `${service}। काम खोलें और बात करके सुलझाएँ।` }),
  },
  booking_time_proposed: {
    en: ({ who, service, when }) => ({ title: `${who} suggests another time`, body: `${service}: ${when}. Open the job to accept it or keep the old time.` }),
    hi: ({ who, service, when }) => ({ title: `${who} ने दूसरा समय सुझाया है`, body: `${service}: ${when}। मानने या पुराना समय रखने के लिए खोलें।` }),
  },
  booking_time_accepted: {
    en: ({ who, service, when }) => ({ title: `${who} agreed to the new time`, body: `${service}: ${when}.` }),
    hi: ({ who, service, when }) => ({ title: `${who} ने नया समय मान लिया`, body: `${service}: ${when}।` }),
  },
  booking_time_refused: {
    en: ({ who, service, when }) => ({ title: `${who} keeps the old time`, body: `${service}: ${when}.` }),
    hi: ({ who, service, when }) => ({ title: `${who} पुराना समय रखना चाहते हैं`, body: `${service}: ${when}।` }),
  },
  booking_cancelled: {
    en: ({ who, service, when }) => ({ title: `${who} cancelled the job`, body: `${service}, ${when}. Open it to see why.` }),
    hi: ({ who, service, when }) => ({ title: `${who} ने काम रद्द किया`, body: `${service}, ${when}। कारण देखने के लिए खोलें।` }),
  },
  booking_reminder: {
    en: ({ who, service }) => ({ title: "How did the work go?", body: `${service} for ${who}. Mark it as started or done.` }),
    hi: ({ who, service }) => ({ title: "काम कैसा रहा?", body: `${who}, ${service}। बताएँ कि काम शुरू हुआ या पूरा हो गया।` }),
  },
};

export const PERSONAL_TYPES = Object.keys(JOB_TEXTS) as NotificationType[];

/**
 * The message with names, service and time. Null when the type has none or
 * something is missing, for example in jobs from before 30 December 2026. The
 * general text is used then.
 */
export function jobText(type: NotificationType, about: JobAbout | undefined): Record<Language, Text> | null {
  const texts = JOB_TEXTS[type];
  const [, month, day] = about?.date.split("-").map(Number) ?? [];
  const name = about?.person.trim() ?? "";
  if (!texts || !about || name === "" || !about.service.en || !about.service.hi || !month || !day) {
    return null;
  }
  const who = name.length > LONGEST_NAME ? `${name.slice(0, LONGEST_NAME - 1).trimEnd()}…` : name;
  const inLanguage = (language: Language): Text =>
    texts[language]({
      who,
      service: about.service[language],
      when: `${day} ${MONTHS[language][month - 1] ?? ""}, ${SLOTS[language][about.slot] ?? about.slot}`,
    });
  return { en: inLanguage("en"), hi: inLanguage("hi") };
}
