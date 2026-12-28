# KaamMitra: Firestore Database Schema

**Document 5 of 10** · Database: Firestore Standard edition, Native mode, `asia-south1` (Mumbai)

---

## 1. Conventions

- **Money** is stored as whole paise in fields ending `Paise`. ₹199 is `19900`. Never use decimals for money.
- **Time** is a Firestore timestamp set by the server. Display uses India time.
- **Language text** is a map: `{"en": "...", "hi": "..."}`.
- **IDs:** `auto` means a Firestore generated ID. `uid` means the Firebase Authentication user ID.
- **Common fields** on every top-level document: `createdAt`, `updatedAt`, `schemaVersion` (number). They are not repeated below.
- **Examples** show timestamps as ISO text for readability and use invented people.
- **Access shorthand:** *Function* means only Cloud Functions can write. *Staff* always means an active staff account with the stated permission.
- Unless an index is listed, Firestore's automatic single-field indexes are enough.
- Large text and private fields that are never searched are excluded from indexing to reduce cost.

## 2. Map of collections

| Collection | Subcollections | Phase |
|---|---|---|
| `users` | `addresses`, `favourites`, `devices`, `notifications`, `consents`, `blocks` | R1 |
| `workers` | `private`, `portfolio`, `stats_daily` (R2) | R1 |
| `services` | – | R1 |
| `service_areas` | – | R1 |
| `enquiries` | `customer_only`, `events` | R1 |
| `bookings` | `private`, `events` | R1 |
| `reviews` | – | R1 |
| `reports` | – | R1 |
| `support_tickets` | `messages` | R1 |
| `worker_reviews`, `assisted_drafts`, `worker_contacts` | – | R1 |
| `admin_users` | – | R1 |
| `audit_logs` | – | R1 |
| `app_config` | – | R1 |
| `stats` | – | R1 |
| `broadcasts` | – | R1 |
| `deletion_requests`, `restricted_phones`, `counters` | – | R1 |
| `rate_limits`, `request_keys`, `enquiry_locks` | – | R1, technical |
| `plans` | – | R2 |
| `payments` | `refunds` | R2 |
| `payment_events` | – | R2 |
| `pay_links` | – | R2 |
| `subscriptions` | – | R2 |
| `featured_slots` | – | R2 |
| `promotions` | `redemptions` | R2 |
| `referrals` | – | R2 |
| `reconciliation_runs`, `counters` | – | R2, technical |

### Subcollection or top level?

| Data | Choice | Why |
|---|---|---|
| Addresses, favourites, devices, consents | Under the user | Always read for one person; ownership rule is simple |
| **Notifications** | **Under the user**, not top level as in the brief | Always read for one person; no owner index needed |
| Portfolio | Under the worker | Keeps the search result document small |
| Worker private data | Under the worker | Rules protect whole documents, so private fields must be separate |
| Enquiries, bookings, reviews | Top level | Read by customer, worker and staff |
| Payments, subscriptions | Top level | Read by worker and staff; needed for reconciliation |

```mermaid
erDiagram
  USERS ||--o| WORKERS : "may have"
  USERS ||--o{ ENQUIRIES : sends
  WORKERS ||--o{ ENQUIRIES : receives
  ENQUIRIES ||--o| BOOKINGS : becomes
  BOOKINGS ||--o| REVIEWS : earns
  WORKERS ||--o{ PAYMENTS : makes
  PAYMENTS ||--o| SUBSCRIPTIONS : activates
  PLANS ||--o{ SUBSCRIPTIONS : defines
  SERVICES ||--o{ WORKERS : "offered by"
  SERVICE_AREAS ||--o{ WORKERS : "covered by"
```

---

## 3. Core collections

### 3.1 `users`

- **Purpose:** private account record for every customer and worker.
- **Document ID:** `uid`.

| Field | Type | Notes |
|---|---|---|
| `phone` | string | E.164 format, copied from Authentication |
| `displayName` | string | 2–60 characters |
| `photoPath` | string or null | Storage path |
| `language` | string | `hi` or `en` |
| `activeMode` | string | `customer` or `worker`; a preference, not a permission |
| `homeAreaId` | string or null | Default locality |
| `defaultAddressId` | string or null | Main address, `1` to `5` |
| `hasWorkerProfile` | boolean | Function |
| `accountStatus` | string | `active`, `suspended`, `banned`, `deleted`; Function |
| `block` | map or null | `reasonCode`, `until`, `byRole`, `at`, while staff have stopped the account; Function |
| `marketingOptIn` | boolean | Default false |
| `acceptedVersions` | map | Latest `privacy` and `terms` versions accepted; Function |
| `counters` | map | `openEnquiries`, `lateCancels`; Function |
| `lastActiveAt` | timestamp | At most once a day |

```json
{
  "phone": "+919800000001",
  "displayName": "Anita Gupta",
  "photoPath": null,
  "language": "hi",
  "activeMode": "customer",
  "homeAreaId": "up_kushinagar_padrauna_station",
  "defaultAddressId": "1",
  "hasWorkerProfile": false,
  "accountStatus": "active",
  "marketingOptIn": false,
  "acceptedVersions": {"privacy": 1, "terms": 1},
  "counters": {"openEnquiries": 1, "lateCancels": 0},
  "lastActiveAt": "2027-02-10T09:12:00+05:30"
}
```

- **Relationships:** one optional `workers` document with the same ID.
- **Indexes:** `accountStatus` + `createdAt` desc (portal); `marketingOptIn` + `createdAt` (news).
- **Permissions:** the owner reads. The owner updates only `displayName`, `photoPath`, `language`, `activeMode`, `homeAreaId`, `defaultAddressId`, `marketingOptIn` and `lastActiveAt`. Staff with `customers.view` read. Created by Function.
- **Security:** never readable by other users. Names needed elsewhere are copied by Functions.

**Subcollections of `users`**

