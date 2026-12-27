# 0020: Plans over time, refunds and daily comparison

**Date:** 27 December 2026

M19 completes the payment part. It still runs with test money on the owner's computer only. `functions/src/payments/mode.ts` is the one switch for real money.

| Choice | Reason |
|---|---|
| Each period knows the money it stands for (`valuePaise`, `valueFrom`), used up evenly until its end | An upgrade turns unused money into days. However often somebody changes, never more is counted than was paid |
| Extra days are rounded down | Product requirements, section 9.4 |
| A smaller plan waits as `scheduled` and starts after the current one. Only one can wait | The larger plan is paid. Two waiting plans would be hard to understand |
| The waiting plan moves when the plan before it gets longer or ends early | No gap and no lost days |
| If the hourly job fails for more than 3 days, a waiting plan starts with its full length | A fault of ours costs no paid days |
| Reminders 7, 3 and 1 days before, and at the end. Between 9:00 and 20:00 only, and none when a plan follows | The messages do not mention buying, because of Google Play's rules |
| A refund is saved first, then sent with its own ID as key. Without an answer the hourly job sends it again | The money can never go back twice |
| The plan ends only when Razorpay has accepted the refund | A refused refund changes nothing |
| Ending a refunded plan brings the one before it back, with its own end | It was paid separately |
| A plan inside a newer one cannot be ended. The newer payment comes first | Its days are part of the newer plan |
| Admins return up to ₹500 for one payment, all refunds together. A Super Admin has no limit | Security plan, section 5 |
| Refunds made in Razorpay's dashboard are found and shown under "To check" | Somebody must decide about the plan |
| Disputes do not end a plan. They appear under "To check" with the last day to answer | There is no decision yet |
| Every night yesterday is compared in both directions, and paid plans with their payments | A webhook can get lost for good |

**Not automatic:** settlements with the bank (weekly, by staff, in the Razorpay dashboard) and tax invoices (decision about GST).

**To stop sales at once:** portal > Settings > "Start a payment" = 0. Payments on their way are still finished.
