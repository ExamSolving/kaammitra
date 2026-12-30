# Running the live project

For the owner. Everything here needs the live project on the Blaze plan. Do sections 1 to 3 once before the launch.

## 1. Backups

```bash
npx firebase-tools@15.40.0 firestore:databases:update "(default)" --delete-protection ENABLED
npx firebase-tools@15.40.0 firestore:backups:schedules:create --recurrence DAILY --retention 7d
npx firebase-tools@15.40.0 firestore:backups:schedules:create --recurrence WEEKLY --day-of-week SUNDAY --retention 8w
npx firebase-tools@15.40.0 firestore:backups:schedules:list
```

The first line stops anybody from deleting the whole database by mistake. Photos: Google Cloud console > Cloud Storage > the bucket > Protection > soft delete, 7 days.

### Practise a restore

Do it once before the launch and then every three months. It creates a second database beside the real one and changes nothing in the real one.

```bash
npx firebase-tools@15.40.0 firestore:backups:list
npx firebase-tools@15.40.0 firestore:databases:restore --database restore-test --backup <name from the list>
```

1. Wait until `restore-test` appears in the Firebase console under Firestore.
2. Compare three things with the real database: one worker, one finished job, one review.
3. Write down the date and how long it took.
4. Delete the copy, because it costs money. Read the name twice: `npx firebase-tools@15.40.0 firestore:databases:delete restore-test`

A backup holds data and indexes, but not the automatic deletion of old entries. After a real restore, run `deploy --only firestore` again.

## 2. Only our own app may ask (App Check)

| Part | Setting |
|---|---|
| Our functions | Refuse. Already set in the portal under Settings |
| Firestore | Firebase console > App Check > APIs > Cloud Firestore. Watch it for one week of the closed test. Choose **Enforce** when almost all requests are "Verified" |
| Storage | **Do not enforce.** Photos are shown by their address, without this proof. They would all disappear |
| Authentication | Leave it as it is |

App Check for Android needs the SHA-256 fingerprint of the **Google Play signing key**, not only of the upload key: Play Console > the app > App integrity > App signing. Without it, login works on your phone but not in the store version.

## 3. Warnings

| Warning | Where to set it up |
|---|---|
| Cost | Google Cloud console > Billing > Budgets: 50%, 80% and 100%, to two people |
| Errors on the server, and night work that failed | Google Cloud console > Logging > Logs Explorer: paste the filter below, then Actions > Create log alert. At most one message an hour, to two people |
| The app crashes | Firebase console > Crashlytics > alerts. Switch on new problems and sudden increases |

```text
severity>=ERROR AND (resource.type="cloud_run_revision" OR resource.type="cloud_scheduler_job")
```

**Test them:** put a phone with USB debugging on the live project and run this in `apps/mobile`. A report called "Test report from KaamMitra" must appear in Crashlytics.

```bash
flutter run --release --dart-define=TEST_REPORT=true
```

What runs at night, in Indian time:

One timer, `everyNight`, starts at 0:20 and does this one after another. A step that fails is reported ("Scheduled work failed") and does not stop the others.

| Step | Sign that it ran |
|---|---|
| Days counted | Portal > Statistics shows yesterday |
| Ratings checked | Log "Ratings checked" |
| Ranking refreshed | Log "Ranking refreshed" |
| Old enquiry photos deleted | Log |
| Accounts erased | Portal > Support > Accounts to delete is not "Interrupted" |

The other two timers are `everyQuarterHour` (closes old enquiries) and `everyHour` at half past (completes work, ends blocks, plans and reminders, open payments; at 9:30 also open work of yesterday).

"Ratings were wrong and are repaired" means a mistake in the program. Tell the developer the day and the worker's ID.

## Announcing a new version

1. Publish the release in the Play Console and **wait until Google Play offers it**. Look on a phone that has the older version.
2. Portal > Settings > **App update**: enter the new version and what changed, in English and Hindi, one point on each line.
3. "Everybody must update" stays off for normal releases. People can choose "Later" and are asked again after a day. Turn it on only when the old version is unsafe or no longer works.
4. Review changes, write a reason, save. Open apps show it within seconds.

The version is the first part of `version:` in `pubspec.yaml`, for example 0.2.0. The installed app asks Android for it, so it is written nowhere else. Versions up to 1.0.1 always called themselves 0.1.0.

## 4. When something goes wrong

**First protect people, then find the reason.**

| Problem | First step |
|---|---|
| Nothing works, or data may be visible to strangers | Portal > Settings > **Maintenance** on. If data may be exposed, also publish the last good rules (below) |
| A new app version is faulty | Play Console > stop the rollout. Repair it and publish a higher version. Phones cannot go back to an older one |
| The faulty version must not be used at all | After Google has published the repaired one: Settings > App update > new version and "Everybody must update" |
| Functions or rules are faulty | Publish the last good version (below) |
| Data was destroyed | Maintenance on. Restore a copy into a new database, compare, then repair. Never overwrite the real database first |
| A staff account is in wrong hands | Portal > Staff > disable it. Then look at the audit log |
| Bill or SMS suddenly high | Firebase console > Authentication > Settings: check that only India is allowed. Look at the number of SMS per day |

Publish the last good version. Each release has a tag, for example `app-3`:

```bash
git switch --detach app-3
npx firebase-tools@15.40.0 deploy --only firestore:rules,storage,functions
git switch main
```

### Private data was visible to somebody

1. Close the hole. Do not delete logs.
2. Write down: what, since when, how many people, how it was noticed.
3. Call the lawyer the same day. The law decides whom to inform and how fast.
4. Tell the affected people honestly and simply.
5. Afterwards write one page: reason, repair, what prevents it next time.

**Person in charge:** ______________________ **Phone:** ______________________

**If this person cannot be reached:** ______________________

## A push message did not arrive

```bash
npx firebase-tools@15.40.0 functions:log --only sendPush -n 20
```

| In the log | Meaning |
|---|---|
| Nothing for this time | The function is not deployed, or no message was created |
| `Push: no signed-in phone, or not wanted` | The person is signed out, the phone has no address in `users/{uid}/devices`, or it is an offer and offers are switched off |
| `Push: sent` | Google accepted it. Check the notification settings and the battery settings of the phone |
| `Push: gone` | The app was removed from that phone, or its address is old. Open the app there once |
| `Push: failed` | Google did not accept it after three tries. The line before it says why |

One phone belongs to the account that is signed in on it. Signing out ends the messages of that account.
