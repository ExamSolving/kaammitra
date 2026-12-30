"use client";

import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import type { AppError, ErrorCode } from "@/lib/backend";
import { formatDate, type Language } from "@/lib/format";

type Both<Value> = { hi: Value; en: Value };
const t = <Value,>(hi: Value, en: Value): Both<Value> => ({ hi, en });

/** Hindi first. Every text stands beside its translation, so none is forgotten. */
export const TEXTS = {
  language: t("English", "हिन्दी"),
  languageLabel: t("Change language to English", "भाषा हिन्दी करें"),
  signOut: t("साइन आउट", "Sign out"),
  loading: t("लोड हो रहा है…", "Loading…"),
  retry: t("फिर कोशिश करें", "Try again"),
  back: t("वापस", "Back"),

  heroTitle: t("अपना प्लान चुनें और ज़्यादा ग्राहकों को दिखें", "Choose your plan and reach more customers"),
  heroText: t(
    "KaamMitra के कामगारों के लिए। ऐप वाले मोबाइल नंबर से साइन इन करें, प्लान चुनें और सुरक्षित पेमेंट करें।",
    "For KaamMitra workers. Sign in with the mobile number of your app, choose a plan and pay safely.",
  ),
  points: t(
    ["पेमेंट के बाद प्लान तुरंत शुरू", "UPI, कार्ड या नेट बैंकिंग", "अपने आप कोई पैसा नहीं कटता"],
    ["Your plan starts right after payment", "UPI, card or net banking", "Nothing is ever charged by itself"],
  ),

  signInTitle: t("साइन इन करें", "Sign in"),
  signInText: t("वही नंबर लिखें जिससे आप ऐप चलाते हैं।", "Use the same number as in the app."),
  phone: t("मोबाइल नंबर", "Mobile number"),
  phoneHint: t("10 अंक", "10 digits"),
  phoneError: t("10 अंकों का सही मोबाइल नंबर लिखें", "Write a correct 10-digit mobile number"),
  sendCode: t("कोड भेजें", "Send code"),
  code: t("6 अंकों का कोड", "6-digit code"),
  codeSent: t((phone: string) => `कोड ${phone} पर भेजा गया`, (phone: string) => `Code sent to ${phone}`),
  signIn: t("साइन इन करें", "Sign in"),
  otherNumber: t("दूसरा नंबर", "Other number"),
  codeWrong: t("कोड ग़लत या पुराना है", "The code is wrong or too old"),

  plansTitle: t("प्लान", "Plans"),
  days: t((count: number) => `${count} दिन`, (count: number) => `${count} days`),
  duration: t("कितने समय के लिए", "For how long"),
  save: t((amount: string) => `${amount} की बचत`, (amount: string) => `Save ${amount}`),
  services: t((count: number) => `${count} सेवाएँ`, (count: number) => (count === 1 ? "1 service" : `${count} services`)),
  photos: t((count: number) => `काम की ${count} फ़ोटो`, (count: number) => `${count} work photos`),
  distance: t((km: number) => `${km} किमी तक के ग्राहक`, (km: number) => `Customers up to ${km} km away`),
  allServices: t("जितनी चाहें उतनी सेवाएँ", "As many services as you like"),
  anyDistance: t("दूरी की कोई सीमा नहीं", "No limit on distance"),
  freeForAll: t("हर कामगार के लिए, हमेशा", "For every worker, always"),
  rank: t("खोज में ऊपर दिखने में मदद", "Helps you appear higher in search"),
  featured: t((count: number) => `${count} दिन ख़ास जगह पर`, (count: number) => `Featured for ${count} days`),
  choose: t("यह प्लान चुनें", "Choose this plan"),
  renew: t("आगे बढ़ाएँ", "Renew"),
  signInFirst: t("साइन इन करके चुनें", "Sign in to choose"),
  noPlans: t("अभी कोई प्लान बिक्री पर नहीं है।", "No plans are on sale right now."),
  plansOff: t(
    "अभी KaamMitra मुफ़्त है। आपको कुछ भी ख़रीदने की ज़रूरत नहीं।",
    "KaamMitra is free right now. You do not need to buy anything.",
  ),
  fairness: t(
    "प्लान से रेटिंग नहीं बदलती, और काम मिलने की गारंटी नहीं होती।",
    "A plan never changes your rating, and it does not guarantee work.",
  ),

  hello: t((name: string) => `नमस्ते, ${name}`, (name: string) => `Hello, ${name}`),
  currentPlan: t("आपका अभी का प्लान", "Your plan now"),
  freePlan: t("मुफ़्त", "Free"),
  validUntil: t((date: string) => `${date} तक`, (date: string) => `Until ${date}`),
  graceUntil: t(
    (date: string) => `ख़त्म हो गया, ${date} तक छूट`,
    (date: string) => `Ended. Everything stays until ${date}`,
  ),
  noProfile: t(
    "इस नंबर पर कामगार की मंज़ूर प्रोफ़ाइल नहीं है। पहले ऐप में प्रोफ़ाइल बनाएँ और मंज़ूरी का इंतज़ार करें।",
    "This number has no approved worker profile. Create your profile in the app first and wait for the approval.",
  ),
  laterPlan: t(
    "आप एक छोटा प्लान पहले ही ले चुके हैं, जो बाद में शुरू होगा।",
    "You have already booked a smaller plan that starts later.",
  ),
  upgrade: t("बड़ा प्लान लें", "Change to this plan"),
  takeLater: t("इसके बाद के लिए लें", "Book for afterwards"),
  nextPlan: t("अगला प्लान", "Next plan"),
  fromDate: t((date: string) => `${date} से`, (date: string) => `from ${date}`),
  refundOpen: t("पैसा वापस आ रहा है", "Your money is on its way back"),
  refundDone: t((amount: string) => `${amount} वापस किए गए`, (amount: string) => `${amount} returned`),
  showReceipt: t("रसीद देखें", "Open receipt"),
  receiptTitle: t("पेमेंट की रसीद", "Payment receipt"),
  receiptNote: t(
    "यह पेमेंट की रसीद है, टैक्स इनवॉइस नहीं।",
    "This is a receipt for a payment, not a tax invoice.",
  ),
  receiptMissing: t("यह रसीद आपके खाते में नहीं है।", "This receipt is not in your account."),
  receiptTest: t("जाँच का पेमेंट: असली पैसा नहीं दिया गया", "Test payment: no real money was paid"),
  paidOn: t("तारीख़", "Date"),
  method: t("तरीक़ा", "Paid by"),
  reference: t("Razorpay नंबर", "Razorpay number"),
  print: t("प्रिंट या PDF", "Print or PDF"),
  receipts: t("पिछले पेमेंट", "Earlier payments"),
  receipt: t("रसीद", "Receipt"),

  summary: t("एक बार देख लें", "Check your order"),
  for: t("किसके लिए", "For"),
  plan: t("प्लान", "Plan"),
  total: t("कुल", "Total"),
  starts: t("शुरू", "Starts"),
  atOnce: t("पेमेंट मिलते ही", "As soon as it is paid"),
  ends: t("आख़िरी दिन", "Runs until"),
  replaces: t(
    "आपका अभी का प्लान इसी में बदल जाएगा।",
    "It takes the place of your plan now.",
  ),
  credit: t(
    (days: number) => `पुराने प्लान के बचे पैसे के बदले ${days} दिन ज़्यादा।`,
    (days: number) => `${days} ${days === 1 ? "day" : "days"} more for the unused money of your old plan.`,
  ),
  startsLater: t(
    "अभी का बड़ा प्लान अपने आख़िरी दिन तक चलेगा। उसके बाद यह अपने आप शुरू होगा।",
    "Your larger plan runs to its last day. Then this one starts by itself.",
  ),
  addedAtEnd: t(
    "ये दिन आपके अभी के प्लान के बाद जुड़ेंगे।",
    "These days are added at the end of your plan.",
  ),
  startsNow: t(
    "पेमेंट मिलते ही शुरू। आपका बचा हुआ मुफ़्त समय बेकार नहीं जाता।",
    "Starts as soon as the payment arrives. Free time that you still have is not lost.",
  ),
  once: t("एक बार का पेमेंट। अपने आप दोबारा पैसा नहीं कटेगा।", "One payment. Nothing is charged again by itself."),
  pay: t((amount: string) => `${amount} दें`, (amount: string) => `Pay ${amount}`),
  opening: t("पेमेंट खुल रहा है…", "Opening the payment…"),
  warning: t(
    "पैसा सिर्फ़ इसी पेज पर दें। KaamMitra का कोई भी व्यक्ति आपसे OTP, UPI PIN या नक़द नहीं माँगेगा।",
    "Pay only on this page. Nobody from KaamMitra asks for an OTP, a UPI PIN or cash.",
  ),
  agree: t("पेमेंट करके आप इन्हें मानते हैं:", "By paying you agree to:"),
  closed: t(
    "पेमेंट की विंडो बंद हो गई। अगर पैसा कट चुका है, तो दोबारा न दें और “पेमेंट देखें” दबाएँ।",
    "The payment window was closed. If money has already left your account, do not pay again and press “Check payment”.",
  ),
  declined: t(
    "बैंक ने पेमेंट मंज़ूर नहीं किया। कोई प्लान शुरू नहीं हुआ। आप फिर कोशिश कर सकते हैं।",
    "The bank did not accept the payment. No plan has started. You can try again.",
  ),
  check: t("पेमेंट देखें", "Check payment"),

  paidTitle: t("प्लान शुरू हो गया", "Your plan is active"),
  paidText: t((date: string) => `आपका प्लान ${date} तक चलेगा।`, (date: string) => `Your plan runs until ${date}.`),
  laterTitle: t("अगला प्लान तय हो गया", "Your next plan is booked"),
  laterText: t(
    (from: string, until: string) => `${from} से ${until} तक।`,
    (from: string, until: string) => `From ${from} until ${until}.`,
  ),
  openApp: t("ऐप खोलें: “और” → “मेरा प्लान”।", "Open the app: “More” → “My plan”."),
  pendingTitle: t("पेमेंट की जाँच हो रही है", "Payment is being checked"),
  pendingText: t(
    "इसमें कुछ मिनट लग सकते हैं। दोबारा पेमेंट न करें। आप यह पेज बंद कर सकते हैं: पैसा मिलते ही प्लान अपने आप शुरू होगा।",
    "This can take a few minutes. Do not pay again. You may close this page: the plan starts by itself when the money arrives.",
  ),
  reviewTitle: t("हमारी टीम इस पेमेंट को देख रही है", "Our team is looking at this payment"),
  reviewText: t(
    "दोबारा पेमेंट न करें। ऐप में “मदद और सहायता” से हमें लिखें और यह नंबर बताएँ:",
    "Do not pay again. Write to us in the app under “Help and support” and mention this number:",
  ),
  failedTitle: t("पेमेंट पूरा नहीं हुआ", "The payment did not work"),
  toPlans: t("प्लान पर वापस", "Back to the plans"),

  linkTitle: t("KaamMitra प्लान का पेमेंट", "Payment for a KaamMitra plan"),
  linkText: t(
    "यह लिंक सिर्फ़ एक प्लान के लिए है। नाम देख लें कि सही है।",
    "This link is for one plan only. Please check that the name is right.",
  ),
  linkEnds: t((date: string) => `लिंक ${date} तक चलता है।`, (date: string) => `The link works until ${date}.`),
  linkBad: t(
    "यह लिंक काम नहीं करता। शायद पुराना है या बंद कर दिया गया। KaamMitra से नया लिंक माँगें।",
    "This link does not work. It may be old or stopped. Ask KaamMitra for a new one.",
  ),
  linkUsed: t("इस लिंक से पेमेंट हो चुका है। दोबारा न दें।", "This link has already been paid. Do not pay again."),

  privacy: t("गोपनीयता", "Privacy"),
  terms: t("शर्तें", "Terms"),
  refunds: t("पैसे वापस", "Refunds"),
  refundText: t(
    [
      "मसौदा: खुलने से पहले वकील इसे देखेंगे।",
      "प्लान लेने के 48 घंटे के अंदर आप पूरा पैसा वापस माँग सकते हैं। प्लान तब ख़त्म हो जाता है।",
      "एक ही प्लान का पैसा दो बार कट गया हो, तो दूसरा पेमेंट पूरा वापस होगा।",
      "पैसा उसी तरीक़े से वापस जाता है जिससे आपने दिया था। समय आपके बैंक पर निर्भर है।",
      "ऐप में “मदद और सहायता” से लिखें और रसीद नंबर बताएँ।",
    ],
    [
      "Draft: a lawyer will check it before the opening.",
      "Within 48 hours after buying a plan you can ask for all your money back. The plan then ends.",
      "If you paid twice for the same plan, the second payment is returned in full.",
      "The money goes back the same way you paid. How long it takes depends on your bank.",
      "Write to us in the app under “Help and support” and mention the receipt number.",
    ],
  ),
  notFound: t("यह पेज नहीं है।", "This page does not exist."),
} satisfies Record<string, Both<unknown>>;