| Path | ID | Fields | Access |
|---|---|---|---|
| `addresses/{id}` | `1` to `5`; the fixed IDs are the limit | `label` (`home`, `work`, `other`), `line1`, `landmark`, `areaId`, `pincode`, `geo` (geopoint or null) | Owner reads and writes. Staff cannot browse addresses |
| `favourites/{workerId}` | worker ID, prevents duplicates | `workerName`, `serviceId`, `addedAt`; only listed workers can be added | Owner reads, creates, deletes |
| `devices/{deviceId}` | random, one per installation | `token`, `platform`, `appVersion`, `lastSeenAt` | Owner writes and deletes, nobody reads. Functions read, and remove it with the next message after 60 inactive days |
| `consents/{noticeId_version}` | fixed | `noticeId`, `version`, `language`, `acceptedAt`, `withdrawnAt`, `isAdult` | Owner reads. Function writes |
| `blocks/{otherUid}` | other user's ID | `otherUid`, `name`, `source` (`block`, `report`), `createdAt` | Owner reads. Function writes |

### 3.2 `users/{uid}/notifications`

- **Purpose:** in-app notification list. A push message is only a prompt to look here.
- **Document ID:** `{eventType}_{objectId}_{state}`, so a repeated job cannot create duplicates.

| Field | Type | Notes |
|---|---|---|
| `type` | string | For example `enquiry_received`, `booking_done` |
| `title`, `body` | map | The text in `en` and `hi`, without private details |
| `params` | map | Values for later use |
| `target` | map | `kind` and `id`; no private details |
| `category` | string | `transactional` or `marketing` |
| `readAt` | timestamp or null | |
| `expireAt` | timestamp | Automatic deletion after 90 days |

```json
{
  "type": "enquiry_received",
  "title": {"en": "New enquiry", "hi": "नई पूछताछ"},
  "body": {"en": "Open it to see the details.", "hi": "जानकारी देखने के लिए खोलें।"},
  "params": {"serviceId": "electrician", "areaId": "up_kushinagar_padrauna_station"},
  "target": {"kind": "enquiry", "id": "Enq7fK2"},
  "category": "transactional",
  "readAt": null,
  "expireAt": "2027-05-11T00:00:00+05:30"
}
```

- **Relationships:** belongs to one user and points to one object.
- **Indexes:** none besides the automatic ones; the app counts new messages among the last 50.
- **Permissions:** the owner reads and may set only `readAt`. Function writes.
- **Security:** no phone numbers or addresses in notifications, because they can appear on a lock screen.

### 3.3 `workers`

- **Purpose:** public listing. Contains only what anyone may see.
- **Document ID:** `uid`.

| Field | Type | Notes |
|---|---|---|
| `displayName` | string | |
| `photoPath`, `thumbPath` | string | Approved photo only |
| `about` | map or string | Up to 300 characters |
| `serviceIds` | array of string | Limited by plan |
| `primaryServiceId` | string | |
| `experienceYears` | number | 0–60 |
| `languages` | array of string | |
| `visitChargePaise`, `startingPricePaise` | number or null | Shown as estimates |
| `homeAreaId`, `homeAreaName` | string, map | Locality only, never the address |
| `centroid` | geopoint | Centre of the locality, not the worker's home |
| `radiusKm` | number | Limited by plan |
| `photoCount` | number | Work photos, for the limit; Function |
| `hasWhatsapp` | boolean | Whether the worker uses WhatsApp, never the number; Function |
| `searchKeys` | array of string | `serviceId\|areaId` and `any\|areaId`, at most 360; only for listed workers; Function |
| `shownServiceIds`, `reachKm`, `shownPhotos` | array, number, number | What the plan shows of `serviceIds`, `radiusKm` and the photos; Function |
| `featuredKeys` | array of string | `serviceId\|zoneId`; Function |
| `availability` | string | `available`, `busy`, `off` |
| `availableFrom` | timestamp or null | |
| `workingHours` | map | Per weekday |
| `verificationStatus` | string | See `SYSTEM_ARCHITECTURE.md` section 8; Function |
| `accountStatus` | string | Function |
| `isListed` | boolean | True only if approved and active; Function |
| `badges` | array of string | `verified`; Function |
| `ratingAvg`, `ratingCount` | number | Function |
| `ratingBreakdown` | map | Count for each star; Function |
| `completedJobs` | number | Function |
| `responseRate` | number or null | 0–1; null until 5 enquiries; Function |
| `rankScore` | number | 0–100; Function |

```json
{
  "displayName": "Ramesh Kumar",
  "photoPath": "workers/w_ramesh/profile/main.jpg",
  "thumbPath": "workers/w_ramesh/profile/main_thumb.jpg",
  "about": "House wiring, fan and motor repair.",
  "serviceIds": ["electrician"],
  "primaryServiceId": "electrician",
  "experienceYears": 12,
  "languages": ["hi", "bho"],
  "visitChargePaise": 10000,
  "startingPricePaise": 20000,
  "homeAreaId": "up_kushinagar_padrauna_station",
  "homeAreaName": {"en": "Station area", "hi": "स्टेशन क्षेत्र"},
  "centroid": {"latitude": 26.90, "longitude": 83.98},
  "radiusKm": 5,
  "searchKeys": ["electrician|up_kushinagar_padrauna_station"],
  "featuredKeys": [],
  "availability": "available",
  "availableFrom": null,
  "workingHours": {"mon": ["09:00", "19:00"]},
  "verificationStatus": "approved",
  "accountStatus": "active",
  "isListed": true,
  "badges": ["verified"],
  "ratingAvg": 4.6,
  "ratingCount": 14,
  "ratingBreakdown": {"5": 10, "4": 3, "3": 1, "2": 0, "1": 0},
  "completedJobs": 19,
  "responseRate": 0.88,
  "rankScore": 71.5
}
```

- **Relationships:** `users` (same ID), `services`, `service_areas`, `reviews`, `subscriptions`.
- **Indexes:**
  1. `searchKeys` array-contains, `isListed`, `rankScore` descending
  2. Other orders and filters work on the phone (decision 0009)
  3. `featuredKeys` array-contains, `isListed`, `rankScore` descending
  4. Admin: `verificationStatus` + `createdAt`; `accountStatus` + `createdAt`; `private.phone` across all workers
- **Filters:** experience, minimum rating and verified are applied on the phone to the loaded page in the pilot. "Nearest" sorts loaded results by distance. Add indexes only when lists are long enough to need them.
- **Permissions:** anyone with a valid app can read a document where `isListed` is true. The worker and staff can read it in any state. Function writes.
- **Security:** no phone, exact address, identity data or plan details. Queries must include `isListed == true` or the rules reject them.

**Work of staff**

