# 0012: Bookings

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| One table in `booking_rules.ts` says who may do what in which state. A test tries every state, person and action | Nobody can force an outcome, and a new action cannot be forgotten |
| The enquiry keeps a copy of state and time, saved in the same step | One list for enquiries and jobs with one query |
| Only the worker starts and finishes. Only the customer confirms or reports a problem | Each says what they can know |
| Without an answer the work is completed after 72 hours. A complaint stops the clock | The worker does not wait for ever |
| The customer can settle a complaint with "The problem is solved". Everything else about complaints is decided by staff (M15) | Most problems are solved on the phone |
| The words of a complaint are only in the history that staff read. The worker sees the reason from the list | No quarrel in the app |
| A new time needs the yes of the other person; the old one stays until then. At most 6 suggestions for a job | Nobody is surprised, and nobody can be flooded with messages |
| "Late" is from 2 hours before the agreed time. Late cancellations are counted for both | The plan's rule |
| "Nobody came" is possible only after the agreed time. It is counted for staff, not in the ranking | It is one side of the story |
| Completion in the ranking: finished jobs divided by finished ones and late cancellations by the worker, from the fifth on | Fair to new workers |
| The next morning the worker is asked about open work. After 7 days without news it is closed (`no_report`) and counts for nobody; started work goes to the customer for confirmation | Nothing stays open because somebody forgot a button |
| The amount is a note by the worker, up to ₹1,00,000 | KaamMitra does not handle this money |
| Phone numbers and address: 7 days after the end, 30 days after a complaint | Enough time to settle it |
| "Book again" fills in work and description of an earlier job; the customer chooses a new time | A few taps for a regular customer |

**Known limits:** two people who know each other can complete invented jobs. Staff will see unusual patterns in M15.

**Left for later:** reviews of completed jobs (M13), reports about a person (M14), decisions of staff about complaints and the list of late cancellations (M15).
