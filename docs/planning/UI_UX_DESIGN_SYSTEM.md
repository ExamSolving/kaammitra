# KaamMitra: UI/UX Design System

**Document 8 of 10**

---

## 1. Brand idea

A *mitra* is a friend. In a small town, a good worker is found through someone you trust. KaamMitra should feel like that person: calm, clear and dependable.

**Signature element: the job slip (काम की पर्ची).** Local work often runs on a small paper slip. In KaamMitra, every enquiry and booking appears as a digital slip with a notched edge, a slip number, and a coloured status strip on the left. The same slip moves from "Sent" to "Accepted" to "Done", so customer and worker always see the same object. It is used only for jobs. Other cards stay plain.

**What makes it look like KaamMitra and not a template**
- Job slips instead of generic list tiles.
- Trade icons drawn as one custom set, based on real tools.
- Real photographs of local workers, taken with permission. No stock pictures of foreign tradespeople.
- Hindi treated as a main language in layout and type, not as a translation added later.

**Voice:** short, respectful and specific. Use "आप". Say "Ramesh accepted. He will come tomorrow morning", not "Your request has been processed".

**Logo:** supplied by the owner on 23 December 2026 and stored in `design/brand`. The mark joins a K, a home and a handshake.

- Full logo on the first screen and splash. Mark and wordmark in the top bar. Mark alone for the app icon.
- Do not recolour, stretch, outline or add effects to it. Its dark blue needs a light background, so in the dark theme the full logo and the mark stand on white. Only the name in the top bar has a dark version, where "Kaam" is white.
- The orange curve may be used once on a screen, as on the home panel.
- Ask the designer for a vector file (SVG) before printing.

## 2. Colour

**Source:** all brand colours come from the KaamMitra logo.

### Light theme

| Token | Value | Use | Contrast |
|---|---|---|---|
| `primary` | `#0B4FC4` | Main buttons, links, customer mode, verified badge | 7.2 with white |
| `primarySoft` | `#EAF1FE` | Selected background | 6.3 with `primary` text |
| `navy` | `#022366` | Start of the brand gradient | 14.6 with white |
| `onNavyMuted` | `#D6E3FF` | Secondary text on the brand panel | 5.6 on `primary` |
| `orange` | `#FE6800` | Logo curve and decoration only | 2.9 with white: not for text |
| `orangeDeep` | `#B83F00` | Worker mode, work in progress | 5.6 with white |
| `orangeSoft` | `#FFF1E8` | Orange background | 5.1 with `orangeDeep` text |
| `amber` | `#FEA601` | Rating stars, waiting, small highlights | 8.6 with `ink` |
| `ink` | `#0B1B3F` | Main text | 15.9 on canvas |
| `inkMuted` | `#52607A` | Secondary text | 6.0 on canvas |
| `canvas` | `#F5F7FB` | Page background | – |
| `surface` | `#FFFFFF` | Cards and sheets | – |
| `border` | `#E4E9F1` | Card edges and dividers | – |
| `inputBorder` | `#B9C3D3` | Edge of inputs, dropdowns and chips; the visible label above names the field | 1.8 with white |
| `borderStrong` | `#7C8AA3` | Edge of checkboxes, small signs | 3.5 with white |
| `teal` / `tealSoft` | `#0B6E75` / `#E6F5F5` | Service signs only | 5.4 together |
| `violet` / `violetSoft` | `#5B3FB5` / `#F0ECFB` | Service signs only | 6.4 together |
| `success` / `successSoft` | `#1B7F4B` / `#EFF9F3` | Completed | 4.7 together |
| `error` / `errorSoft` | `#C2183C` / `#FDEDF0` | Errors, destructive actions, disputes | 5.3 together |
| `warningText` / `warningSoft` | `#8A5200` / `#FFF4DE` | Warnings | 5.9 together |

