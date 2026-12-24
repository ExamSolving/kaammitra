# 0011: Enquiries

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| Only Cloud Functions write enquiries and bookings. Each change of state is one transaction | Two actions at the same moment cannot both win |
| The booking has the same ID as the enquiry | One enquiry can never lead to two bookings |
| A second enquiry for the same worker and work opens the first one instead of showing an error | A double tap and a lost answer need no explanation |
| The customer chooses one of the saved addresses; the function reads it itself | The address cannot be invented, and the place is checked against the worker's radius |
| Before an answer the address is in `enquiries/{id}/customer_only/address`; only the customer reads it | Staff can search every collection named `private` (see 0008), so this one has another name |
| Phone numbers and address are in `bookings/{id}/contact/details` until 7 days after the work | The rules check the time, so old contacts disappear by themselves |
| An enquiry waits for 12 hours, counted from 7 am to 9 pm, but never longer than the wanted time | An answer after the wanted time helps nobody |
| `expireEnquiries` runs every 15 minutes. The app shows the end at once, and a new enquiry closes an old one that is over | Nobody waits for the clean-up |
| Times are three parts of the day, today until one hour before their end, at most 14 days ahead | Exact appointments are agreed on the phone |
| Reasons for "no" and for cancelling come from a short list | One tap; free text could contain phone numbers |
| "Replies" on a worker's page: answered enquiries divided by answered and missed ones, from the fifth on. Cancelled ones do not count | Fair to new workers; the ranking uses the same number |
| Photos have a random name that only the two people learn, and are deleted after 111 days (at least 90 after the end) | Pictures open quickly without a login, like worker photos. Position and camera details are removed. Whoever gets the exact link can open the picture, so the link is shown nowhere |
| One page for the details and a last look before sending | About a minute of work, and a mistake is seen in time |

**On the computer:** nothing runs on a schedule in the local backend, so old enquiries are only shown as over; the messages about it come in the live project.

**Left for later:** changing the state of the work, moving and cancelling an accepted job (M12), blocking a person (M14), the list of unanswered enquiries for staff (M15).
