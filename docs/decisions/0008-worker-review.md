# 0008: Checking, suspension and prepared profiles

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| Everything that waits for staff is in `worker_reviews`, one entry for each worker | One cheap list for the portal, and no hint in the public profile that something is being checked. It is written in the same transaction as the change |
| The functions set `isListed` themselves, not a later trigger | A suspension counts at once. M09 only adds the search keys |
| Approval needs all five checks, the kind of ID and how it was seen. **No picture and no number of the ID is ever stored** | Decision D6 |
| Staff choose a reason from a list and can add a message | The app shows the reason in the worker's language; the message says what to do |
| Internal notes are in `private/verification`, which the worker cannot read | Notes can name customers |
| A waiting change is approved together with the time staff last saw it | Nobody publishes something that was changed a moment before |
| Moderators suspend for at most 7 days, and cannot change what an Admin decided. Only Super Admins ban | Security plan, section 4 |
| **After the last day of a suspension the worker returns with one tap** | No job has to run every hour, and the worker is known to be active |
| Somebody else decides about an appeal, unless nobody else has the same rights | Product requirements, section 7. Without an appeal, the same person can correct an own mistake |
| During a suspension the pictures are moved to `held/`, which nobody can open | An old link must not show them any longer |
| Staff can prepare a profile. The login with that phone number takes it over as a draft | The SMS code proves whose number it is. The worker still checks it, adds a photo and agrees |
| Unused prepared profiles are deleted after 30 days, and the audit log holds only the last two digits | They contain a phone number of somebody who may never use the app |

**Not possible yet:** the rule "nobody approves a worker with the own phone number" cannot be checked, because staff accounts have no phone number. The audit log shows who approved whom.

**Left for later:** search keys (M09), push messages about a decision (M10; the messages are already saved), blocking customers, pausing a paid period during a suspension (with the paid plans).