**Rules**
- **White text on amber or bright orange is not allowed**, because it is hard to read. Use `ink` on amber and `orangeDeep` for orange text or buttons.
- Error red is a cool crimson, so it is not confused with worker orange.
- One main blue action per screen.
- Amber is an accent, never a large background.
- Colour never carries meaning alone. Add an icon or a word.

### Dark theme

A person chooses Light, Dark or Same as phone under Profile (workers: More) → Settings. Same as phone is the start value. Widgets take every changing colour from `context.palette` (`AppPalette`), so new pages work in both themes without extra code. Never write a fixed colour in a page. Colours that stay the same (brand panel, stars, words on photos) are in `AppColors`.

| Token | Light | Dark |
|---|---|---|
| `primary` | `#0B4FC4` | `#8FB6FF` |
| `primarySoft` | `#EAF1FE` | `#182D57` |
| `orangeDeep` | `#B83F00` | `#FF9D66` |
| `orangeSoft` | `#FFF1E8` | `#3D2418` |
| `ink` | `#0B1B3F` | `#EAF0FC` |
| `inkMuted` | `#52607A` | `#A7B5D1` |
| `canvas` | `#F5F7FB` | `#0A1224` |
| `surface` | `#FFFFFF` | `#131E36` |
| `border` | `#E4E9F1` | `#243250` |
| `borderStrong` | `#7C8AA3` | `#7384A6` |
| `success` | `#1B7F4B` | `#5FD39A` |
| `successSoft` | `#EFF9F3` | `#12342C` |
| `error` | `#C2183C` | `#FF8FA3` |
| `errorSoft` | `#FDEDF0` | `#40192A` |
| `warningText` | `#8A5200` | `#FFC766` |
| `warningSoft` | `#FFF4DE` | `#3A2C14` |
| `inputBorder` | `#B9C3D3` | `#3A4B6E` |
| `teal` | `#0B6E75` | `#5CCBD2` |
| `tealSoft` | `#E6F5F5` | `#10343B` |
| `violet` | `#5B3FB5` | `#BBA8FF` |
| `violetSoft` | `#F0ECFB` | `#2B2553` |
| `primaryFill` | `#0B4FC4` | `#2A66DC` |
| `orangeFill` | `#B83F00` | `#C44A08` |
| `errorFill` | `#C2183C` | `#CF2A4C` |
| `onAccent` | `#FFFFFF` | `#0A1224` |
| `sheet` | `#FFFFFF` | `#18243F` |
| `notice` | `#0B1B3F` | `#2A3A5E` |
| `shadow` | `#022366` | `#000000` |

- `primary`, `orangeDeep` and `error` are for words, icons and lines. Filled buttons use `primaryFill`, `orangeFill` and `errorFill` with white words.
- A test checks a contrast of at least 4.5 for words in both themes.

### Status colours

| Status | Colour | Icon | Hindi label |
|---|---|---|---|
| Sent, waiting | Amber | Clock | भेजा गया |
| Accepted, confirmed | Blue | Check | स्वीकार हुआ |
| Work in progress | Orange | Tool | काम चल रहा है |
| Please confirm | Amber | Question | पुष्टि करें |
| Completed | Green | Double check | पूरा हुआ |
| Declined, cancelled, expired | Grey | Cross | रद्द / समाप्त |
| Disputed | Red | Alert | शिकायत दर्ज |

A native Hindi speaker from the region should approve all Hindi text.

## 3. Typography

- **Headings:** Anek (Latin and Devanagari). The family also covers several other Indian scripts, which helps future languages.
- **Body:** Hind (Latin and Devanagari), made for interface text.
- Both are open-source fonts. Confirm the licence files and bundle only needed weights and scripts.

