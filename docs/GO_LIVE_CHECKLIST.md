# Going live: checklist

One list from the last day of development to the launch. Work from top to bottom. Plan about six weeks: one for the setup, one for our own test, at least two for the closed test, and time for Google's checks.

The emulator runs the same functions and database rules as the live project. Section 4 lists what cannot be tested there.

**Other papers:** `ADMIN_PORTAL_SETUP.md` (portal), `OPERATIONS.md` (backup, warnings, emergencies), `store/GOOGLE_PLAY.md` (texts and forms), `PILOT.md` (testers and workers), `STAFF_DAILY_CHECKLIST.md`.

## 0. Start these early, others need time for them

- [ ] Google Play account: decide "Personal" or "Organisation" (decision D11) and open it
- [ ] Lawyer: privacy notice and terms. Mention that a worker sees the number of a customer who calls or writes on WhatsApp, that the app saves a technical address of the phone for notifications, and that it sends reports about crashes
- [ ] Somebody from Padrauna checks `data/localities.csv`
- [ ] A native speaker checks the Hindi in the app, the store texts and the page for workers
- [ ] Support number and hours, and who answers
- [ ] Person in charge of emergencies: name and number in `OPERATIONS.md`
- [ ] 60 workers to visit, and 20 to 25 testers

## 1. On your computer

- [ ] All checks pass: `bash scripts/test_backend.sh`, `bash scripts/test_admin.sh`, `bash scripts/test_website.sh`, `bash scripts/setup_mobile.sh`
- [ ] The app test passes: `bash scripts/dev.sh`, then `bash scripts/test_app.sh` in a second window
- [ ] The way of `PILOT.md` section 2 works completely on the emulator
- [ ] The lawyer's texts are in `apps/mobile/assets/legal/notices_v1.json`, and the section "Draft" is gone. The public pages of the portal use the same file
- [ ] The Google Maps key allows only this app, with the SHA-1 of the upload key and of Play App Signing (`docs/decisions/0027-live-location.md`)
- [ ] Decide about push addresses: `firebase_push_service.dart` uses `getToken()`, which Google will remove one day. Check https://github.com/firebase/firebase-android-sdk/issues/8874. Once it is solved, change to `register()` and `fid`, and test it on real phones

## 2. Firebase

- [ ] Plan **Blaze**, with a budget and warnings to two people (`OPERATIONS.md` section 3)
- [ ] Storage: Firebase console > Storage > Get started, location **asia-south1 (Mumbai)**. The location cannot be changed later
- [ ] Database: `npx firebase-tools@15.40.0 firestore:databases:get "(default)"` shows **asia-south1**. In another place, delete it and publish again while it is still empty
- [ ] Phone login allows India only, with a test number for Google's reviewers (`store/GOOGLE_PLAY.md` section 7)
- [ ] App Check: the Android app is registered with Play Integrity

```bash
npx firebase-tools@15.40.0 deploy --only firestore,storage,functions
npx firebase-tools@15.40.0 functions:artifacts:setpolicy --location asia-south1 --days 1
```

The first deploy with database triggers can stop with a permission message about Eventarc. Wait five minutes and run it again.

- [ ] Both commands finished. The second one removes old deploy files, so they do not cost money
- [ ] `ADMIN_PORTAL_SETUP.md` is finished, and `bash scripts/deploy_admin.sh` ran
- [ ] Backups run every day and every week, and a restore was practised once (`OPERATIONS.md` section 1)
- [ ] The warnings arrive: test each one (`OPERATIONS.md` section 3)

## 3. The app file

```bash
bash scripts/create_upload_key.sh          # once
bash scripts/build_release.sh --draft      # internal test, before the lawyer is ready
bash scripts/build_release.sh 0.2.0        # later, with a new version number
```

- [ ] Two copies of the upload key are in different places, not only on this computer. The password is in the password manager
- [ ] Fingerprints of the upload key **and** of the Google Play signing key are in Firebase
- [ ] The file is in the internal test track, and every form of `store/GOOGLE_PLAY.md` is filled in

## 4. Check on the live project

Use the internal test track of the Play Console and real phones.

