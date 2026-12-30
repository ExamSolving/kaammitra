# Google Play: everything to fill in

Rules change. Check the linked pages again on the day you fill in the forms.

## 1. The account

| | Personal | Organisation |
|---|---|---|
| Needs | Your ID and address | A registered business with a D-U-N-S number |
| Before the public launch | [A closed test with at least 12 people for 14 days without a break](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) | No such rule |

Google asks businesses to choose "Organisation". Applying for a D-U-N-S number can take weeks, so start early. We run a closed test with local people in both cases.

Invite 20 to 25 people, not 12. If somebody leaves, the number must still be enough.

## 2. The app

- Name of the package: `com.appvora.kaammitra`. It can never change.
- Build the file with `bash scripts/build_release.sh`. It targets Android 16 (API level 36), [which Google asks for since 31 August 2026](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en).
- Play App Signing: accept it. Then copy both fingerprints (SHA-1, SHA-256) of the **app signing key** to Firebase console > Project settings > KaamMitra.
- Category: House & Home. No advertising. No purchases in the app.
- Contact: an email address and phone number that somebody answers.
- Privacy policy: `https://kaammitra-c4b5f-admin.web.app/privacy`
- Delete account: `https://kaammitra-c4b5f-admin.web.app/delete-account`

## 3. Texts

### English

**Name (max 30)**

> KaamMitra: Local Workers

**Short description (max 80)**

> Find checked electricians, plumbers and more in and around Padrauna.

**Full description**

> KaamMitra connects you with independent workers near your home, in Hindi and English.
>
> FOR YOUR HOME
> • Choose the work: electrician, plumber, AC and appliance repair, bike mechanic, mason and painter
> • See experience, visit charge, photos of earlier work and reviews from finished jobs
> • Send the problem with photos and choose a day, or call directly
> • Follow the job until it is done, then write a review
>
> FOR WORKERS
> • Create your profile step by step, also with the help of our team
> • Get job requests from your own area
> • You decide which work you accept
> • See the address only after you accept, and open it on the map
>
> SAFETY
> • Our team speaks to every worker and looks at an identity card before the profile appears
> • Your address is shown to a worker only after the worker accepts your job
> • Report or block somebody at any time
>
> You agree on the price with the worker and pay the worker directly. Workers are independent and not employees of KaamMitra.
>
> KaamMitra starts in Padrauna, Kushinagar. More towns will follow.

### Hindi

**नाम**

> KaamMitra: आपके पास के कामगार

**छोटा विवरण**

> पडरौना और आसपास जाँचे हुए इलेक्ट्रीशियन, प्लंबर और दूसरे कामगार खोजें।

**पूरा विवरण**

> KaamMitra आपको आपके घर के पास के स्वतंत्र कामगारों से जोड़ता है, हिन्दी और अंग्रेज़ी में।
>
> आपके घर के लिए
> • काम चुनें: इलेक्ट्रीशियन, प्लंबर, एसी और मशीन रिपेयर, बाइक मैकेनिक, राजमिस्त्री और पेंटर
> • अनुभव, आने का शुल्क, पुराने काम की फ़ोटो और पूरे हुए काम के रिव्यू देखें
> • फ़ोटो के साथ समस्या भेजें और दिन चुनें, या सीधे कॉल करें
> • काम पूरा होने तक उसकी जानकारी देखें, फिर रिव्यू लिखें
>
> कामगारों के लिए
> • आसान चरणों में अपनी प्रोफ़ाइल बनाएँ, चाहें तो हमारी टीम की मदद से
> • अपने ही इलाके से काम के अनुरोध पाएँ
> • कौन सा काम लेना है, यह आप तय करते हैं
> • काम स्वीकार करने के बाद पता देखें और उसे मैप पर खोलें
>
> सुरक्षा
> • प्रोफ़ाइल दिखने से पहले हमारी टीम हर कामगार से बात करती है और पहचान पत्र देखती है
> • आपका पता कामगार को तभी दिखता है जब वह आपका काम स्वीकार कर ले
> • किसी की भी शिकायत करें या उसे ब्लॉक करें
>
> दाम आप और कामगार आपस में तय करते हैं और पैसे सीधे कामगार को देते हैं। कामगार स्वतंत्र हैं, KaamMitra के कर्मचारी नहीं।
>
> KaamMitra की शुरुआत पडरौना, कुशीनगर से हो रही है। आगे और शहर जुड़ेंगे।

