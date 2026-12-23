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

**Logo direction:** a wordmark with a simple mark that joins a tool and a handshake or knot. It must work at 24 px and in one colour. Commission it after the trademark check (decision D13).

## 2. Colour

### Light theme

| Token | Value | Use | Contrast |
|---|---|---|---|
| `primary` | `#1746A2` | Main buttons, links, active navigation | 8.6 with white |
| `primarySoft` | `#EAF0FC` | Selected background | 7.6 with `primary` text |
| `teal` | `#0B7A75` | Verified badge, availability, worker mode accent | 5.2 with white |
| `tealSoft` | `#E4F4F3` | Teal background | 4.6 with `teal` text |
| `amber` | `#F5A623` | Rating stars, urgent flag, small highlights | 7.9 with `ink` |
| `ink` | `#14213D` | Main text | 15.1 on canvas |
| `inkMuted` | `#52607A` | Secondary text | 6.0 on canvas |
| `canvas` | `#F7F9FC` | Page background | – |
| `surface` | `#FFFFFF` | Cards and sheets | – |
| `border` | `#D9E0EA` | Decorative dividers | – |
| `borderStrong` | `#7C8AA3` | Input outline | 3.5 with white |
| `success` | `#1B7F4B` | Completed | 5.0 with white |
| `successSoft` | `#EFF9F3` | Completed background | 4.7 with `success` text |
| `error` | `#C0312B` | Errors, destructive actions | 5.7 with white |
| `errorSoft` | `#FDEEED` | Dispute background | 5.0 with `error` text |
| `warningText` / `warningSoft` | `#8A5200` / `#FFF4DE` | Warnings | 5.9 together |

**Rules**
- **White text on amber is not allowed.** Its contrast is only 2.0. Use `ink` on amber.
- One main blue action per screen.
- Amber is an accent, never a large background.
- Colour never carries meaning alone. Add an icon or a word.

### Dark theme (Later)

Build with named tokens from M01 so that dark mode needs no screen changes. Starting values: background `#0E1626`, text `#E8EDF7` (15.4), secondary text `#A9B5CB` (8.8), blue `#9DBDFF` with dark text (9.6), teal `#5CD0C8` (9.7).

### Status colours

| Status | Colour | Icon | Hindi label |
|---|---|---|---|
| Sent, waiting | Amber | Clock | भेजा गया |
| Accepted, confirmed | Blue | Check | स्वीकार हुआ |
| Work in progress | Teal | Tool | काम चल रहा है |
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
| Radius | 8 inputs and chips, 12 cards, 20 sheets, full for avatars |
| Elevation | 0 page, 1 card (border and faint shadow), 3 sheet, 4 dialog |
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

### Cards

| Card | Content |
|---|---|
| Worker card | Photo, name, badge, service, rating and count, distance, starting price, availability |
| Sponsored worker | Same card with a "Sponsored / प्रायोजित" label; no other visual advantage |
| Job slip | Notched edge, status strip, slip number, service, person, date, one next action |
| Service tile | Icon and name, 4 across on normal phones, 3 on small ones |
| Plan panel (website) | Price, period, limits, exact end date |
| Review | Stars, date, comment, worker reply |

### Navigation

- Bottom bar with 4 tabs and labels always visible.
- Customer mode uses a blue accent. Worker mode uses teal and shows "Worker mode" in the header, so that people know where they are.
- Mode switch lives in Profile. It needs one confirmation the first time.
- Back always returns to the previous place and keeps the scroll position.

### Dialogs and bottom sheets

- **Dialogs** only for actions that are hard to reverse. The title says what will happen and buttons name the actions.
- **Bottom sheets** for filters, reasons, time slots and locality. They have a handle, title and close button, and move above the keyboard.
- Never place one on top of another.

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
- Verified badge: teal tick and word. Tapping explains what was checked and what was not.
- Price note: "Estimate. Agree on the final price before work begins."

## 7. Main screens

| Screen | Order of content |
|---|---|
| Customer home | Locality, search, service tiles, active job slip if any, available workers, support |
| Results | Service and locality, filter chips, up to 3 sponsored, workers, end message |
| Worker profile | Photo and trust facts, contact bar fixed at bottom, price, work photos, reviews, report |
| Enquiry form | Problem, photos, when, where, check and send; about 60 seconds to complete |
| Job detail | Slip with timeline, next action, contact, cancel or report |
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