| Collection | Fields | Access |
|---|---|---|
| `worker_reviews/{uid}` | `kind` (`new`, `changes`, `appeal`), `displayName`, `serviceIds`, `homeAreaId`, `zoneId`, `since` | Staff read. Function writes |
| `worker_contacts/{customerId}_{workerId}_{day}` | `customerId`, `workerId`, `homeAreaId`, `channels`, `count`, `expireAt` (1 year) | Nobody. Function writes |
| `assisted_drafts/{phone}` | The fields of a profile, `phone`, `whatsappPhone`, `createdBy`, `expireAt` (30 days) | Staff read; the login with exactly this number reads its own. Function writes |

Agreement to be listed is stored as `users/{uid}/consents/worker_listing_1`.

**Subcollections of `workers`**

| Path | Purpose and fields | Access |
|---|---|---|
| `private/contact` | `phone`, `altPhone`, `whatsappPhone`, `address`, `geo` | Worker and staff with `workers.review` read. Function writes. Customers get the phone only through `getWorkerContact` |
| `private/verification` | `idType`, `idSeenAt`, `checkedBy`, `checklist` (map), `method` (`in_person` or `video`), `notes`, `rejectionReason`, `submittedAt`, `decidedAt`, `suspendedBy`, `suspendedByRole`, `suspendedAt`, `assistedBy` | Staff with `workers.review`. The worker sees status and reason through `private/status` |
| `private/status` | `statusReasonCode` (see `worker_reasons.json`), `messageToWorker`, `suspendedUntil`, `wasPaused`, `appealNote`, `appealStatus` (`open`, `refused`), `appealDecidedAt`, `pendingChanges` (map) | Worker and staff read. Function writes |
| `private/entitlement` | `planId`, `subscriptionId`, `name`, `tier`, `validUntil`, `graceUntil`, `limits` (map), `source`, `updatedAt` | Worker and staff read. **Function only writes** |
| `portfolio/{photoId}` | `path`, `thumbPath`, `serviceId`, `caption`, `status` (`processing`, `visible`, `hidden`, `removed`), `sortOrder` | Public if `visible`. Function writes |
| `stats_daily/{yyyy-mm-dd}` | `views`, `contacts`, `enquiries`, `accepted` | Worker with analytics rights and staff read. Function writes |

`idType` holds the kind of document seen, such as "voter ID". No identity number and no image are stored (decision D6).

### 3.4 `services`

- **Purpose:** service catalogue.
- **Document ID:** permanent readable key such as `electrician`. Never renamed.

| Field | Type | Notes |
|---|---|---|
| `name` | map | Language text |
| `iconKey` | string | Icon in the app; a default covers unknown keys |
| `keywords` | array of string | Search words, including local spellings |
| `commonProblems` | array of map | Suggested descriptions |
| `sortOrder` | number | |
| `isActive` | boolean | |

```json
{
  "name": {"en": "Electrician", "hi": "इलेक्ट्रीशियन"},
  "iconKey": "electrician",
  "keywords": ["bijli", "wiring", "fan", "motor", "बिजली"],
  "commonProblems": [{"en": "Fan not working", "hi": "पंखा नहीं चल रहा"}],
  "sortOrder": 1,
  "isActive": true
}
```

- **Relationships:** referenced by workers, enquiries, bookings, reviews and featured slots.
- **Indexes:** `isActive` + `sortOrder`.
- **Permissions:** public read. Staff with `catalogue.edit` write through `upsertService`.
- **Security:** turn off instead of deleting, so history stays readable. The app caches the catalogue and refreshes it when `app_config/public.catalogueVersion` changes.

### 3.5 `service_areas`

- **Purpose:** localities customers choose, and zones used for operations and featured listings.
- **Document ID:** `state_district_place`, for example `up_kushinagar_padrauna_station`.

| Field | Type | Notes |
|---|---|---|
| `name` | map | |
| `type` | string | `state`, `district`, `zone`, `locality` |
| `parentId` | string or null | |
| `zoneId` | string or null | For localities |
| `aliases` | array of string | Villages, wards and spellings |
| `pincodes` | array of string | |
| `centroid` | geopoint | |
| `geohash` | string | For future radius search |
| `isActive` | boolean | |

```json
{
  "name": {"en": "Station area", "hi": "स्टेशन क्षेत्र"},
  "type": "locality",
  "parentId": "up_kushinagar",
  "zoneId": "up_kushinagar_padrauna",
  "aliases": ["railway station", "station road"],
  "pincodes": ["274304"],
  "centroid": {"latitude": 26.90, "longitude": 83.98},
  "geohash": "tuutx",
  "isActive": true
}
```

The locality, coordinates and geohash above are placeholders. Field staff must survey and confirm the real list.

- **Relationships:** parent area; referenced by users, workers, enquiries and bookings.
- **Indexes:** `type` + `isActive`; `zoneId` + `isActive`.
- **Permissions:** public read. Staff with `catalogue.edit` write through `upsertServiceArea`.
- **Security:** a change to a centroid or status triggers a rebuild of affected workers' search keys, processed in batches.

### 3.6 `enquiries`

- **Purpose:** a customer's request to one worker.
- **Document ID:** auto.

| Field | Type | Notes |
|---|---|---|
| `customerId`, `workerId` | string | |
| `participants` | array of string | Both IDs, for access checks |
| `customerFirstName`, `workerName` | string | Copied for lists |
| `serviceId`, `areaId`, `zoneId` | string | |
| `description` | string | 10–500 characters |
| `photoPaths` | array of string | Up to 3 |
| `preferredDate` | string | `yyyy-mm-dd` |
| `timeSlot` | string | `morning`, `afternoon`, `evening` |
| `isUrgent` | boolean | |
| `status` | string | See architecture section 8 |
| `declineReason`, `cancelReason` | string or null | |
| `expiresAt` | timestamp | Counts 7 am to 9 pm only |
| `respondedAt` | timestamp or null | |
| `bookingId` | string or null | |
| `bookingStatus` | string or null | Copy of the booking's state, for the lists |
| `followedUpAt` | timestamp or missing | Staff called about it. The words are in `events`, for staff |
| `source` | string | `profile`, `featured`, `repeat` |

