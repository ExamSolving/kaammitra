# Going live: checklist

The emulator runs the same functions and database rules as the live project. The points below cannot be tested there. Plan one to two weeks for them **before** the launch. Each module adds its own lines.

## 1. Prepare

- [ ] All checks pass: `bash scripts/test_backend.sh`, `bash scripts/test_admin.sh`, `bash scripts/setup_mobile.sh`
- [ ] Firebase console: plan is **Blaze**, with a budget alert
- [ ] Phone login allows India only, with a test number for the store review
- [ ] Storage is switched on: Firebase console → Storage → Get started, location **asia-south1 (Mumbai)**. The location cannot be changed later
- [ ] Decide about push addresses: `firebase_push_service.dart` uses `getToken()`, which Google will remove one day. Check https://github.com/firebase/firebase-android-sdk/issues/8874. Once it is solved, change to `register()` and `fid`, and test it on real phones
- [ ] Release signing key exists and its SHA-256 fingerprint is in Firebase

## 2. Deploy

```bash
npx firebase-tools@15.40.0 deploy --only firestore,storage,functions
bash scripts/deploy_admin.sh
```

The first deploy with database triggers can stop with a permission message about Eventarc. Wait five minutes and run it again.

- [ ] `functions:artifacts:setpolicy --location asia-south1 --days 1` was run once, so old deploy files do not cost money
- [ ] `docs/ADMIN_PORTAL_SETUP.md` is finished

## 3. Check on the live project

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
| [ ] `refreshRankScores` ran at night (Firebase console > Functions > Logs) | M09 | Nothing runs on a schedule locally |
| [ ] "Call" and "WhatsApp" open the right app on three phone brands, also without WhatsApp | M09 | Needs real phones |
| [ ] A search takes less than 2 seconds on mobile data in Padrauna | M09 | The local connection is fast |
| [ ] A push message arrives with the app open, in the background and closed, on three phone brands (at least Xiaomi and one of Vivo, Oppo or Realme) | M10 | Google's servers are not used locally |
| [ ] The same after a night with battery saving on | M10 | Some brands stop apps |
| [ ] A tap on the message opens the right page; it is in the phone's language and shows the KaamMitra icon | M10 | Same |
| [ ] After signing out, no message arrives on that phone | M10 | Same |
| [ ] Two real phones: send an enquiry with photos, accept it, call each other, open the map | M11 | The whole way with real messages |
| [ ] An enquiry without an answer is closed within 15 minutes after its end, and both people get a message | M11 | Nothing runs on a schedule locally |
| [ ] The job list opens for customer and worker | M11 | The live project needs the indexes |
| [ ] `deleteOldEnquiryPhotos` ran at night (Firebase console > Functions > Logs) | M11 | Same |
| [ ] Two real phones: start, finish, confirm; move a job; cancel one; report a problem | M12 | The whole way with real messages |
| [ ] Work without an answer is completed after 72 hours | M12 | Nothing runs on a schedule locally |
| [ ] The worker gets a reminder at about 9:30 on the morning after open work (`checkOpenBookings`) | M12 | Same |
| [ ] Two real phones: review a finished job, change it, reply; the rating in search changes | M13 | The whole way with real messages |
| [ ] The review lists open, also with a filter by stars, in the app and in the portal | M13 | The live project needs the indexes |
| [ ] `processAccountDeletions` ran at night, and a test account is gone after 7 days: login, photos, database | M14 | Nothing runs on a schedule locally |
| [ ] The lists of reports, questions and accounts to delete open in the portal; the questions open in the app | M14 | The live project needs the indexes |
| [ ] The public page `/delete-account` sends a real SMS and starts the deletion. Its address is in the Play Console, together with `/privacy` | M14 | Google's check for real people is off locally. The page's domain must be allowed under Authentication > Settings |
| [ ] The support number in Settings is real, and somebody answers it | M14 | The app shows it to everybody |
| [ ] Every page of the portal menu opens, with each filter and tab | M15 | The live project needs the indexes |
| [ ] `aggregateDailyStats` ran at night, and Statistics shows yesterday | M15 | Nothing runs on a schedule locally |
| [ ] A block of one day ends by itself (`liftBlocks`) | M15 | Same |
| [ ] News: a test arrives on your own phone. Then send real news to one town | M15 | Google's servers are not used locally |
| [ ] Two staff members work one day with `docs/STAFF_DAILY_CHECKLIST.md` | M15 | Tests the work, not the program |
| [ ] Staff password email arrives | M05 | No email is sent locally |
| [ ] Login with the authenticator app, also after "New phone" | M05 | No authenticator locally |
| [ ] A disabled staff member is locked out at once | M05 | Repeat with real sessions |
| [ ] The database indexes are ready; audit log filters work | M05 | The emulator needs no indexes |
| [ ] Two active Super Admins exist | M05 | – |

## 4. Before inviting people

- [ ] The locality list was checked by someone from Padrauna
- [ ] A lawyer approved the privacy notice and terms. Mention that a worker sees the number of a customer who calls or writes on WhatsApp, and that the app saves a technical address of the phone for notifications
- [ ] A native speaker checked the Hindi text
- [ ] A backup was restored into a test database once
