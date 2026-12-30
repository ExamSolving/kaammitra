# 0010: Notifications

**Date:** 24 December 2026. Extended by 0024 and 0025.

| Choice | Reason |
|---|---|
| Every message is first saved in `users/{uid}/notifications`. A trigger (`sendPush`) then sends it to the phone | The list is complete even when push fails, and no function has to remember to send |
| The backend saves the text in Hindi and English with each message | An older app can show new kinds of messages, and the language can change later |
| No name, number or reason in a message | It can appear on a locked phone. The app shows the details |
| A push message contains only the message ID, a kind and an ID. The app opens the page; an unknown kind opens the list | No private data in links |
| The app writes `users/{uid}/devices` itself, limited by rules. Nobody can read the address back | No function call at each start |
| Signing out removes the phone and its address. If that fails without internet, the next person gets a new address | On a shared phone nobody gets messages of somebody else |
| Phones not used for 60 days and removed apps are forgotten when the next message is sent. At most the 5 phones used last get a message | No extra scheduled job |
| The app explains first and asks only after a tap: in the list, and on the worker's page after sending the profile | Android asks at most twice |
| While the app is open, it shows the message itself for a few seconds | Android shows no push message then |
| Job and profile messages are always on; offers need the switch in the profile. The phone's settings can turn off everything | People must not miss a job by accident |
| Opening the app counts as activity in the ranking (see 0009) | A worker who looks daily but changes nothing is active |

**Testing on the computer:** the local backend writes each push message to the Terminal ("Push (only shown here)"). Everything inside the app works as in the live project.

**Left for later:** messages about enquiries (M11) and bookings (M12), broadcasts (M15), WhatsApp messages (not planned).