| Style | Size / line height | Weight | Use |
|---|---|---|---|
| Display | 28 / 36 | 700 | Welcome, main success |
| Title large | 22 / 30 | 700 | Screen title |
| Title | 18 / 26 | 600 | Section, worker name |
| Body large | 16 / 26 | 400 | Main reading text, inputs |
| Body | 14 / 22 | 400 | Secondary text |
| Label | 14 / 20 | 600 | Buttons, tabs |
| Caption | 12 / 18 | 500 | Time, helper text; the smallest size |

Devanagari needs room above and below the letters. The line heights allow for this, so never reduce them. Layouts must work at 200% text size. Numbers use Latin digits, with aligned figures for prices.

## 4. Spacing, shape and depth

| Token | Values |
|---|---|
| Spacing | 4, 8, 12, 16, 20, 24, 32, 40, 48 |
| Screen margin | 16 on phones, 24 on wide screens |
| Radius | 10 small signs, 14 inputs and buttons, 18 cards, 26 sheets, full for chips |
| Elevation | Soft navy shadow on cards (`cardShadow` of the palette), stronger for sheets and dialogs |
| Touch area | At least 48 × 48 |

## 5. Motion

- 120 ms for press, 200 ms for state change, 280 ms for screens and sheets. Ease out when entering, ease in when leaving.
- **One memorable moment:** when a worker accepts, the slip's status strip fills and a stamp appears with a light vibration.
- Skeletons fade gently. No bouncing or endless decoration.
- If the phone asks for reduced motion, use fades only.
- Test on a phone with 3 GB of memory. If motion drops frames there, remove it.

## 6. Components

### Buttons

| Type | Look | Use |
|---|---|---|
| Primary | Blue fill, white text, 52 high | One main action |
| Secondary | Blue outline | Alternative |
| Text | Blue text | Low emphasis |
| Destructive | Red fill or outline | Cancel a job, delete an account |
| Call / WhatsApp | Icon and word | Contact bar on a worker profile |

States: normal, pressed, focused, loading (width does not change), disabled with a reason nearby. Button text states the action: "Send enquiry", not "Submit".

### Inputs

- Label always visible above the field. Example text is not a label.
- Error appears below in plain words with an icon.
- Correct keyboard for phone, number and PIN code.
- OTP: one field with automatic reading where supported, paste allowed, resend timer.
- Prefer choices, sliders and chips over typing.
- Long forms are split into steps and saved.
- **Dropdown** (`AppSelectField`): looks like an input with an arrow and opens a bottom sheet with large rows. The chosen row has a tick. Used for more than 4 choices; fewer choices stay visible as chips or cards.
- The main button of a form stays at the lower edge (`PageBody`), above the keyboard.

### Cards

| Card | Content |
|---|---|
| Worker card | Photo, name, badge, service, rating and count, distance, starting price, availability |
| Sponsored worker | Same card with a "Sponsored / प्रायोजित" label; no other visual advantage |
| Job slip | Notched edge, status strip, slip number, service, person, date, one next action |
| Service tile | Sign in the upper left corner, name in the middle, soft wash of the service colour; 2 across, a last single card is low and as wide as the page |
| Plan panel (website) | Price, period, limits, exact end date |
| Review | Stars, date, comment, worker reply |

### Navigation

- Bottom bar with 4 tabs and labels, only on the 4 main pages. Pages below them have a back arrow and, when there is one, the main action at the lower edge.
- Customer mode uses a blue accent. Worker mode uses orange and shows "Worker mode" in the header, so that people know where they are.
- Mode switch lives in Profile. It needs one confirmation the first time.
- Back always returns to the previous place and keeps the scroll position.

### Dialogs and bottom sheets

- **Dialogs** only for actions that are hard to reverse. The title says what will happen and buttons name the actions.
- **Bottom sheets** for filters, reasons, time slots and locality. They have a handle, title and close button, and move above the keyboard.
- Never place one on top of another.

### Parts of a page

