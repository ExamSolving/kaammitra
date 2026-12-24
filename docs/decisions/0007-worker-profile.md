# 0007: Worker registration and profile

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| Every step is saved on the server at once; the profile itself is the draft | A lost phone, a closed app or a new phone never means starting again |
| All changes go through functions, never directly to the database | Verification state, limits and public text must be checked by the backend |
| Pictures are sent with the function `saveWorkerPhoto`. **This replaces the planned storage trigger and upload folder** | The answer is immediate ("too small", "saved"), a retry is safe, nobody can write to the storage, and no unused uploads need cleaning. The price: at most 3 MB for each picture, which the app stays far below |
| The backend draws every picture again (800 or 1280 pixels, and a small one of 320) | Hidden data such as the position is removed, and a disguised file cannot get through |
| A photo is sent again with the same request number | A slow connection never creates it twice |
| After the approval, a new name, service or photo waits in `private/status.pendingChanges` | The approved version stays public until staff have looked (M08) |
| During the check, name, services and photo are locked | Staff check exactly what will be shown |
| Phone numbers and links are refused in the public text | Contacts are shown only to customers who signed in, and are recorded (M09) |
| One time for all working days | Quicker to enter. The database can already store a different time for each day |
| Limits for everybody: 3 services, 20 km, 20 photos (`packages/contracts/worker_limits.json`) | Free pilot; plans change them in M15 and later |
| Phone numbers are in `private/contact`, never in the public document | Security plan, section 7 |

**Left for later:** approval, suspension and pending changes (M08), being found by customers and search keys (M09), the photo of a customer, captions for work photos.