```json
{
  "customerId": "c_anita",
  "workerId": "w_ramesh",
  "participants": ["c_anita", "w_ramesh"],
  "customerFirstName": "Anita",
  "workerName": "Ramesh Kumar",
  "serviceId": "electrician",
  "areaId": "up_kushinagar_padrauna_station",
  "zoneId": "up_kushinagar_padrauna",
  "description": "Two ceiling fans are not working.",
  "photoPaths": [],
  "preferredDate": "2027-02-11",
  "timeSlot": "morning",
  "isUrgent": false,
  "status": "pending",
  "declineReason": null,
  "cancelReason": null,
  "expiresAt": "2027-02-11T07:12:00+05:30",
  "respondedAt": null,
  "bookingId": null,
  "source": "profile"
}
```

- **Relationships:** customer, worker, one optional booking. `customer_only/address` holds `customerId`, `line1`, `landmark`, `areaId`, `pincode` and `geo`. `events/{autoId}` holds the history: `type`, `actorId`, `actorRole`, `at`, `note`.
- **Indexes:** `customerId` + `createdAt` desc; `workerId` + `createdAt` desc; `status` + `expiresAt`; `status` + `createdAt` both ways (portal, which sorts out other towns itself).
- **Permissions:** the two participants and staff with `enquiries.view` read. Function writes.
- **Security:** the enquiry itself shows only the locality. The exact address is saved in `customer_only/address`, which only the customer can read, and is copied to the booking's private contact document when the worker accepts. Descriptions are checked for phone numbers and abusive words.

### 3.7 `bookings`

- **Purpose:** a job accepted by a worker.
- **Document ID:** same as the enquiry ID, so one enquiry cannot create two bookings.

| Field | Type | Notes |
|---|---|---|
| `enquiryId`, `customerId`, `workerId` | string | |
| `participants` | array of string | |
| `customerFirstName`, `workerName` | string | |
| `serviceId`, `areaId`, `zoneId` | string | |
| `scheduledDate`, `timeSlot` | string | |
| `rescheduleProposal` | map or null | `date`, `slot`, `proposedBy` (`customer` or `worker`) |
| `rescheduleCount` | number | At most 6 suggestions |
| `status` | string | See architecture section 8 |
| `cancelledBy`, `cancelReason` | string or null | `customer`, `worker`, `system` or `staff` (`staff_decision`) |
| `cancelledAt`, `disputedAt` | timestamp or null | |
| `disputeReason` | string or null | The customer's words are in `events`, for staff |
| `isLateCancel` | boolean | Within 2 hours of the slot |
| `finalAmountPaise` | number or null | A note, not a payment record |
| `startedAt`, `workerDoneAt`, `completedAt` | timestamp or null | |
| `autoCompleteAt` | timestamp or null | `workerDoneAt` + 72 hours |
| `completionType` | string or null | `customer`, `automatic`, `staff` |
| `reviewId` | string or null | |

```json
{
  "enquiryId": "Enq7fK2",
  "customerId": "c_anita",
  "workerId": "w_ramesh",
  "participants": ["c_anita", "w_ramesh"],
  "customerFirstName": "Anita",
  "workerName": "Ramesh Kumar",
  "serviceId": "electrician",
  "areaId": "up_kushinagar_padrauna_station",
  "zoneId": "up_kushinagar_padrauna",
  "scheduledDate": "2027-02-11",
  "timeSlot": "morning",
  "rescheduleProposal": null,
  "status": "confirmed",
  "cancelledBy": null,
  "cancelReason": null,
  "isLateCancel": false,
  "finalAmountPaise": null,
  "startedAt": null,
  "workerDoneAt": null,
  "completedAt": null,
  "autoCompleteAt": null,
  "completionType": null,
  "reviewId": null
}
```

- **Relationships:** enquiry, customer, worker, one optional review. `events/{autoId}` as for enquiries.
- **Private subdocument** `contact/details`: `participants`, `customerPhone`, `workerPhone`, `line1`, `landmark`, `areaId`, `pincode`, `geo`, `visibleUntil`. Visible until 7 days after the job ends.
- **Indexes:** `status` + `autoCompleteAt`; `status` + `scheduledDate`. The lists in the app come from `enquiries`. Portal: `status` + `createdAt` desc; `status` + `completedAt` desc; `isLateCancel` + `cancelledAt` desc.
- **Permissions:** participants and staff with `bookings.view` read. For `contact/details`, participants read only before `visibleUntil`, and staff need `bookings.resolve`. Function writes.
- **Security:** each action is checked against the caller's part in the booking and its current status.

### 3.8 `reviews`

- **Purpose:** customer feedback on a completed job.
- **Document ID:** booking ID, so there can be only one review per booking.

| Field | Type | Notes |
|---|---|---|
| `workerId`, `customerId`, `serviceId` | string | |
| `zoneId` | string or null | The worker's town; its staff decide |
| `customerFirstName`, `workerName` | string | Names when it was written |
| `rating` | number | Whole number, 1–5 |
| `tags` | array of string | For example `on_time`, `fair_price` |
| `comment` | string or null | Up to 500 characters |
| `reply` | map or null | `text`, `at`; one for a review |
| `replyRemoved` | boolean | Staff removed the reply; there is no second one |
| `status` | string | `published`, `held`, `removed` |
| `heldFor` | string or null | `words` (insult) or `repeat` (third review for the same worker) |
| `removeReason` | string or null | A code from `packages/contracts/review_rules.json`. Who decided is in `audit_logs` |
| `editableUntil` | timestamp | 48 hours. Ends with the change or the reply |
| `isEdited` | boolean | |
| `createdAt`, `updatedAt` | timestamp | |

```json
{
  "workerId": "w_ramesh",
  "customerId": "c_anita",
  "serviceId": "electrician",
  "zoneId": "padrauna",
  "customerFirstName": "Anita",
  "workerName": "Ramesh Kumar",
  "rating": 5,
  "tags": ["on_time", "fair_price"],
  "comment": "Came on time and explained the problem.",
  "reply": null,
  "status": "published",
  "replyRemoved": false,
  "heldFor": null,
  "removeReason": null,
  "isEdited": false,
  "editableUntil": "2027-02-14T10:00:00+05:30"
}
```

- **Relationships:** booking, worker, customer.
- **Indexes:** `workerId` + `status` + `createdAt` desc; the same with `rating`; `status` + `createdAt` desc.
- **Permissions:** public read when `published`. The author and staff read in any state. Function writes.
- **Security:** the review and the worker's rating totals change in one transaction. Removing or editing a review reverses its effect. `customerId` is a random ID and reveals no contact details.