| Part | Use |
|---|---|
| `PageScroll`, `PageBody` | Content of a page; fixed main action |
| `SectionHeader`, `FormSection` | Title of a part, with a number or a short way to more |
| `RowGroup`, `AppRow`, `InfoRow` | Lists of settings and facts in one card |
| `NoticeBox`, `StatusPill`, `StepBar` | Hints, state of a job, progress in a form |
| `JobProgress` | Request, Agreed, Work, Done on the job page |

### Loading, empty, error and success

| State | Design |
|---|---|
| Loading | Skeleton in the shape of the real content after 200 ms; saved content stays visible while refreshing |
| Empty | Small tool illustration, one sentence, one useful action |
| No internet | Banner with saved content still visible; actions that need internet explain why |
| Error | What happened, what to do, retry; a short code for support |
| Success | Clear result and next step |

| Moment | Text |
|---|---|
| No worker found | "No plumber here yet. Try a nearby area or ask us to find one." |
| No jobs | "Your jobs will appear here. Find a worker to begin." |
| New worker, no enquiries | "Your profile is live. Add work photos to get more enquiries." |
| Enquiry expired | "Ramesh did not reply in time. These workers are available." |
| Payment pending | "Payment is being checked. Please do not pay again." |

### Notices and trust elements

- Snackbar for small confirmations with Undo where possible.
- Verified badge: blue tick and word. Tapping explains what was checked and what was not.
- Price note: "Estimate. Agree on the final price before work begins."

## 7. Main screens

| Screen | Order of content |
|---|---|
| Customer home | Locality, brand panel with search, open work if any, services, workers nearby, how it works |
| Results | Service and locality, filter chips, up to 3 sponsored, workers, end message |
| Worker profile | Photo and trust facts, contact bar fixed at bottom, price, work photos, reviews, report |
| Enquiry form | Problem, photos, when, where, check and send; about 60 seconds to complete |
| Job detail | Slip, progress in 4 steps with the next action, contact and address, history, report |
| Worker dashboard | Availability switch, new enquiries, today's jobs, rating, one profile tip |
| Worker onboarding | 6 short steps with progress and a help call button on each |

## 8. Icons and images

- One set, 24 px grid, 2 px line, rounded ends, with a filled version for the active tab.
- Trade icons show the clearest tool: tester, pipe wrench, saw, brush, trowel. Test them with 5 local people without labels.
- Portfolio photos have a 4:3 crop. Avatars show initials if there is no photo.
- Low-quality placeholders appear while pictures load.

## 9. Language

- Hindi is suggested when the phone uses Hindi. The first screen always offers both.
- Allow 40% more width for text. Do not fix button widths.
- Avoid sentences built from separate pieces.
- Service names use words people say. "प्लंबर" is clearer than a formal translation.
- Later languages need a translation file, font check and native reviewer. Screens do not change.

## 10. Accessibility

- Text contrast at least 4.5:1, and 3:1 for icons and outlines.
- Screen reader labels for icons, ratings and status.
- Logical focus order and visible focus on the web.
- No action depends only on a swipe or long press.
- Works at 200% text size and on a 320 px wide screen.

## 11. Responsive behaviour

| Width | Mobile app | Admin and website |
|---|---|---|
| Under 600 | One column | Website: one column. Admin: verification only |
| 600–1,023 | Two-column results, centred forms | Collapsed side navigation |
| 1,024 and over | – | Full side navigation, table and detail panel |

**One source:** `design/tokens.json` generates the Flutter theme and the web CSS variables. Web components are built separately in React and checked against the same specifications.

**Admin style:** same colours and type but denser: 40 px rows, fixed table header, filters kept in the address, and red only for destructive actions.

## 12. Checking the design

1. Test the enquiry form and worker onboarding as paper or clickable prototypes with 5 customers and 5 workers in Padrauna before M07 and M11.
2. Success: 4 of 5 people finish without help.
3. Review every screen in Hindi, English, large text, no internet, and empty states.
4. Store components in a gallery screen available in debug builds, with automatic image comparison.
