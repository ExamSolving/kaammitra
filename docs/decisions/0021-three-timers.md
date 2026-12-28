# 0021: Three timers

**Date:** 28 December 2026

Google gives three scheduled jobs for free in one billing account. Ten functions with a schedule became three: `everyQuarterHour`, `everyHour` and `everyNight` in `functions/src/timers.ts`.

| Choice | Reason |
|---|---|
| The steps run one after another and each catches its own error | One broken step must not stop the others |
| At night: days, ratings, ranking, photos, accounts | The ranking needs the right ratings. Erasing accounts can take longest, so it comes last |
| Up to 30 minutes for the hourly and the nightly timer | That is the most Google allows for scheduled functions |
| The hourly timer runs at half past | Workers keep their reminder at 9:30 |
| The two payment jobs stay apart | They need the Razorpay secrets and are not live yet |

Older documents name the ten functions from before. If the night work ever needs more than 20 minutes, move "Accounts erased" to a timer of its own.
