# 0001: Mobile foundation

**Date:** 23 December 2026

| Choice | Reason |
|---|---|
| Flutter 3.44 (Dart 3.12) or newer | Works with the version installed on the development Mac. Upgrade to the current stable before release |
| `material_ui` package | Newer Flutter versions deprecate the built-in Material library, so upgrading later needs no rewrite |
| Riverpod without code generation | Few providers so far; avoids a build step. Review when models grow |
| Real implementations connected only in `bootstrap.dart` | Screens and tests never depend on a data layer |
| Work directly in production (owner, 23 December 2026) | One Firebase project, one app version and simpler steps. New work is tested with the Firebase emulator before it reaches real data |
| Bundled starter catalogue | Lets the app run before Firebase projects exist. M04 replaces it |
| Fonts bundled as separate Latin and Devanagari files | Works offline; Devanagari is used as a fallback font |
| Android ID `com.appvora.kaammitra` | Chosen by the owner when registering the app in Firebase |
| Firebase connected through `google-services.json` | One app and one project, so no generated options file is needed |
