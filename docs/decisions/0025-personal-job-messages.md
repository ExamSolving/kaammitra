# 0025: Personal messages about jobs, also while the app is open

- **Date:** 30 December 2026
- **Status:** accepted. It changes the texts of 0010 and the open app in 0024.

| Choice | Reason |
|---|---|
| Open app: the app asks Android to show a normal notification. The banner inside the app appears only when the phone does not allow notifications | A message looks and sounds the same in every state |
| Such a message has the same tag as one from Google | The same message is never there twice, and reading it removes it |
| Messages about jobs name the person, the service and the day, for example "New job: Plumber. Anita, 31 Dec, morning" | People see at once whether they must act |
| Never a phone number, an address or a reason | Others can see the phone |
| Jobs are sent as "private" | People who hide contents on the locked screen in the phone's settings do not show the name there |
| Without a name, a service or a date, the general text of 0010 is used | Jobs from before this day do not hold the name of the service |
| Jobs that the system closes keep the general text | Nobody has confirmed them, so no name may be given |
| `sendPush` writes the result of each message to the log | See "A push message did not arrive" in OPERATIONS.md |