**Closed testing with two shared accounts:** `bash scripts/build_release.sh --draft --test-login`. The numbers and the code are in `apps/mobile/test_login.json`, which is not in Git, and in Firebase under "Phone numbers for testing". For the public version, build **without** `--test-login`, and change the code of the numbers that stay for Google's reviewers.

| Check | Module | Why the emulator cannot show it |
|---|---|---|
| [ ] SMS code arrives on Jio, Airtel, Vi and BSNL | M03 | No SMS is sent locally |
| [ ] App from the Play test track passes App Check | M02 | The check is skipped locally |
| [ ] A changed or copied app is refused | M02 | Same |
| [ ] The app shows a new catalogue after a change in the portal | M04 | Test it with a real phone |
| [ ] Approximate location works outdoors in Padrauna | M04 | Needs a real phone there |
| [ ] "Add exact location" is correct within about 20 m at three houses; it also behaves well with only approximate permission | M06 | Needs real GPS |
| [ ] An address saved without internet arrives later | M06 | Test with airplane mode |
| [ ] Camera and gallery work on a low-cost phone with 2 GB memory; a photo survives when the phone closes the app meanwhile | M07 | Needs a real phone |
| [ ] A work photo arrives over a slow connection (2G/3G), and "Try again" does not save it twice | M07 | The local connection is fast |
| [ ] Worker photos open without login, and their folder cannot be listed | M07 | Uses the real storage |
| [ ] Portal: every filter of "All workers" and the search by phone number work | M08 | The emulator needs no indexes |
| [ ] The pictures of a suspended worker cannot be opened by an old link, and return after the suspension | M08 | Phones and Google keep copies for a while |
| [ ] Two real workers were checked in person with the list in the portal, one of them with a prepared profile | M08 | Tests the work, not the program |
| [ ] Search finds an approved worker within a minute, and a suspended one disappears | M09 | The live project needs the index and the trigger |
| [ ] "Ranking refreshed" ran at night (Firebase console > Functions > Logs) | M09 | Nothing runs on a schedule locally |
| [ ] "Call" and "WhatsApp" open the right app on three phone brands, also without WhatsApp | M09 | Needs real phones |
| [ ] A search takes less than 2 seconds on mobile data in Padrauna | M09 | The local connection is fast |
| [ ] A push message arrives with the app open, in the background and closed, on three phone brands (at least Xiaomi and one of Vivo, Oppo or Realme) | M10 | Google's servers are not used locally |
| [ ] The same after a night with battery saving on | M10 | Some brands stop apps |
| [ ] A tap on the message opens the right page; it is in the phone's language and shows the KaamMitra icon | M10 | Same |
| [ ] After signing out, no message arrives on that phone | M10 | Same |
| [ ] Two real phones: send an enquiry with photos, accept it, call each other, open the map | M11 | The whole way with real messages |
| [ ] An enquiry without an answer is closed within 15 minutes after its end, and both people get a message | M11 | Nothing runs on a schedule locally |
| [ ] The job list opens for customer and worker | M11 | The live project needs the indexes |
| [ ] "Old enquiry photos deleted" ran at night (Firebase console > Functions > Logs) | M11 | Same |
| [ ] Two real phones: start, finish, confirm; move a job; cancel one; report a problem | M12 | The whole way with real messages |
| [ ] Work without an answer is completed after 72 hours | M12 | Nothing runs on a schedule locally |
| [ ] The worker gets a reminder at about 9:30 on the morning after open work (timer `everyHour`) | M12 | Same |
| [ ] Two real phones: review a finished job, change it, reply; the rating in search changes | M13 | The whole way with real messages |
| [ ] The review lists open, also with a filter by stars, in the app and in the portal | M13 | The live project needs the indexes |
| [ ] "Accounts erased" ran at night, and a test account is gone after 7 days: login, photos, database | M14 | Nothing runs on a schedule locally |
| [ ] The lists of reports, questions and accounts to delete open in the portal; the questions open in the app | M14 | The live project needs the indexes |
| [ ] The public page `/delete-account` sends a real SMS and starts the deletion. Its address is in the Play Console, together with `/privacy` | M14 | Google's check for real people is off locally. The page's domain must be allowed under Authentication > Settings |
| [ ] The support number in Settings is real, and somebody answers it | M14 | The app shows it to everybody |
| [ ] Every page of the portal menu opens, with each filter and tab | M15 | The live project needs the indexes |
| [ ] "Days counted" ran at night, and Statistics shows yesterday | M15 | Nothing runs on a schedule locally |
| [ ] A block of one day ends by itself (timer `everyHour`) | M15 | Same |
| [ ] News: a test arrives on your own phone. Then send real news to one town | M15 | Google's servers are not used locally |
| [ ] Two staff members work one day with `docs/STAFF_DAILY_CHECKLIST.md` | M15 | Tests the work, not the program |
| [ ] Staff password email arrives | M05 | No email is sent locally |
| [ ] Login with the authenticator app, also after "New phone" | M05 | No authenticator locally |
| [ ] A disabled staff member is locked out at once | M05 | Repeat with real sessions |
| [ ] The database indexes are ready; audit log filters work | M05 | The emulator needs no indexes |
| [ ] Two active Super Admins exist | M05 | – |
| [ ] "Ratings checked" ran at night (log "Ratings checked") | M16 | Nothing runs on a schedule locally |
| [ ] The login works in the version **from the Play Store**, not only from the USB cable | M16 | Only that one is signed by Google |
| [ ] An update over the version before keeps the login and the language | M16 | Needs two versions in the store |

