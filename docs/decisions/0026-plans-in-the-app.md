# 0026: New limits, and plans in the app

- **Date:** 30 December 2026
- **Status:** accepted. It changes 0018 and 0019. The owner decided the limits.

| | Free (default) | Starter ₹99 / ₹269 | Professional ₹199 / ₹539 |
|---|---|---|---|
| Services | 1 | 3 | no limit |
| Work photos | 1 | 10 | 30 |
| Distance | 3 km | 12 km | no limit |

| Choice | Reason |
|---|---|
| "No limit" is saved as 30 services and 500 km | Every rule stays a simple comparison. One record holds at most 1,500 search keys, nearest places first |
| Portal: one button puts all recommended plans on sale | Five plans by hand invite mistakes. Bought plans keep their limits |
| The plans on sale are also in `app_config/public.plans.offer` | The app and the website read this record anyway, so showing plans costs no further read |
| New workers choose a plan as step 2. Free is selected | Leaving it at Free costs no request |
| A larger plan is saved as a wish (`workers.chosenTier`). The worker may fill in everything for it. Customers see only what is paid | Nothing has to be entered twice, and nobody gets something without a verified payment |
| Payment only after approval | A refused worker would need a refund, and days would pass while waiting |
| Payment in the app with Razorpay's own window. The backend asks Razorpay itself before a plan starts | As on the website, see 0019 |
| `PAYMENT_MODE` is `test`: test keys, and only the two test phones can pay | Everybody else would get plans for play money |
| Payment checks run inside `everyHour` and `everyNight` | A fourth timer would cost money each month |
| In test mode there is no webhook function | The answer of the app and the hourly check are enough |

## Google Play

The version for Google Play shows the plans without prices and sells nothing (`core/config/plan_sales.dart`). Google asks for its own billing for features inside an app. In India another payment system may stand beside it, not instead of it, and the developer has to join that programme and report each payment. Whether a listing for a plumber counts as such a feature is our careful reading, not an answer from Google. Before a Play version sells plans, the owner decides between joining the programme and selling on the website only.
