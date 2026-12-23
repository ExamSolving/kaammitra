# KaamMitra

Your Local Worker, Just One Tap Away.

| Folder | Contents | Status |
|---|---|---|
| `apps/mobile` | Flutter Android app | M04: services and localities |
| `apps/admin`, `apps/website` | Next.js admin portal and public site | Not created yet |
| `functions` | Cloud Functions, the only backend | M04: login, services and localities |
| `packages/contracts` | Error codes and samples shared by apps and backend | Started |
| `data` | The list of localities; see `data/README.md` | Starter list, to be checked |
| `design` | Shared colours | Started |
| `firebase` | Database and file rules; everything is closed | Started |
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

This needs Node.js 22 or newer and Java 21, which comes with Android Studio. It uses a local demo project and cannot change live data. To use the local backend from the Android emulator, run `flutter run --dart-define=EMULATOR_HOST=10.0.2.2`. Codes for login appear in the Terminal and at http://127.0.0.1:4000/auth. A real phone uses the live project.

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

**Component gallery:** in a debug build, open Profile (or More in worker mode) and tap the palette icon. Use these components instead of building new ones.

## Before the first release

- The Android ID is `com.appvora.kaammitra`, the same as in Firebase. After publishing on Google Play it can never change.
- Release builds are still signed with the debug key from the Flutter template. Module M16 replaces it.
- Hindi text needs review by a native speaker.