const ERRORS: Record<ErrorCode, Both<string>> = {
  "sign-in-required": t("फिर से साइन इन करें।", "Please sign in again."),
  "app-not-verified": t("पेज फिर से खोलें और कोशिश करें।", "Reload the page and try again."),
  "second-factor-required": t("यह संभव नहीं है।", "This is not possible."),
  "profile-required": TEXTS.noProfile,
  "account-blocked": t("यह खाता रोका हुआ है। ऐप में मदद लें।", "This account is on hold. Ask for help in the app."),
  "permission-denied": t("यह संभव नहीं है।", "This is not possible."),
  "invalid-input": t("कुछ ठीक नहीं है। पेज फिर से खोलें।", "Something is not right. Reload the page."),
  "too-many-requests": t("बहुत बार कोशिश हुई। थोड़ी देर बाद करें।", "Too many attempts. Please wait a while."),
  "request-conflict": t("पेज फिर से खोलें और कोशिश करें।", "Reload the page and try again."),
  "not-found": t("यह अब उपलब्ध नहीं है। पेज फिर से खोलें।", "This is no longer available. Reload the page."),
  "not-allowed-now": t("यह अभी संभव नहीं है।", "This is not possible right now."),
  offline: t("इंटरनेट नहीं है। जोड़कर फिर कोशिश करें।", "No internet. Connect and try again."),
  unexpected: t("कुछ गड़बड़ हुई। कोई पैसा नहीं लिया गया हो, तो फिर कोशिश करें।", "Something went wrong. If no money was taken, please try again."),
};