Do not write "best", "number one", "guaranteed" or "100% safe".

## 4. Pictures

| Picture | File |
|---|---|
| Icon, 512 × 512 | `design/brand/play_store_icon_512.png` |
| Feature graphic, 1024 × 500 | `design/store/feature_graphic_1024x500.png` |
| 5 phone screenshots, 1080 × 1920, English | `design/store/en/` |
| 5 phone screenshots, 1080 × 1920, Hindi | `design/store/hi/` |

They show the app with invented workers. Take new ones when a page changes a lot:

```bash
bash scripts/fill_sample.sh 60
adb exec-out screencap -p > ~/Desktop/kaammitra_1.png
```

Good pages: home, search results, one worker, sending a request, a job with its steps, the worker's home page. Never show real people or numbers.

## 5. Data safety form

Answer for version 1, which has no payments and no advertising.

- Does the app collect data? **Yes.** Is it encrypted on the way? **Yes.** Can people ask for deletion? **Yes**, in the app and at the address above.
- Shared with others? **No.** Google Firebase works for us. A person's number or address goes to the other person of a job because the user asks for it. Read [Google's definition of sharing](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) once more before you answer.

| Type of data | Needed or optional | Why |
|---|---|---|
| Name | Needed for an account | App functions, account |
| Phone number | Needed for an account | App functions, account, safety |
| User IDs | Needed for an account | App functions, account |
| Address | Optional | App functions |
| Approximate and precise location | Optional; only when the user saves the position of an address, or shares the live position with the worker of a job (deleted within about a day after two hours) | App functions |
| Photos | Optional; profile, earlier work, problem at home | App functions |
| Other content by users (descriptions, reviews, questions) | Optional | App functions, safety |
| App interactions (which worker was contacted, last start) | Needed | App functions, safety |
| Crash logs and diagnostics | Needed | Finding faults |
| Device or other IDs (address for notifications, installation number) | Needed | Notifications, finding faults, protection against misuse |

What Firebase itself collects is listed at [Firebase: data disclosure](https://firebase.google.com/docs/android/play-data-disclosure). Compare the table with it after every update of the packages.

## 6. Other forms

| Form | Answer |
|---|---|
| Target audience | 18 and older |
| Content rating | Utility. Users can communicate, share content and their position with each other: **yes**. No violence, no gambling, no purchases |
| Advertising | No |
| Advertising ID | Not used |
| News, health, government, financial product | No |
| Location | Only while the app is open |

## 7. Login for Google's reviewers

An SMS cannot reach them, so they need a number with a fixed code.

1. Firebase console > Authentication > Sign-in method > Phone > **Phone numbers for testing**: add a number that belongs to you and a code of six digits. Do not use an easy code like 123456.
2. Sign in to the app with it. Name: `Play Review`. Save an address in Padrauna.
3. Register as a worker with the same number and approve it in the portal, so that both modes can be seen. Set the state to "busy", so that no customer calls.
4. Play Console > App content > App access, in English:

> Tap Profile, then Sign in. Phone number: [number without +91]. Code: [six digits]. No SMS is sent for this number.
> Customer: Home > choose a service > choose a worker. The area is already set to Padrauna town.
> Worker: Profile > Switch to worker mode.
> Delete account: Profile > Help and support > Delete my account. Please do not finish the deletion, because the login is needed for later reviews.

Keep this login working for ever. Google checks updates too. Write the code only into the Play Console, never into this file.
