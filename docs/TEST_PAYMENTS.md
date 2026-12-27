# Test payments on this computer

No real money moves. All of this uses the local database.

## Once

1. Razorpay dashboard: switch to **Test Mode**, then Account & Settings > API Keys.
2. `bash scripts/razorpay_test_keys.sh` and enter Key ID and Key Secret.
3. `bash scripts/dev.sh --stop`, then `bash scripts/dev.sh`.
4. `bash scripts/fill_flow.sh` for sample workers.
5. Portal (http://localhost:3000) > Plans: add the recommended plans, put Free, Starter and Professional on sale, switch plans on.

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

Pay links on this computer contain `localhost`, so a phone cannot open them.

`bash scripts/razorpay_test_keys.sh --remove` deletes the keys from this computer.
