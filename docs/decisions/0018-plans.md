# 0018: Plans and entitlements

**Date:** 27 December 2026. Limits and the page in the app changed in 0026.

M17 was built before the pilot, on the owner's wish. The gate (60 workers, 200 finished jobs, 70% answered within 2 hours) still decides when plans are **switched on**.

| Choice | Reason |
|---|---|
| One switch, off at first (`app_config/public.plans.isOn`) | During the free pilot nothing changes and the app does not mention plans |
| Rights are worked out from the time at every use (`functions/src/plans/rights.ts`) and never saved as a state | A plan cannot go on because a job failed |
| App and backend work out rights themselves; both are tested with `packages/contracts/plan_rights.json` | The app shows the right limits offline, the backend decides |
| Workers from before the switch can get a trial with the limits of the pilot | They helped first. Nobody loses something overnight |
| Everybody gets the better value of free plan, trial and own plan | Nobody who pays has less than others |
| Extra services, photos and kilometres are hidden, never deleted | They return with a larger plan. The main service and the newest photos stay |
| What was saved with a larger plan may be kept or reduced, not extended | A worker can correct a detail without deleting work first |
| Free workers always receive and accept enquiries | Blocking them would hurt customers first |
| A version that was on sale never changes; a new price is a new version | People keep what they bought |
| Gifts have the source `staff_grant` and no payment ID; paid plans cannot be changed with this function | A gift can never look like money, and paid days never get lost |
| The app shows plan, end and use, without price or link to a shop | Google Play, option A in the product requirements, section 9.1 |
| Ranking boost at most 10 of 100 points | Good work counts more than money |

**Not yet:** featured days (M20) and figures for workers (M22) are saved in the plans, but the app does not promise them. Payments: M18. Reminders, upgrades and refunds: M19.

**Local emulator:** scheduled jobs do not run there. The app shows the end of a plan at once; search and photos follow at the next change of the worker or after `scripts/dev.sh` starts again.
