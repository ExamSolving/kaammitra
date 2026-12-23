# KaamMitra

Your Local Worker, Just One Tap Away.

| Folder | Contents | Status |
|---|---|---|
| `apps/mobile` | Flutter Android app | Started (M00) |
| `apps/admin`, `apps/website` | Next.js admin portal and public site | Not created yet |
| `functions` | Cloud Functions | Not created yet |
| `design` | Shared colours | Started |
| `firebase` | Database and file rules; everything is closed | Started |
| `docs/planning` | The ten planning documents | Done |

## First run

You need Flutter 3.44 or newer (or fvm), Node.js, and Android Studio with an Android SDK.

```bash
bash scripts/setup_mobile.sh
cd apps/mobile
flutter run
```

With fvm, write `fvm flutter` instead of `flutter`. The setup script creates `apps/mobile/android`, analyses the code and runs the tests. Commit the `android` folder and `pubspec.lock` afterwards.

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

## Before the first release

- The Android ID is provisional: `in.kaammitra.app`. To change it, delete `apps/mobile/android` and run `KM_ORG=com.example ./scripts/setup_mobile.sh`. After publishing on Google Play it can never change.
- Release builds are still signed with the debug key from the Flutter template. Module M16 replaces it.
- Hindi text needs review by a native speaker.
