# KaamMitra: Flutter Project Structure

**Document 4 of 10** · Covers the Flutter app and the independent Next.js admin project. The structure is created in M00. No project has been created.

---

## 1. One repository

```text
kaammitra/
├── apps/
│   ├── mobile/                 Flutter Android app: customer and worker modes
│   ├── admin/                  Next.js admin portal, independent releases
│   └── website/                Next.js public site: plans, checkout, legal pages
├── packages/
│   ├── contracts/              JSON: error codes and sample requests, tested by both languages
│   └── web_ui/                 React components for admin and website
├── design/tokens.json          One source for colours, spacing and type
├── functions/                  Cloud Functions (TypeScript), the only backend
├── firebase/                   Rules, indexes, seed data, rule tests
├── docs/                       These planning documents and decisions
└── .github/workflows/          Automated checks
```

- Flutter is one app, so it needs no separate Dart packages. Dart code is split into packages only if a second Flutter app is created.
- The web apps, functions and TypeScript packages share one npm workspace. Functions are bundled before deployment so that the shared code goes with them.

**Keeping Dart and TypeScript in step.** The two languages cannot share classes. Three checks prevent differences:
1. `packages/contracts` holds the error codes and sample requests and responses as JSON.
2. Dart and TypeScript tests both run against these files.
3. `design/tokens.json` generates both the Flutter theme values and the web CSS variables.

## 2. Mobile app

```text
apps/mobile/
├── lib/
│   ├── main.dart
│   ├── bootstrap.dart              Start-up, error capture, App Check
│   ├── app/
│   │   ├── app.dart
│   │   ├── router/                 Routes, guards, shells, deep links
│   │   └── providers/              App-wide providers only
│   ├── core/
│   │   ├── config/                 Environment and remote configuration
│   │   ├── design/                 Generated tokens, theme, shared widgets, icons
│   │   ├── firebase/               Function client and shared mapping
│   │   ├── errors/                 Error mapping to user messages
│   │   ├── network/                Connectivity, retry, request IDs
│   │   ├── services/               Location, dialler, image tools, analytics
│   │   ├── storage/                Small local preferences and cache
│   │   └── utils/                  Dates, currency, phone formatting
│   ├── features/
│   │   ├── auth/                   Shared
│   │   ├── catalogue/              Shared: services and localities
│   │   ├── notifications/          Shared
│   │   ├── support/                Shared: tickets, reports, blocking, deletion
│   │   ├── jobs/                   Shared: enquiry and booking core
│   │   ├── reviews/                Shared
│   │   ├── customer_home/          Customer
│   │   ├── discovery/              Customer: search, lists, worker profile
│   │   ├── customer_profile/       Customer: profile, addresses, favourites
│   │   ├── worker_onboarding/      Worker
│   │   ├── worker_dashboard/       Worker
│   │   ├── worker_profile/         Worker: edit, portfolio, availability
│   │   ├── worker_plan/            Worker: read-only plan status (Release 2)
│   │   └── worker_insights/        Worker: analytics (Release 2)
│   └── l10n/                       app_en.arb, app_hi.arb
├── assets/
├── test/
├── integration_test/
└── android/
```

## 3. Inside a feature

Example: `features/jobs/`

```text
jobs/
├── domain/
│   ├── repositories/       jobs_repository.dart         Interface
│   └── use_cases/          create_enquiry.dart          Only where there is real logic
├── data/
│   ├── data_sources/       jobs_remote_data_source.dart
│   ├── models/             enquiry_model.dart
│   └── repositories/       jobs_repository_impl.dart
├── application/
│   ├── enquiry_form_controller.dart
│   ├── enquiry_list_controller.dart
│   └── jobs_providers.dart
└── presentation/
    ├── customer/           Screens for the customer
    ├── worker/             Screens for the worker
    └── widgets/            Shared by both
```

## 4. Layers

| Layer | Contains | May depend on | Must not contain |
|---|---|---|---|
| Presentation | Screens and widgets | Application, `core/design` | Firebase, business rules |
| Application | Riverpod controllers and screen state | Domain | Widgets, Firebase types |
| Domain | Entities, repository interfaces, use cases | Nothing but Dart | Flutter, Firebase, JSON |
| Data | Repository implementations, models, data sources | Domain, Firebase | Widgets |

**Entity and model.** An entity is what the app thinks about (`Booking`). A model is how Firestore stores it, including timestamps and missing fields. Mapping happens only in the data layer, so a storage change stays in one place.

**Repository and data source.** A data source makes one kind of call. A repository combines sources, applies caching and converts technical errors to domain errors.

**Use cases.** Create one only when it holds a rule or combines repositories. A class that only passes a call through adds nothing.

## 5. State and dependency injection

- Riverpod provides both state management and dependency injection. No second injection library.
- Repositories are exposed as interfaces, so tests replace them with fakes.
- Each screen has one controller and one immutable state.
- Loading, data and error are always represented. Lists also have empty and "loading more".
- Providers are disposed when unused, except session, configuration and catalogue.
- Live streams are limited to the active job, the enquiry list on the worker dashboard and the unread count.
- Signing out clears every user-specific provider and cached file.

**Code generation:** use it for data models. Use it for Riverpod only if the stable version at M00 makes it clearly simpler. Record the choice in `docs/decisions`.