### 3.9 `reports`

- **Purpose:** complaints about a person, review or booking.
- **Document ID:** auto.

| Field | Type | Notes |
|---|---|---|
| `reporterId`, `reporterName`, `reporterPhone` | string | Name and number are removed with the account |
| `reportedUserId`, `reportedName`, `reportedPhone`, `reportedRole` | string | Role `customer` or `worker` |
| `targetType`, `targetId` | string | `user`, `job` (ID of the enquiry), `review` |
| `reasonCode` | string | See `packages/contracts/report_rules.json` |
| `details` | string | Up to 1,000 characters |
| `quote` | string or null | Words of the reported review |
| `photoPaths` | array of string | Up to 3, in the reporter's folder of enquiry photos |
| `priority` | string | `safety` is `high` automatically, everything else `normal` |
| `zoneId` | string or null | For moderators of one town |
| `status`, `isClosed` | string, boolean | `open`, `in_review`, `resolved`, `dismissed` |
| `assignedTo` | map or null | `uid`, `name` |
| `outcome`, `closedAt` | string, timestamp or null | The note of staff is in `audit_logs` |
| `createdAt`, `updatedAt` | timestamp | |

- **Relationships:** two users and one target object.
- **Indexes:** `isClosed` + `createdAt` desc.
- **Permissions:** staff with `reports.resolve` read. Function writes. The reporter gets a notification when it is closed.
- **Security:** the reported person is never told who reported them.

---

## 4. Money collections (Release 2)

### 4.1 `plans`

- **Purpose:** plan prices and limits.
- **Document ID:** `{tier}_{days}_v{n}`, for example `professional_30_v1`.

| Field | Type | Notes |
|---|---|---|
| `tier` | string | `free`, `starter`, `professional`, `business` |
| `name` | map | |
| `durationDays` | number | 30 or 90 |
| `pricePaise` | number | Total to pay |
| `limits` | map | `services`, `portfolio`, `radiusKm`, `rankBoost`, `featuredDays`, `analytics` |
| `status` | string | `draft`, `active`, `retired` |
| `sortOrder` | number | |

```json
{
  "tier": "professional",
  "name": {"en": "Professional", "hi": "प्रोफेशनल"},
  "durationDays": 30,
  "pricePaise": 19900,
  "limits": {"services": 3, "portfolio": 20, "radiusKm": 20, "rankBoost": 8, "featuredDays": 2, "analytics": "detailed"},
  "status": "active",
  "sortOrder": 3
}
```

- **Relationships:** referenced by payments and subscriptions.
- **Indexes:** `status` + `sortOrder`.
- **Permissions:** public read when `active`. Super Admin writes through `upsertPlan`.
- **Free plan:** `free_0_v{n}`, price 0 and no end. Its limits are copied to `app_config/public.plans.freeLimits`.
- **Security:** a version that was on sale is never edited. A price change creates a new version, so earlier buyers keep what they bought.

### 4.2 `payments`

- **Purpose:** one record per purchase attempt that created an order.
- **Document ID:** auto. Also sent to Razorpay as the order receipt.

| Field | Type | Notes |
|---|---|---|
| `workerId` | string | |
| `productType` | string | `plan` or `featured` |
| `productRef` | map | Plan ID, or service, zone and dates |
| `basePaise`, `discountPaise`, `amountPaise` | number | Calculated by the backend |
| `currency` | string | `INR` |
| `promotionId` | string or null | |
| `razorpayOrderId` | string | |
| `razorpayPaymentId` | string or null | |
| `method` | string or null | For example `upi` |
| `status` | string | See architecture section 8 |
| `fulfilledAt` | timestamp or null | **Set once.** Prevents double activation |
| `subscriptionId` | string or null | |
| `refundedPaise` | number | |
| `failure` | map or null | Code and safe description |
| `receiptNumber` | string or null | |
| `initiatedVia` | string | `website` or `pay_link` |
| `expiresAt` | timestamp | 30 minutes after creation |

```json
{
  "workerId": "w_ramesh",
  "productType": "plan",
  "productRef": {"planId": "professional_30_v1"},
  "basePaise": 19900,
  "discountPaise": 0,
  "amountPaise": 19900,
  "currency": "INR",
  "promotionId": null,
  "razorpayOrderId": "order_EXAMPLE123",
  "razorpayPaymentId": "pay_EXAMPLE456",
  "method": "upi",
  "status": "captured",
  "fulfilledAt": "2027-05-02T18:20:11+05:30",
  "subscriptionId": "sub_Pmt31",
  "refundedPaise": 0,
  "failure": null,
  "receiptNumber": "KM/2027-28/000041",
  "initiatedVia": "pay_link",
  "expiresAt": "2027-05-02T18:48:00+05:30"
}
```

- **Relationships:** worker, plan or featured slot, subscription, promotion. `refunds/{refundKey}` holds `razorpayRefundId`, `amountPaise`, `reasonCode`, `status`, `requestedBy`, `at`.
- **Indexes:** `workerId` + `createdAt` desc; `status` + `createdAt`; `status` + `expiresAt`.
- **Permissions:** the worker reads their own. Staff with `payments.view` read. **Function only writes.**
- **Security:** no card, UPI ID or bank details. Razorpay keeps those.

**As built in M18:** also `plan` (copy of tier, name, days and limits), `isOpen`, `needsReview`, `reviewReason`, `duplicatePaymentIds`, `linkId`, `isTest`, `orderRequestedAt`. More indexes: `workerId` + `expiresAt`, `isOpen` + `createdAt`, `needsReview` + `createdAt`.

**As built in M19:** also `capturedPaise`, `refunds` (map: Razorpay payment to paise returned or on the way), `refundStatus` (`pending`, `done`, `failed`), `openRefundId`, `hasRefund`, `dispute`. Refunds are in `payments/{id}/refunds/{requestId}`; the ID is also the key for Razorpay.

### 4.3 `payment_events`

- **Purpose:** every verified webhook event, stored before processing.
- **Document ID:** value of the `x-razorpay-event-id` header. A repeated event finds an existing document.
- **Fields:** `eventType` (string), `razorpayOrderId` and `razorpayPaymentId` (string or null), `payload` (map, reduced to needed fields), `receivedAt` (timestamp), `processedAt` (timestamp or null), `attempts` (number), `result` (string or null), `expireAt` (timestamp).