## 5. Closed test and safety

- [ ] At least 12 people stay in the closed test for 14 days without a break
- [ ] `PILOT.md` section 2: every line works on at least four phone brands
- [ ] `PILOT.md` section 3: the speed was measured on a cheap phone
- [ ] After one week: App Check for Firestore is on **Enforce**; Storage is not (`OPERATIONS.md` section 2)
- [ ] Settings in the portal: unverified apps are refused, and the limits are sensible
- [ ] Only people who need it have a staff account and access to the Firebase project
- [ ] The team practised `OPERATIONS.md` section 4: maintenance on and off, and the last good version
- [ ] Test accounts and invented jobs are deleted from the live project, except the login for Google's reviewers

## 6. Signed off

No open critical or high fault. Critical: safety, private data, or nobody can use the app. High: one of the main ways is broken.

| Area | Name | Date |
|---|---|---|
| Product and Hindi | | |
| Safety and privacy | | |
| Law and Google Play | | |
| Daily work and support | | |

- [ ] 60 workers are checked, at least 5 in each service
- [ ] Google approved the app
- [ ] Soft launch in one part of the town (`PILOT.md` section 1)

## 7. Real payments, separate from the launch

The app can start without this. The live project takes only test money, from the two test phones, until every line is done.

- [ ] Two weeks of test payments with the "Daily check" on every day and no unexplained difference (`TEST_PAYMENTS.md`)
- [ ] Razorpay has verified the business and the bank account
- [ ] Decided with an accountant: GST, whether prices include it, and what the receipt must show
- [ ] A lawyer checked the terms and the refund page. The word "Draft" is gone from both, and there is a contact page
- [ ] One person is responsible for refunds, disputes and the weekly comparison with the bank
- [ ] The website has its own address in Firebase Hosting, with security headers like the portal
- [ ] Live keys and a new webhook secret are in Secret Manager, typed in by the owner: `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`
- [ ] Every test payment is refunded in the portal with "end the plan", while the test keys are still active
- [ ] Decided how the Google Play version sells plans (`docs/decisions/0026-plans-in-the-app.md`)
- [ ] `PAYMENT_MODE` in `functions/src/payments/mode.ts` is `live`, `websiteUrl` in the portal has the address, and the functions are deployed
- [ ] Razorpay dashboard: webhook to `razorpayWebhook` with the events `order.paid`, `payment.authorized`, `payment.captured`, `payment.failed`, `refund.created`, `refund.processed`, `refund.failed` and all of `payment.dispute`
- [ ] Capture is set to automatic in the Razorpay dashboard
- [ ] One real payment of a small amount and its refund worked, and the bank received both
- [ ] The next morning, "Daily check" ran by itself without a difference