## 6. Navigation

GoRouter with two shells:

| Shell | Tabs |
|---|---|
| Customer | Home, Jobs, Saved, Profile |
| Worker | Dashboard, Jobs, Profile, More |

```text
/start
/login  /login/otp
/c/home
/c/search?service=&area=
/c/worker/:workerId
/c/enquiry/new?worker=
/c/jobs  /c/jobs/:id
/w/onboarding/:step
/w/dashboard
/w/jobs  /w/jobs/:id
/w/plan
/notifications  /support  /settings
```

**Guard order:** maintenance, forced update, account status, sign-in for the route, consent, required profile, mode.

Guards improve the experience only. The backend checks every permission again.

A guest who taps "Send enquiry" returns to the same worker after login. Notification links contain only a type and an ID. Private details are never placed in a link.

## 7. Customer and worker without duplication

| Shared | Separate |
|---|---|
| Booking entity, repository and status rules | Job screens and actions |
| Review, notification and support features | Home and dashboard |
| Design system and form fields | Navigation shell |
| Catalogue and locality data | Discovery (customer), onboarding (worker) |

**Import rules:**
- `customer_*` and `worker_*` features never import each other.
- A feature uses another feature only through its domain interface or application providers.
- `core` never imports a feature.
- These rules are checked automatically in continuous integration.

## 8. Shared widgets

- Used across the app without domain data: `core/design`.
- Used by several mobile features and aware of domain data, such as a job card: the owning feature's `presentation/widgets`.
- Used once: beside its screen. Move it only when a second use appears.

## 9. Localisation

- English and Hindi files from M01. No visible text in widgets.
- Catalogue names are stored as language maps, for example `{"en": "Plumber", "hi": "प्लंबर"}`. A missing language falls back to Hindi and then English.
- Functions return error codes, not sentences. Each app translates them.
- The admin portal starts in English. Its text is kept in files so that Hindi can be added for field staff.
- Notification templates are stored per language on the backend.
- Dates, plurals and rupee amounts use locale formatting.
- A check fails if a key is missing in either language.

## 10. Admin project (Next.js)

```text
apps/admin/
├── src/
│   ├── app/                        App Router: pages and layouts only
│   │   └── (portal)/               Shows the login, or the side navigation
│   │       ├── page.tsx            Overview
│   │       ├── workers/            List, view, verification queue
│   │       ├── customers/
│   │       ├── catalogue/
│   │       ├── operations/         Enquiries, bookings, disputes
│   │       ├── moderation/         Reviews, reports
│   │       ├── support/
│   │       ├── communications/
│   │       ├── reports/
│   │       ├── staff/              Staff, audit log, configuration
│   │       ├── billing/            Release 2
│   │       └── growth/             Release 2
│   ├── features/                   One folder per area above, plus staff_auth
│   │   └── workers/
│   │       ├── api/                Firestore reads and function calls
│   │       ├── hooks/              Loading, filters, actions
│   │       ├── components/
│   │       └── types.ts
│   ├── lib/                        Firebase client, App Check, permissions, errors
│   └── components/                 Portal-only shared parts: table, reason dialog
├── e2e/                            Browser tests
└── next.config.ts                  Static build setting
```

| Topic | Choice |
|---|---|
| Rendering | Static build with client components, because every page is behind a login |
| Data | Firebase web SDK for permitted reads; Cloud Functions for every change |
| Server state | TanStack Query for caching, loading and retry |
| Tables | Own `DataTable`. Add TanStack Table when a screen needs sorting or column choice |
| Forms | Plain React forms; the backend validates. Add React Hook Form for the first long form (M07 or M08) |
| Styling | Tailwind CSS using KaamMitra tokens, with accessible base components |
| Language level | TypeScript in strict mode |

**Rules**
- Pages in `app/` stay thin. Logic lives in `features/`.
- Components never call Firebase directly. They use the feature's `api` and `hooks`.
- Navigation shows only what the role allows, but this is for convenience. Rules and functions make the real decision.
- Privileged actions need a reason and show the affected record before confirmation.
- No secret may be placed in the project. Every value in a static build is public.
- Built for screens 1,024 px and wider. Verification also works on a phone, because staff do it in the field.
- Deployed at its own address, with its own App Check registration, and marked so that search engines ignore it.

Versions are pinned at the start of M00 after checking current stable releases.

## 11. Mobile dependencies

| Need | Approach |
|---|---|
| Firebase | Official FlutterFire packages |
| Maps | Official Google Maps package |
| Calls and WhatsApp | System link through `url_launcher` |
| Images | Maintained picker, cropper, compressor and cache packages |
| Razorpay | **Not in the mobile app** under decision D1; checkout runs on the website |

Before adding a package, check its maintenance, licence, size and requested permissions. Versions are pinned and updated monthly.

**Permissions requested:** notifications, approximate and precise location while in use (optional), and camera only when taking a photo. Contacts, call logs, SMS and background location are never requested.

## 12. Naming and quality

- Files `snake_case`, types `PascalCase`, features named after what the user does.
- Screens end in `Screen`, controllers in `Controller`, storage classes in `Model`.
- No file should need to exceed about 300 lines. Split by responsibility, not by line count.
- Every pull request passes formatting, static analysis, tests, import rules and translation checks.