```json
{
  "eventType": "order.paid",
  "razorpayOrderId": "order_EXAMPLE123",
  "razorpayPaymentId": "pay_EXAMPLE456",
  "payload": {"amount": 19900, "status": "captured"},
  "receivedAt": "2027-05-02T18:20:09+05:30",
  "processedAt": "2027-05-02T18:20:11+05:30",
  "attempts": 1,
  "result": "fulfilled",
  "expireAt": "2028-05-02T00:00:00+05:30"
}
```

- **Relationships:** found through the order ID.
- **Indexes:** `processedAt` + `receivedAt`; `razorpayOrderId` + `receivedAt`.
- **Permissions:** staff with `payments.reconcile` read. Function writes.
- **Security:** stored only after the signature is verified. Customer contact details are removed.

### 4.4 `subscriptions`

- **Purpose:** history of plan periods. The current rights are in `workers/{uid}/private/entitlement`.
- **Document ID:** `sub_{paymentId}`, so one payment cannot create two periods. Goodwill periods use `grant_{auto}`.

| Field | Type | Notes |
|---|---|---|
| `workerId`, `planId`, `tier` | string | |
| `limitsSnapshot` | map | Limits at the time of purchase |
| `status` | string | See architecture section 8 |
| `startsAt`, `endsAt`, `graceEndsAt` | timestamp | |
| `paymentId` | string or null | Null only for a staff grant |
| `source` | string | `payment`, `staff_grant`, `referral` |
| `creditDays` | number | From an upgrade |
| `replacedBy` | string or null | |
| `pausedAt` | timestamp or null | During suspension |
| `remindersSent` | array of number | `7`, `3`, `1` |

```json
{
  "workerId": "w_ramesh",
  "planId": "professional_30_v1",
  "tier": "professional",
  "limitsSnapshot": {"services": 3, "portfolio": 20, "radiusKm": 20, "rankBoost": 8, "featuredDays": 2, "analytics": "detailed"},
  "status": "active",
  "startsAt": "2027-05-02T18:20:11+05:30",
  "endsAt": "2027-06-01T18:20:11+05:30",
  "graceEndsAt": "2027-06-04T18:20:11+05:30",
  "paymentId": "Pmt31",
  "source": "payment",
  "creditDays": 0,
  "replacedBy": null,
  "pausedAt": null,
  "remindersSent": []
}
```

**As built in M19:** also `name`, `kind` (`new`, `renewal`, `upgrade`, `later`), `valuePaise`, `valueFrom`. `remindersSent` can also hold `0`. Status: `scheduled`, `active`, `replaced`, `expired`, `cancelled`.

- **Relationships:** worker, plan, payment.
- **Indexes:** `workerId` + `endsAt` desc; `status` + `endsAt`; `status` + `graceEndsAt`; `status` + `startsAt`.
- **Permissions:** the worker reads their own. Staff with `payments.view` read. **Function only writes.**
- **Security:** every staff grant needs a reason and creates an audit entry.

### 4.5 `promotions`

- **Purpose:** coupon rules.
- **Document ID:** coupon code in capitals, for example `PADRAUNA50`.
- **Fields:** `type` (`percent` or `flat`), `value` (number), `maxDiscountPaise`, `minAmountPaise`, `eligiblePlanTiers` (array), `zoneIds` (array), `startsAt`, `endsAt`, `totalLimit`, `perWorkerLimit`, `redeemedCount`, `isActive`.

```json
{
  "type": "percent",
  "value": 50,
  "maxDiscountPaise": 10000,
  "minAmountPaise": 9900,
  "eligiblePlanTiers": ["starter", "professional"],
  "zoneIds": ["up_kushinagar_padrauna"],
  "startsAt": "2027-05-01T00:00:00+05:30",
  "endsAt": "2027-05-31T23:59:59+05:30",
  "totalLimit": 100,
  "perWorkerLimit": 1,
  "redeemedCount": 12,
  "isActive": true
}
```

- **Relationships:** `redemptions/{paymentId}` holds `workerId`, `discountPaise`, `status` (`reserved`, `used`, `released`), `at`.
- **Indexes:** `isActive` + `endsAt`.
- **Permissions:** staff with `promotions.edit` read. Function writes. Workers cannot list codes; `previewPromotion` checks one code.
- **Security:** a use is reserved when the order is created and becomes final after payment. Code guessing is rate limited. A discount cannot bring the amount below ₹1.

### 4.6 `referrals`

- **Purpose:** who invited whom, and whether a reward is due.
- **Document ID:** `uid` of the invited person, so each person can be referred only once.
- **Fields:** `referrerId`, `referredId`, `code`, `referredRole`, `status` (`pending`, `qualified`, `rewarded`, `rejected`), `qualifyingBookingId`, `rewardDays` (number), `riskFlags` (array), `decidedBy`.

```json
{
  "referrerId": "w_ramesh",
  "referredId": "w_suresh",
  "code": "RAM4K7",
  "referredRole": "worker",
  "status": "pending",
  "qualifyingBookingId": null,
  "rewardDays": 7,
  "riskFlags": [],
  "decidedBy": null
}
```

- **Relationships:** two users and one booking.
- **Indexes:** `referrerId` + `createdAt` desc; `status` + `createdAt`.
- **Permissions:** the referrer reads. Staff with `promotions.edit` read. Function writes.
- **Security:** rewards are plan days, not cash, which limits fraud. Shared devices and repeated customer and worker pairs are flagged for staff.

### 4.7 `featured_slots`

- **Purpose:** booking of limited sponsored positions.
- **Document ID:** auto.
- **Fields:** `workerId`, `serviceId`, `zoneId`, `status` (`held`, `active`, `scheduled`, `ended`, `released`), `startsAt`, `endsAt`, `holdExpiresAt`, `paymentId`, `source` (`payment`, `plan`, `staff_grant`).

```json
{
  "workerId": "w_ramesh",
  "serviceId": "electrician",
  "zoneId": "up_kushinagar_padrauna",
  "status": "active",
  "startsAt": "2027-05-10T00:00:00+05:30",
  "endsAt": "2027-05-17T00:00:00+05:30",
  "holdExpiresAt": null,
  "paymentId": "Pmt44",
  "source": "payment"
}
```

