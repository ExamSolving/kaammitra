interface Text {
  title: string;
  body: string;
}

/**
 * Every message to a person, in both languages. They can appear on a locked
 * phone, so they never hold names, numbers or reasons; the app shows those.
 */
export const NOTIFICATION_TEXTS = {
  worker_approved: {
    en: { title: "Your profile is approved", body: "Customers can find you now. Keep your availability up to date." },
    hi: { title: "आपकी प्रोफ़ाइल मंज़ूर हो गई", body: "अब ग्राहक आपको ढूँढ सकते हैं। अपनी उपलब्धता सही रखें।" },
  },
  worker_changes_requested: {
    en: { title: "Please correct something", body: "Your profile needs a small change. Open it to see what." },
    hi: { title: "कुछ सुधार चाहिए", body: "आपकी प्रोफ़ाइल में एक छोटा बदलाव चाहिए। देखने के लिए खोलें।" },
  },
  worker_rejected: {
    en: { title: "Your profile was not approved", body: "Open your profile to see why and what you can do." },
    hi: { title: "आपकी प्रोफ़ाइल मंज़ूर नहीं हुई", body: "कारण और आगे क्या करना है, यह प्रोफ़ाइल में देखें।" },
  },
  worker_changes_approved: {
    en: { title: "Your change is live", body: "Customers now see your new details." },
    hi: { title: "आपका बदलाव लागू हो गया", body: "ग्राहकों को अब आपकी नई जानकारी दिख रही है।" },
  },
  worker_changes_refused: {
    en: { title: "Your change was not accepted", body: "Customers still see the earlier version. Open your profile to see why." },
    hi: { title: "आपका बदलाव मंज़ूर नहीं हुआ", body: "ग्राहकों को पुरानी जानकारी दिख रही है। कारण प्रोफ़ाइल में देखें।" },
  },
  worker_suspended: {
    en: { title: "Your profile is on hold", body: "Customers cannot see you for now. Open your profile to see why." },
    hi: { title: "आपकी प्रोफ़ाइल रोकी गई है", body: "ग्राहक अभी आपको नहीं देख सकते। कारण प्रोफ़ाइल में देखें।" },
  },
  worker_banned: {
    en: { title: "Your profile was closed", body: "Open your profile to see why and how to ask for a new check." },
    hi: { title: "आपकी प्रोफ़ाइल बंद कर दी गई है", body: "कारण और दोबारा जाँच की माँग प्रोफ़ाइल में देखें।" },
  },
  worker_reinstated: {
    en: { title: "Your profile is back", body: "Your account works again. Check your availability." },
    hi: { title: "आपकी प्रोफ़ाइल फिर चालू है", body: "आपका खाता फिर काम कर रहा है। अपनी उपलब्धता देख लें।" },
  },
  worker_appeal_refused: {
    en: { title: "We checked your request", body: "The decision stays. Open your profile for details." },
    hi: { title: "हमने आपकी माँग जाँच ली", body: "फ़ैसला वही रहेगा। जानकारी प्रोफ़ाइल में देखें।" },
  },
} as const satisfies Record<string, { en: Text; hi: Text }>;

export type NotificationType = keyof typeof NOTIFICATION_TEXTS;
