# KaamMitra

Your Local Worker, Just One Tap Away.

| Folder | Contents | Status |
|---|---|---|
| `apps/mobile` | Flutter Android app | M16: everything for the first release is built; the pilot is next |
| `apps/admin` | Next.js admin portal | M15: enquiries, jobs, customers, worker checks, reviews, reports, support, news, statistics, staff, services, localities, settings, audit log |
| `apps/website` | Next.js public site | Not created yet |
| `functions` | Cloud Functions, the only backend | M16: login, services, localities, staff, settings, worker profiles, checks, search, messages, enquiries, bookings, reviews, reports, support, account deletion, news, statistics |
| `packages/contracts` | Error codes and samples shared by apps and backend | Started |
| `data` | The list of localities; see `data/README.md` | Starter list, to be checked |
| `design` | Shared colours | Started |
| `firebase` | Database and file rules; closed unless a rule opens it | Started |
| `docs/planning` | The ten planning documents | Done |

## First run

You need Flutter 3.44 or newer (or fvm) and Android Studio with an Android SDK.

```bash
bash scripts/setup_mobile.sh
cd apps/mobile
flutter run
```

With fvm, write `fvm flutter` instead of `flutter`. The setup script installs packages, analyses the code and runs the tests.

## Backend

```bash
bash scripts/test_backend.sh          # check everything on this computer
bash scripts/test_backend.sh --serve  # run a local backend with sample data
```

This needs Node.js 22 or newer and Java 21, which comes with Android Studio. It uses a local demo project and cannot change live data. To use it in the app, run `bash scripts/run_app.sh`. Codes for login appear in the Terminal and at http://127.0.0.1:4000/auth. In VS Code, choose "KaamMitra local". **Started in any other way, the app uses the live project.** The login page of a development version shows which one it is.

## Everyday work (free, nothing is live)

```bash
bash scripts/dev.sh           # local backend, admin portal and website; stop with Ctrl+C
bash scripts/dev.sh --fresh   # the same, but start again with sample data
bash scripts/dev.sh --stop    # stop one that is still running somewhere
```

- Website for workers: http://localhost:3001. Test payments: `bash scripts/razorpay_test_keys.sh` once, then see `docs/TEST_PAYMENTS.md`
- Portal: http://localhost:3000, `super_admin@example.com` with the password `kaammitra-local`
- Data and logins: http://127.0.0.1:4000
- App, in a second Terminal window: `bash scripts/run_app.sh`. It works with the Android emulator and with a real phone connected by USB

What you enter is saved every two minutes and at Ctrl+C. The Firebase project can stay on the free Spark plan during development. `docs/GO_LIVE_CHECKLIST.md` lists what must be checked on the live project before the launch.

## Admin portal

```bash
bash scripts/test_backend.sh --serve   # first Terminal window: local backend
bash scripts/test_admin.sh --serve     # second window: open http://localhost:3000
bash scripts/test_admin.sh             # check everything
bash scripts/test_website.sh           # the same for the website
bash scripts/deploy_admin.sh           # publish
```

Local logins are printed by the first command. For the live portal, follow `docs/ADMIN_PORTAL_SETUP.md` once.

## Where code goes

```text
apps/mobile/lib/
├── main.dart
├── bootstrap.dart      Connects interfaces to real implementations
├── app/                Routes, guards, tab bars, app-wide settings
├── core/               Design, errors, storage, language and money helpers
├── features/<name>/
│   ├── domain/         Entities and repository interfaces
│   ├── data/           Data sources, models, repository implementations
│   ├── application/    Riverpod providers and controllers
│   └── presentation/   Screens and widgets
└── l10n/               Hindi and English text
```

`features/catalogue` is the example to copy. `test/architecture` fails if a layer is used wrongly.

**Adding a feature:** entity and interface in `domain`, implementation in `data`, provider in `application`, connection in `bootstrap.dart`, screen in `presentation`, route in `app/router`, text in both `.arb` files, then tests.

**Component gallery:** `apps/mobile/lib/app/presentation/gallery_screen.dart` shows them all. No page of the app links to it; in a debug build its address is `/gallery`. Use these components instead of building new ones.

## Before the first release

Follow `docs/GO_LIVE_CHECKLIST.md` from top to bottom.

| Paper | For |
|---|---|
| `docs/OPERATIONS.md` | Backup, warnings, emergencies |
| `docs/store/GOOGLE_PLAY.md` | Texts, pictures and forms for Google Play |
| `docs/PILOT.md` | Testers, speed, a page in Hindi for workers |

```bash
bash scripts/test_app.sh                # test the real app with the local backend
bash scripts/fill_flow.sh               # people to sign in with and jobs in every state, local only
bash scripts/fill_sample.sh             # 300 invented workers, local only
bash scripts/run_app.sh --live          # with the live Firebase project
bash scripts/run_app.sh --speed         # as fast as in the store, for a real phone
bash scripts/create_upload_key.sh       # once, before the first upload
bash scripts/build_release.sh           # check everything and build the file for Google Play
```

The Android ID is `com.appvora.kaammitra`, the same as in Firebase. After publishing on Google Play it can never change.