- **Relationships:** worker, service, zone, payment.
- **Indexes:** `serviceId` + `zoneId` + `status` + `endsAt`; `status` + `endsAt`; `workerId` + `createdAt` desc.
- **Permissions:** the worker reads their own. Staff with `promotions.edit` read. Function writes.
- **Security:** a transaction checks capacity (3) using a counter document per service and zone, so two workers cannot buy the last place.

### 4.8 `pay_links`

- **Purpose:** link that lets a worker pay without logging in again.
- **Document ID:** hash of a random 32-byte token. The token itself is never stored.
- **Fields:** `workerId`, `productType`, `productRef`, `createdBy`, `expiresAt` (24 hours), `usedAt`, `revokedAt`.

```json
{
  "workerId": "w_ramesh",
  "productType": "plan",
  "productRef": {"planId": "starter_30_v1"},
  "createdBy": "s_moderator1",
  "expiresAt": "2027-05-03T18:00:00+05:30",
  "usedAt": null,
  "revokedAt": null
}
```

- **Relationships:** worker, plan, payment.
- **Indexes:** `workerId` + `createdAt` desc.
- **Permissions:** no client access. Function only.
- **Security:** the page shows a shortened name and the product, never the phone number. The link can only pay for that worker; it gives no account access.

---

## 5. Administration collections

### 5.1 `admin_users`

- **Purpose:** staff accounts and permissions.
- **Document ID:** `uid` of a separate email-based staff account.
- **Fields:** `email`, `displayName`, `role` (`super_admin`, `admin`, `moderator`), `zoneIds` (array; empty means all), `status` (`invited`, `active`, `disabled`), `mfaEnrolled` (boolean), `invitedBy`, `lastLoginAt`.

```json
{
  "email": "moderator@example.com",
  "displayName": "Field Moderator",
  "role": "moderator",
  "zoneIds": ["up_kushinagar_padrauna"],
  "status": "active",
  "mfaEnrolled": true,
  "invitedBy": "s_owner",
  "lastLoginAt": "2027-02-10T08:30:00+05:30"
}
```

- **Relationships:** referenced by audit logs, reports and verification.
- **Indexes:** `status` + `role`.
- **Permissions:** Super Admin reads all. Only `manageStaff` and `startStaffSession` write.
- **Security:** this record alone decides. `invited` becomes `active` at the first login with a second factor. See the security plan.

### 5.2 `audit_logs`

- **Purpose:** permanent record of privileged actions.
- **Document ID:** auto.
- **Fields:** `actorId`, `actorName`, `actorRole`, `action`, `targetType`, `targetId`, `reason`, `before` (map), `after` (map), `requestId`, `at`.

```json
{
  "actorId": "s_moderator1",
  "actorName": "Field Moderator",
  "actorRole": "moderator",
  "action": "worker.approve",
  "targetType": "worker",
  "targetId": "w_ramesh",
  "reason": "In-person check completed",
  "before": {"verificationStatus": "submitted"},
  "after": {"verificationStatus": "approved"},
  "requestId": "req_8f2",
  "at": "2027-02-01T12:00:00+05:30"
}
```

- **Relationships:** staff member and affected object.
- **Indexes:** `targetId` + `at` desc; `actorId` + `at` desc; `action` + `at` desc.
- **Permissions:** staff with `audit.view` read; a moderator only entries with the own `actorId`. Function creates. Nobody updates or deletes through an application.
- **Security:** phone numbers and addresses are masked in `before` and `after`. A weekly copy goes to a storage bucket with a retention lock.

### 5.3 `support_tickets`

- **Purpose:** help requests and data requests.
- **Document ID:** auto, with a short `number` for phone calls.
- **Fields:** `number`, `userId`, `userName`, `phone`, `category`, `firstText`, `status` (`open`, `waiting_user`, `resolved`), `isClosed`, `assignedTo` (map), `dueAt`, `messageCount`, `createdAt`, `updatedAt`. The next number is in `counters/support_tickets`.

```json
{
  "number": "KM-1042",
  "userId": "w_ramesh",
  "userName": "Ramesh Kumar",
  "phone": "+919800000002",
  "category": "worker_profile",
  "firstText": "My new photo does not appear.",
  "status": "open",
  "isClosed": false,
  "assignedTo": null,
  "dueAt": "2027-02-12T18:00:00+05:30",
  "messageCount": 1
}
```

- **Relationships:** user. `messages/{001}` holds `senderRole`, `userId` (the owner), `text`, `at`, `isInternal`.
- **Indexes:** `userId` + `createdAt` desc; `isClosed` + `createdAt` desc.
- **Permissions:** the owner reads the ticket and messages that are not internal. Staff with `reports.resolve` read all. Function writes.
- **Security:** internal notes are blocked by rules, not merely hidden on screen.

### 5.4 `app_config`

- **Purpose:** settings that change without a release.
- **Document ID:** `public` (apps) and `private` (backend).
- **Fields in `public`:** `minVersion`, `latestVersion`, `whatsNew` (what changed, `en` and `hi`), `maintenance`, `supportPhone`, `catalogueVersion`, `legalVersions`, `features` (map of switches).
- **Fields in `private`:** `limits`, `rankWeights`, `graceDays`, `refundLimitsPaise`, `pilotTier`.

```json
{
  "minVersion": "1.0.0",
  "latestVersion": "1.0.2",
  "whatsNew": {"en": "Dark theme\nFaster search", "hi": "डार्क थीम\nतेज़ खोज"},
  "maintenance": false,
  "supportPhone": "+910000000000",
  "catalogueVersion": 7,
  "legalVersions": {"privacy": 1, "terms": 1},
  "features": {"urgentFlag": true},
  "plans": {"isOn": false, "startedAt": null, "trialUntil": null, "trialDone": false, "freeLimits": {}}
}
```

- **Relationships:** none. **Indexes:** none.
- **Permissions:** `public` is readable by all. `private` is readable by Super Admin. Only `updateAppConfig` writes.
- **Security:** passwords and keys are never stored here. They belong in Secret Manager.

### 5.5 `deletion_requests`