/** Why the backend refused, by the name of the field. */
const REFUSALS: Record<string, Both<string>> = {
  linkUsed: TEXTS.linkUsed,
  notApproved: TEXTS.noProfile,
  laterPlan: TEXTS.laterPlan,
  plans: TEXTS.plansOff,
  razorpayKeys: t(
    "ऑनलाइन पेमेंट अभी चालू नहीं है।",
    "Online payment is not set up yet.",
  ),
};

type Texts = { [Key in keyof typeof TEXTS]: (typeof TEXTS)[Key]["en"] };

const pick = (language: Language) =>
  Object.fromEntries(Object.entries(TEXTS).map(([key, value]) => [key, value[language]])) as Texts;
const WORDS = { hi: pick("hi"), en: pick("en") };

const LanguageContext = createContext<{ language: Language; change: () => void }>({
  language: "hi",
  change: () => undefined,
});

const KEY = "km_language";

export function LanguageProvider({ children }: { children: ReactNode }) {
  // The page is built in Hindi. The saved choice is known only in the browser.
  const [language, setLanguage] = useState<Language>("hi");
  const use = (next: Language) => {
    setLanguage(next);
    document.documentElement.lang = next;
  };
  useEffect(() => {
    try {
      if (localStorage.getItem(KEY) === "en") use("en");
    } catch {
      // Some browsers forbid it. Then Hindi stays.
    }
  }, []);
  const change = () => {
    const next = language === "hi" ? "en" : "hi";
    use(next);
    try {
      localStorage.setItem(KEY, next);
    } catch {
      // Only this visit then.
    }
  };
  return <LanguageContext value={{ language, change }}>{children}</LanguageContext>;
}

export function useText() {
  const { language, change } = useContext(LanguageContext);
  return {
    language,
    change,
    text: WORDS[language],
    date: (value: Date) => formatDate(value, language),
    explain: ({ code, fields }: AppError): string => {
      const known = fields.find((field) => field in REFUSALS);
      return ((known && REFUSALS[known]) || ERRORS[code])[language];
    },
  };
}
