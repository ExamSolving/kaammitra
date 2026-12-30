# 0019: Payments with Razorpay, test mode

**Date:** 27 December 2026

**Payments in the app and on the live project:** see 0026.

**Continued in** `0020-money-over-time.md`, which replaces the line about another plan and the list at the end.

M18 takes **test money on the owner's computer only**. Real money starts after M19 (refunds, reconciliation, change of plan) and after Razorpay has verified the business.

| Choice | Reason |
|---|---|
| The payment functions are published on the local emulator only (`functions/src/index.ts`), and `payments/keys.ts` accepts only `rzp_test_` keys there | A test payment on the live project would give plans away. A live key here would take real money |
| Keys are in `functions/.secret.local`, written by `scripts/razorpay_test_keys.sh`, never in Git or in an app | The secret can sign payments |
| Only `payments/settle_payment.ts` starts a paid plan, in one transaction, while `fulfilledAt` is empty | Browser, webhook, staff and hourly job may all report the same payment |
| A signature only opens the door. The state and the amount always come from Razorpay's own API | The browser can be manipulated |
| Our record is saved before the order is created; a retry looks for the order by its receipt number | A lost answer never creates two orders |
| Orders do not set the capture mode. Approved payments are captured by us, whatever the dashboard says | Works also when the dashboard setting is forgotten |
| An open order is checked every hour for a day | Finds payments whose webhook got lost |
| Another plan cannot be bought beside a running paid plan. If it happens anyway, staff see it under "To check" | Credit for unused days belongs to M19 |
| Days are counted after the current end of the same plan, and after the free trial | Paying early costs nothing |
| A pay link holds 32 random bytes behind `#`. Only their fingerprint is saved | No server log and no staff member can read a working link later |
| `payments` hold no name and no number; the payer's email and phone from Razorpay are not saved | Nothing to erase when an account is deleted |

**Not possible locally:** Razorpay cannot reach this computer, so its webhook never arrives. `scripts/test_webhook.sh` sends the same kind of message with the local signature. Scheduled jobs do not run in the emulator either; use "Ask Razorpay again" in the portal.

**Before going live (M19):** refunds, daily comparison, change of plan, `keys.ts` for live keys in Secret Manager, export of the functions, webhook address in the dashboard, Hosting site and security headers for `apps/website`, lawyer's refund text, contact page.