- **Purpose:** tracks account deletion to completion.
- **Document ID:** `uid`.
- **Fields:** `requestedAt`, `requestedVia` (`app` or `website`), `scheduledFor`, `status` (`pending`, `processing`, `cancelled`, `completed`), `blockedReason` (`open_jobs`, `open_report`), `skipsWait`, `pausedWorker`, `userName`, `phone`, `completedAt`. After the end only the dates and the state stay.

```json
{
  "requestedAt": "2027-03-01T10:00:00+05:30",
  "requestedVia": "app",
  "scheduledFor": "2027-03-08T10:00:00+05:30",
  "status": "pending",
  "blockedReason": null,
  "skipsWait": false,
  "pausedWorker": true,
  "userName": "Ramesh Kumar",
  "phone": "+919800000002",
  "completedAt": null
}
```

- **Relationships:** user. **Indexes:** `status` + `scheduledFor`.
- **Permissions:** the owner reads. Staff with `customers.view` read. Function writes.
- **Security:** a request from the website must be confirmed by OTP.
- **Related:** `restricted_phones/{sha256}` holds `kind` and `expireAt` for a banned or suspended worker who deleted the account. Nobody can read it.

### 5.6 `stats`

- **Purpose:** ready-made dashboard totals.
- **Document ID:** `daily_{yyyy-mm-dd}_{zoneId}`, and `all` for every town; from Release 2 also `revenue_{yyyy-mm-dd}`.
- **Fields:** `date`, `zoneId`, `newCustomers`, `newWorkers`, `listedWorkers`, `contacts`, `enquiries`, `accepted`, `declined`, `expired`, `completed`, `cancelled`, `disputed`, `reviews`, `reports`, `updatedAt`. Searches are not recorded.

```json
{
  "date": "2027-02-10",
  "zoneId": "up_kushinagar_padrauna",
  "newCustomers": 18,
  "newWorkers": 2,
  "listedWorkers": 64,
  "contacts": 41,
  "enquiries": 23,
  "accepted": 16,
  "declined": 4,
  "expired": 3,
  "completed": 11,
  "cancelled": 1,
  "disputed": 0,
  "reviews": 7,
  "reports": 1
}
```

- **Relationships:** zone. **Indexes:** `zoneId` + `date` both ways.
- **Permissions:** staff with `analytics.view` read. Function writes.
- **Security:** revenue is never added here, because more staff can read this collection. From Release 2 it is stored in `revenue_{yyyy-mm-dd}`, readable only with `payments.view`.

### 5.7 `broadcasts`

- **Purpose:** record of push campaigns.
- **Document ID:** the day in India, `yyyy-mm-dd`, so there is at most one a day.
- **Fields:** `title` (map), `body` (map), `audience` (map: `mode` `all`, `customer` or `worker`; `zoneIds`), `status` (`sending`, `sent`, `failed`), `sentCount`, `createdBy` (map), `createdAt`, `sentAt`.

```json
{
  "title": {"en": "New workers near you", "hi": "आपके पास नए कामगार"},
  "body": {"en": "See who is available today.", "hi": "देखें आज कौन उपलब्ध है।"},
  "audience": {"mode": "customer", "zoneIds": ["up_kushinagar_padrauna"]},
  "status": "sent",
  "sentCount": 412,
  "createdBy": {"uid": "s_owner", "name": "Owner"},
  "sentAt": "2027-02-15T17:00:00+05:30"
}
```

- **Relationships:** staff member. **Indexes:** none.
- **Permissions:** staff with `broadcasts.send` read. Function writes.
- **Security:** sent only to people who agreed to marketing messages. At most one a day.

## 6. Technical collections

No client can read or write these.

| Collection | Document ID | Fields | Purpose |
|---|---|---|---|
| `rate_limits` | `{action}_{uid}_{window}` | `count`, `expireAt` | Usage limits |
| `request_keys` | `{uid}_{clientRequestId}` | `action`, `result`, `expireAt` | A retried request returns the first result |
| `enquiry_locks` | `{customerId}_{workerId}_{serviceId}` | `enquiryId`, `expireAt` | One open enquiry per combination |
| `counters` | `receipt_2027_28`, `slot_{service}_{zone}` | `value` | Receipt numbers and slot capacity |
| `reconciliation_runs` | `{type}_{yyyy-mm-dd-hh}` | `checked`, `matched`, `fixed`, `issues` (array), `finishedAt` | Payment checks; staff with `payments.reconcile` can read |

None needs a composite index. `expireAt` uses Firestore's automatic deletion, which can run late, so code always checks the time as well.

## 7. Copied data and who keeps it correct

| Copy | Source | Updated by |
|---|---|---|
| Worker name and service in favourites | `workers` | Refreshed when the list opens |
| State and time of a booking, in its enquiry | `bookings` | Saved together by `saveBooking` |
| Names in enquiries and bookings | `users`, `workers` | Not updated; it is the name at that time |
| `searchKeys`, `isListed` | Services, localities, status, entitlement | `syncWorkerListing` |
| Ratings | `reviews` | Review transaction, with a nightly check |
| `featuredKeys` | `featured_slots` | `runSubscriptionLifecycle` |

## 8. Retention

Proposed periods, to be confirmed by a lawyer:

| Data | Keep |
|---|---|
| Notifications | 90 days |
| Enquiry and evidence photos | 90 days after closing, longer if disputed |
| Exact address in bookings | 90 days after completion; participants lose access after 7 days |
| Enquiries and bookings | 3 years, anonymised if the account is deleted |
| Payments and receipts | 8 years, or as the accountant advises |
| Audit logs | 3 years |
| Backups | Daily for 7 days, weekly for 8 weeks |

**On account deletion:** see `functions/src/accounts/erase_account.ts` and decision 0014.

| Data | What happens |
|---|---|
| Login, `users` with every subcollection, `workers` with every subcollection, photos, `worker_contacts`, `support_tickets`, prepared profile | Deleted |
| Copies of the name in other people's saved workers and blocks | Deleted |
| `enquiries`, `bookings` | Name, words, photos, address and numbers are removed |
| `reviews` | Stay without the name; a worker's replies are removed |
| `reports` | Stay without name and number, 3 years |
| `audit_logs`, backups, later payments | Stay for the time in the table above |

## 9. Changing the schema

1. Add new fields as optional and make apps tolerate their absence.
2. Release the backend before the app that needs it.
3. Backfill with a script that can be repeated safely.
4. Remove old fields only after the minimum supported version has moved on.
