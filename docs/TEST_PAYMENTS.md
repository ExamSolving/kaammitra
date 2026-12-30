# Test payments on this computer

No real money moves. All of this uses the local database.

## Once

1. Razorpay dashboard: switch to **Test Mode**, then Account & Settings > API Keys.
2. `bash scripts/razorpay_test_keys.sh` and enter Key ID and Key Secret.
3. `bash scripts/dev.sh --stop`, then `bash scripts/dev.sh`.
4. `bash scripts/fill_flow.sh` for sample workers.
5. Portal (http://localhost:3000) > Plans: "Use recommended plans", then switch plans on.

## On the live project, still with test money

The live functions take only test keys, and only from the two test phones (`TEST_PAYERS` in `functions/src/payments/mode.ts`).

1. Save both test keys. Each command asks for the value:
   ```bash
   npx firebase-tools@15.40.0 functions:secrets:set RAZORPAY_KEY_ID
   npx firebase-tools@15.40.0 functions:secrets:set RAZORPAY_KEY_SECRET
   ```
2. Deploy: `npx firebase-tools@15.40.0 deploy --only functions,firestore,hosting`
3. Portal > Plans: "Use recommended plans", then switch plans on.
4. `flutter run` on the phone of the approved test worker: Profile > My plan > Starter > Pay. UPI `success@razorpay`.

## Every case

Sign in on http://localhost:3001 as Ramesh, `90000 20001`. The code appears in the window of `dev.sh`.

| Try this | Expected |
|---|---|
| Starter, pay by UPI with `success@razorpay` | "Your plan is active" with a receipt number. App > More > My plan shows Starter. Portal > Payments shows "Paid" |
| UPI `failure@razorpay` | Declined, no plan. A second try works |
| Close the window without paying | A note with "Check payment". No plan |
| Pay, and close the page as soon as Razorpay says "successful". Then `bash scripts/test_webhook.sh` | 400, 200, 200 and "Result: paid" |
| Reload the page after paying | The same result, no second plan |
| Buy Starter again | The days are added at the end |
| Portal > Workers > a worker > Pay link. Open the link in a private window | Paying works without a login, and only once |
| Stop the link, then open it | "This link does not work" |

## Changing plans, time and refunds (M19)

`bash scripts/move_plan.sh 9000020001 23` makes Ramesh's plan look 23 days older and runs the hourly job. The days add up with every call; 0 only runs the job.

| Try this | Expected |
|---|---|
| Buy Starter (30 days), then `move_plan.sh 9000020001 23` | "1 reminder", and a message in the app: the plan ends soon |
| Again with 4, 2 and 1 | Reminders for 3 days, 1 day and the end. The benefits stay for 3 more days |
| Again with 3 | "1 ended". Extra services and photos are hidden |
| Buy Starter, then "Change to this plan" at Professional | The page shows extra days for the unused money before you pay |
| With Professional running, "Book for afterwards" at Starter | "Your next plan is booked". `move_plan.sh` with the days that are left starts it |
| Portal > Payments > open one > Refund, everything, end the plan | The plan ends or the one before comes back. The website shows "Your money is on its way back" |
| The same payment, "Ask Razorpay again" | The refund changes to "Done" when Razorpay has finished it |
| Refund a part in Razorpay's own dashboard, then "Ask Razorpay again" | The payment appears under "To check" |
| Portal > Payments > Daily check > today | "No differences". Do this every day of your two test weeks |

Pay links on this computer contain `localhost`, so a phone cannot open them.

`bash scripts/razorpay_test_keys.sh --remove` deletes the keys from this computer.
