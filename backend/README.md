# Shifa backend

REST API for the Shifa pharmacy platform. Node.js + Express + MySQL.

- [Setup](#setup)
- [How the API works](#how-the-api-works)
- [Endpoints](#endpoints): [Auth](#auth) · [Medicines](#medicines) · [Pharmacies](#pharmacies) · [Orders](#orders-patients) · [Reminders](#medication-reminders) · [Alerts](#alerts-for-patients) · [Assistant](#medicine-information-assistant) · [Donations](#donations) · [Rewards](#rewards) · [Pharmacy admin](#pharmacy-admin) · [Platform admin](#platform-admin) · [Reports](#reports)
- [Configuration](#configuration)
- [Security](#security)
- [Tests](#tests)

## Setup

You need Node.js 18 or newer and a running MySQL 8 server.

```bash
cd backend
npm install
cp .env.example .env        # Windows: copy .env.example .env
```

Edit `.env`: set `DB_PASSWORD` (and `DB_USER` if it is not `root`) and a `JWT_SECRET`. The server will not start with the placeholder secret. Generate one with:

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Then create the database and start the server:

```bash
npm run migrate     # creates the `shifa` database and all tables (safe to run again)
npm run seed        # optional: 3 sample medicines, 3 sample pharmacies with hours and delivery zones
npm run dev         # http://localhost:3000, restarts on file changes
```

Check it: <http://localhost:3000/api/health> should answer `{"status":"ok","database":"up"}`.

| Command | What it does |
|---|---|
| `npm run dev` | Start with auto-restart (development) |
| `npm start` | Start normally |
| `npm run migrate` | Create or upgrade the database. Run it again after pulling new changes. |
| `npm run seed` | Load the sample data (never overwrites existing data) |
| `npm run create-admin -- "Name" email password` | Create (or promote) a **platform admin**. There is no public way to become one. |
| `npm test` | Run the automated end-to-end tests (see [Tests](#tests)) |

Uploaded files (prescriptions, donation photos) are saved in `backend/uploads/` and are not committed to git.

## How the API works

**Base URL:** `http://localhost:3000/api`. From the Android emulator use `http://10.0.2.2:3000/api`.

**Format.** JSON in, JSON out, except file uploads (`multipart/form-data`) and CSV downloads.

**Login.** `POST /auth/login` returns a `token`. Send it on every protected request:

```
Authorization: Bearer <token>
```

**Roles.** Every user has one role. The server reads the role from the database on each request, so a role change applies immediately.

| Role | Who | Gets |
|---|---|---|
| `patient` | Everyone who registers | Orders, reminders, donations, assistant |
| `pharmacy_admin` | Manages one pharmacy | That pharmacy's stock, orders, hours, reports |
| `platform_admin` | Runs the platform | Users, pharmacies, platform reports |

In the tables below, **public** means no login, **any user** means any logged-in user, otherwise the role is named.

**Errors.** Always `{ "error": "message" }` with a normal status code:

| Code | Meaning |
|---|---|
| 400 | Something in the request is wrong (the message says what) |
| 401 | Missing, expired or invalid token |
| 403 | Logged in, but the role is not allowed |
| 404 | Not found. Also used when it exists but belongs to someone else. |
| 409 | Not allowed in the current state (for example cancelling a completed order) |
| 429 | Too many requests. Wait for the number of seconds in the `Retry-After` header. |
| 503 | An outside service (OpenFDA) is down |

**Conventions**
- **Dates** are `YYYY-MM-DD`, **times** are `HH:MM` (24 hour). "Today" and opening hours use Palestine time.
- **Days of the week** are numbers `0` (Sunday) to `6` (Saturday).
- **Money** is a number in ₪ with at most 2 decimals.
- **Uploads:** JPG or PNG (prescriptions also allow PDF), at most 5 MB.

## Endpoints

### Auth

| Method | Path | Who | Notes |
|---|---|---|---|
| POST | `/auth/register` | public | `{name, email, password}` (password 8+ characters). Always creates a `patient`. Returns `201 {token, user}`. `409` if the email exists. |
| POST | `/auth/login` | public | `{email, password}` → `{token, user}`. Limited to 10 tries per account and 20 per device every 15 minutes. |
| POST | `/auth/google` | public | `{idToken}`: the Google ID token the app gets from Google Sign-In. Returns `{token, user}` like login. |
| POST | `/auth/facebook` | public | `{accessToken}`: the access token the app gets from Facebook Login. Returns `{token, user}` like login. |
| GET | `/auth/providers` | public | `{google: {enabled, clientId}, facebook: {enabled, appId}}`: which social buttons work, plus the public ids the app needs to start each sign-in. |
| GET | `/auth/me` | any user | `{id, name, email, role}` |
| POST | `/auth/password-reset-requests` | public | `{email, contact?}` → `202 {received: true}` whether or not the email has an account (so it cannot reveal who is registered). There is no email service: the request waits for a platform administrator, who sets a temporary password. One open request per account; 5 per hour per device. |

`DELETE /profile` (patients) deletes the signed-in account. Body `{confirm: "DELETE", password}`; an account that only signs in with Google or Facebook may leave out `password`. `401` for a wrong password, `409` while orders are in progress, `403` for staff accounts (a platform administrator deletes those). Personal and health data are erased (addresses, reminders, children and vaccinations, home box, watches, forum posts, comments, likes and reports, reward points, sign-in links), the name and email are replaced, and sign-in stops. Orders, prescriptions, donations, ratings and complaints stay without the name. 5 attempts per 15 minutes.

`POST /profile/sign-out-everywhere` (any user) ends every session of the account: tokens carry the account's `token_version`, which this raises, so every older token gets `401`. The answer is `{token}`, a fresh token for the device that asked. A new password set by a platform administrator also raises it. 5 attempts per 15 minutes.

`POST /profile/change-password` (any user) accepts `{currentPassword, newPassword}`. The new password must have at least 8 characters and at most 72 UTF-8 bytes, matching registration's minimum and bcrypt's input limit. The endpoint verifies the current password and stores a bcrypt hash using the project's existing cost factor (10). Social-only accounts, which have no user-known local password, cannot use this endpoint; accounts linked to a social provider can change their local password by supplying it. Social sign-in remains available.

`user` is `{id, name, email, role}`.

**Social sign-in.** The app signs the user in with Google or Facebook, then sends the token it received to the matching endpoint. The server checks the token itself (Google: signature, audience and issuer; Facebook: the token must belong to this app) and never trusts an email sent by the app.
- A person seen for the first time gets a new `patient` account with a random password nobody knows.
- If a `patient` account with the same email already exists, the Google/Facebook account is linked to it. The password keeps working.
- An email that belongs to a `pharmacy_admin` or `platform_admin` is never linked: `403`, sign in with the password.
- `400` if the provider shares no email address (Facebook accounts without one). `401` for a bad, expired or foreign token and for a Google email that is not verified. `501` if the server has no Google/Facebook settings (see [Configuration](#configuration)). `502` if the provider cannot be reached.

### Medicines

| Method | Path | Who | Notes |
|---|---|---|---|
| GET | `/medicines?search=` | public | Searches name and generic name. → `[{id, name, genericName, strength, category, requiresPrescription, offerCount}]` |
| GET | `/medicines/:id/offers` | public | Price per pharmacy, cheapest first → `[{pharmacyId, pharmacyName, area, price, available}]`. Use `pharmacyId` to place an order. `available` is false when out of stock, switched off or expired. |
| GET | `/medicines/:id/alternatives` | public | Other products that can stand in for it → `{medicine, sameIngredient, sameCategory}`, each a list of `{id, name, genericName, strength, category, requiresPrescription, availableOffers, lowestPrice}`. `sameIngredient` shares the active ingredient (case and spaces ignored); `sameCategory` only the category, so it is never a like-for-like swap. In-stock first, cheapest first. Stock counts only available, unexpired, non-zero-quantity items of active pharmacies. |
| POST | `/medicines` | pharmacy_admin, platform_admin | Add to the shared catalog: `{name, genericName, strength, category, requiresPrescription?}` |

### Pharmacies

| Method | Path | Who | Notes |
|---|---|---|---|
| GET | `/pharmacies?area=&delivery=true` | public | → `[{id, name, area, address, phone, latitude, longitude, deliveryAvailable, averageRating, ratingCount, openNow}]`. `openNow` is `null` when the pharmacy has not published hours. |
| GET | `/pharmacies/:id` | public | Same, plus `hours: [{day, closed, opens, closes}]` and `deliveryZones: [{area, fee}]` |
| GET | `/pharmacies/:id/medicines?search=` | public | What this pharmacy sells, for its own page: `[{id, name, genericName, strength, category, requiresPrescription, price, available}]`. `price` is this pharmacy's price. Sellable medicines come first, then by name. `available` is false when switched off or past its expiry date. `404` for an unknown pharmacy. |
| GET | `/pharmacies/:id/ratings?limit=20&offset=0` | public | `{average, count, breakdown: {1..5}, ratings: [{id, stars, comment, createdAt, reviewer}]}`. `reviewer` is the first name only. |

### Orders (patients)

All order endpoints need the `patient` role.

| Method | Path | Notes |
|---|---|---|
| POST | `/orders` | See below. Returns `201` with the full order. |
| GET | `/orders` | My orders, newest first: `[{id, status, fulfillment, total, createdAt, pharmacyName, itemCount}]` |
| GET | `/orders/:id` | Full order (below) |
| POST | `/orders/:id/cancel` | Only while `awaiting_prescription` or `pending` |
| POST | `/orders/:id/prescription` | `multipart/form-data`, field `file`. Only while `awaiting_prescription`, and only one pending upload at a time. |
| PUT | `/orders/:id/rating` | `{stars: 1-5, comment?}`. Only for `completed` orders. Sending again changes it. |
| GET / DELETE | `/orders/:id/rating` | Read or remove my rating |
| GET | `/prescriptions/:id/file` | Download a prescription: the patient who uploaded it, that pharmacy's admin, or a platform admin |

**Create an order**

```json
{
  "pharmacyId": 1,
  "fulfillment": "pickup",
  "items": [{ "medicineId": 1, "quantity": 2 }],
  "notes": "optional"
}
```

For `"fulfillment": "delivery"` also send `deliveryAddress` and `deliveryArea`. The area must be one of the pharmacy's delivery zones, and its fee is added to the total. Prices are copied from the pharmacy's stock at the moment of ordering, so later price changes do not change the order. The order is refused if a medicine is not sold by that pharmacy, is unavailable or expired, or the pharmacy has fewer units than requested.

**Order object:** `{id, userId, customerName, pharmacyId, pharmacyName, fulfillment, deliveryAddress, deliveryArea, deliveryFee, status, total, notes, createdAt, updatedAt, rating, items: [{medicineId, name, strength, quantity, unitPrice, requiresPrescription}], prescriptions: [{id, originalName, mimeType, status, reviewNote, createdAt, reviewedAt}]}`

**Order statuses**

```
awaiting_prescription ──(pharmacy approves the prescription)──▶ pending
pending ──▶ confirmed ──▶ preparing ──▶ ready (pickup) ──────────────▶ completed
                                    └─▶ out_for_delivery (delivery) ──▶ completed
pending / awaiting_prescription / confirmed ──▶ rejected   (by the pharmacy)
awaiting_prescription / pending ──▶ cancelled              (by the patient)
```

An order containing a medicine that needs a prescription starts as `awaiting_prescription`. If the pharmacy rejects the prescription (a reason is required) the order stays there and the patient can upload a new one.

### Medication reminders

Any logged-in user. Everyone only sees their own.

| Method | Path | Notes |
|---|---|---|
| POST | `/reminders` | `{medicineId or medicineName, dosage?, times: ["08:00","20:00"], startDate?, endDate?, dosesRemaining?, notes?}`. `201` with the reminder. |
| GET | `/reminders?active=true` | My reminders |
| GET | `/reminders/today?date=` | Every dose due that day (default today): `{date, doses: [{scheduleId, medicineName, dosage, time, status, overdue}]}` where `status` is `pending`, `taken` or `skipped` |
| GET / PUT / DELETE | `/reminders/:id` | `PUT` changes any of the POST fields, plus `active` (pause/resume) |
| POST | `/reminders/:id/doses` | `{time, status: "taken"\|"skipped", date?}`. Marking a dose taken uses up one of `dosesRemaining`. |

A reminder is `{id, medicineId, medicineName, dosage, startDate, endDate, dosesRemaining, notes, active, times}`.

### Children and vaccinations

All routes need a signed-in user and only ever see that user's own children. The schedule is data in `src/data/vaccine-schedule.json` (a reference schedule based on WHO guidance, flagged `official: false`; replace the file's contents with the Ministry of Health schedule when it is available, keeping the same shape). Only the doses that were given are stored.

| Method | Path | Notes |
|---|---|---|
| GET | `/children` | `[{id, name, birthDate, sex, summary}]`; `summary` is `{total, done, overdue, next}` |
| POST | `/children` | `{name, birthDate, sex?}` (`sex` is `female` or `male`). The birth date cannot be in the future or more than 18 years back. Up to 10 children per account. |
| DELETE | `/children/:id` | Also deletes the child's vaccination records |
| GET | `/children/:id/vaccinations` | `{child, source, summary, doses}`; each dose is `{code, vaccine, dose, dueMonths, dueDate, status, givenOn, note}` with `status` one of `done`, `overdue`, `due` (from 14 days before the due date), `upcoming`. A dose becomes `overdue` one month after its due date. |
| PUT | `/children/:id/vaccinations/:code` | Marks a dose as given: `{givenOn, note?}`. Not before the birth date, not in the future. Sending it again updates it. |
| DELETE | `/children/:id/vaccinations/:code` | Undoes "given" |
| POST | `/children/:id/assistant` | The vaccine assistant: `{messages, language}` like `/health-assistant/chat`, answered as `{reply, emergency, demo, refused}`. The model is told the child's age, sex and every dose with its status (never the name), and that the schedule is not the official one when it is not. Shares the assistant's daily limit; 12 a minute. |

### Health forum

Posts about health, with an optional YouTube link. Reading is public (a signed-in reader also gets their own likes). A patient's post is held as `pending` until a platform administrator approves it; posts from pharmacy managers and administrators are published at once and carry a `verified` badge. Nothing is shown as medical advice: the app puts a notice above the feed.

| Method | Path | Who | Notes |
|---|---|---|---|
| GET | `/forum/categories` | public | `tips`, `medicines`, `nutrition`, `children`, `chronic`, `general` |
| GET | `/forum/posts?category=&before=` | public | Published posts, newest first, 20 per page → `{posts, hasMore}`; pass the last `id` as `before` for the next page. Each post: `{id, title, body, category, videoUrl, status, createdAt, author:{name, verified}, likeCount, commentCount, likedByMe, mine}`. The author's email and id are never sent. |
| GET | `/forum/posts/:id` | public | Published posts; the author and administrators can also open a pending or rejected one |
| GET | `/forum/my-posts` | signed in | My posts in every state except removed, with `reviewNote` for a rejected one |
| POST | `/forum/posts` | signed in | `{title (5-150), body (20-5000), category?, videoUrl?}` → `{id, status}`. `videoUrl` must be an `https` YouTube link (it is stored as `https://www.youtube.com/watch?v=ID`). 5 posts per day. |
| DELETE | `/forum/posts/:id` | author or administrator | Marks it removed; an administrator's removal is written to the activity log |
| POST | `/forum/posts/:id/like` | signed in | Likes, or takes the like back → `{liked, likeCount}`; published posts only |
| GET / POST | `/forum/posts/:id/comments` | read public, write signed in | `{body}` up to 1000 characters; 30 comments per day |
| DELETE | `/forum/comments/:id` | author or administrator | |
| POST | `/forum/posts/:id/report`, `/forum/comments/:id/report` | signed in | `{reason}` (3-255). One report per person per item; reporting again updates it. |
| GET | `/forum/admin/pending` | platform administrator | Posts waiting for a decision, oldest first |
| POST | `/forum/admin/posts/:id/approve`, `/reject` | platform administrator | `reject` needs `{note}`, which the author sees |
| POST | `/forum/admin/posts/:id/suggest` | platform administrator | `{language?}`. A suggested decision (`approve`, `review` or `reject`) for a pending post; it changes nothing. Rule checks always run (`flags`: phone numbers or links, selling, telling people to stop a medicine, cure claims, doses); with Gemini set up the model also reads the title and text (never the author) and gives `reason` and `concerns` (`ai: true`), counted against the assistant's daily limit. Otherwise the rules decide and `note` says why (`not_set_up`, `model_failed`, `model_refused`, `daily_limit`). 20 per minute. |
| GET | `/forum/admin/reports`, POST `/forum/admin/reports/:id/resolve` | platform administrator | Open reports with the reported text |

### Home medicine box

A signed-in user's own list of medicines kept at home, each with its expiry date. Dates are compared in Palestine time. `status` is `expired` (date passed), `soon` (today up to 30 days ahead) or `ok`; `daysLeft` is negative once expired, and only a medicine that is not expired has `donatable: true`.

| Method | Path | Notes |
|---|---|---|
| GET | `/home-medicines` | `{items, summary:{total, expired, soon}}`, soonest expiry first |
| POST | `/home-medicines` | `{name, expiryDate, strength?, quantity?, notes?}`; the date may be in the past (up to 10 years) or up to 20 years ahead. Up to 100 per account. |
| PUT | `/home-medicines/:id` | Same fields |
| DELETE | `/home-medicines/:id` | |

### "Tell me when it is available"

| Method | Path | Notes |
|---|---|---|
| GET | `/watches` | The medicines I am waiting for: `{medicineId, name, strength, available, availableOffers, lowestPrice}` |
| GET | `/watches/:medicineId` | `{watching}` |
| PUT | `/watches/:medicineId` | Start waiting (safe to repeat); up to 50 per account |
| DELETE | `/watches/:medicineId` | Stop waiting (safe to repeat) |

"Available" uses the same rule as alternatives: a pharmacy that is not suspended has it marked available, not past its expiry date, with a quantity left (or none recorded). Nothing is sent out: `GET /alerts` adds `medicine_available` (info) while a watched medicine is in stock, plus `medicine_expired` (urgent) and `medicine_expiring` (warning, 30 days or less) for the home box. An explicit watch ignores the general `medicine_availability` preference, because the person asked for it.

### Health readings (patients)

| Method | Path | Notes |
|---|---|---|
| GET | `/health-readings?kind=&days=` | Own readings, newest first, for the last `days` (1–730, default 90), with a summary per kind: count, latest, average (and the lower blood pressure number), and how many were outside the normal range. |
| POST | `/health-readings` | `{kind, value, value2?, context?, note?, measuredAt?}`. `kind` is `glucose`, `blood_pressure`, `weight` or `heart_rate`; blood pressure needs `value2` (diastolic, below `value`); blood sugar takes `context` (`fasting`, `after_meal`, `random`). `measuredAt` is `YYYY-MM-DDTHH:MM`, not in the future. Answers `201` with the reading and its `level` (`low`, `normal`, `raised`, `high`, `very_high`; none for weight), from the usual adult ranges (ADA, AHA). 2000 readings per account. |
| DELETE | `/health-readings/:id` | Own readings only. |

### Monthly health report (patients)

| Method | Path | Notes |
|---|---|---|
| GET | `/health-report?month=YYYY-MM` | One month (this month by default, up to 24 months back, never ahead): readings per kind (count, average, lowest, highest, outside normal, very high, low; blood sugar by when it was taken; weight change), doses due against doses taken from the reminders, children's overdue and due vaccines, the medicine box, orders, and `highlights` (codes such as `bp_very_high`, `low_adherence`, `vaccines_overdue`, `nothing_recorded`). |
| POST | `/health-report/summary` | `{month?, language?}`. A short written summary of that month. With the AI assistant set up it is written by the model from the numbers alone (no name, email or notes are sent) and counts against the assistant's daily limit; answers `{summary, ai: true}`. Without the assistant, for an empty month, or when the model fails, the summary is written from the numbers by rules: `{summary, ai: false}`. 6 per minute. |

### Stock running out (pharmacy admins)

`GET /pharmacy-admin/inventory/forecast` gives, for each medicine in the pharmacy's stock, what patients ordered in the last 7 and 30 days (orders not rejected or cancelled), a daily rate that weighs the last week as much as the month, `daysLeft` and `runOutDate` for the recorded quantity, `trend` (`rising` when the last week is well above the month), `suggestedReorder` (about 30 days of stock) and `level`: `out`, `critical` (7 days or less), `soon` (14 or less), `unknown` (ordered but no quantity recorded), `ok` or `no_demand`, the most urgent first. Orders do not lower the recorded quantity, so the estimate assumes the quantity is today's.

### Notification preferences

`GET /profile/notification-preferences` and `PATCH /profile/notification-preferences` require a login and always operate on the authenticated account. The PATCH body may contain any subset of `order_updates`, `medication_reminders`, `medicine_availability`, and `promotions`; every value must be a boolean. Defaults are `true` for order updates and medication reminders, and `false` for medicine availability alerts and promotions.

### Alerts for patients

`GET /alerts` (any user) → what the person should act on, urgent first. Each item has `type`, `severity`, `scheduleId`, `medicineName`, and the app writes the message:

| `type` | `severity` | Extra fields |
|---|---|---|
| `out_of_supply` | urgent | |
| `low_supply` (3 days or less left) | warning | `dosesRemaining`, `daysLeft` |
| `missed_dose` (earlier today, not marked) | warning | `time` |
| `course_ending` (3 days or less) | info | `daysLeft` |
| `medicine_expired` (home box) | urgent | `homeMedicineId` |
| `medicine_expiring` (home box, 30 days or less) | warning | `homeMedicineId`, `daysLeft` |
| `medicine_available` (a watched medicine is in stock) | info | `medicineId`, `availableOffers`, `lowestPrice` |
| `vaccine_overdue` (one per child, doses past their grace period) | warning | `childId`, `childName`, `overdueCount`, `vaccine`, `dose` (`{ar, en}`) |
| `vaccine_due` (one per child, next dose due within 14 days) | info | `childId`, `childName`, `vaccine`, `dose`, `dueDate`, `daysLeft` |

The vaccine alerts follow the schedule in `src/data/vaccine-schedule.json`; while that is the WHO reference schedule, the dates are a guide, not the official Palestinian ones.

### Medicine information assistant

Any logged-in user, 30 requests per minute. It only **quotes official FDA drug labels** (via openFDA). It never writes medical text itself. The labels are American and may differ from medicines sold in Palestine; every response includes a disclaimer in Arabic and English.

| Method | Path | Notes |
|---|---|---|
| GET | `/assistant/topics` | The 12 topics: `indications, dosage, warnings, when_not_to_use, side_effects, interactions, pregnancy, children, elderly, overdose, storage, description` |
| GET | `/assistant/medicines/:id?topic=` | The label of a catalog medicine (all sections, or just one `topic`) |
| GET | `/assistant/search?name=ibuprofen&topic=` | Same, for any medicine name (use the English generic name) |
| POST | `/assistant/ask` | `{medicineId or name, question}` (3-300 characters, English or Arabic) → the matching sections (at most 3) |

Response: `{medicine: {name, searchedAs}, source: {name, url, labelTitle, labelEffectiveDate, labelId, retrievedAt}, disclaimer: {ar, en}, availableTopics, sections: [{key, title: {ar, en}, text, truncated}]}`. `/ask` adds:
- `notInLabel`: topics the question is about but the label has no section for (many over-the-counter labels have no side-effects section), with a `message {ar, en}` when nothing could be shown.
- `message {ar, en}` when it could not tell which topic was meant. It never guesses.
- `caution {ar, en}` when the question sounds personal ("should I give it to my child?").

`404` means no FDA label was found. `503` means openFDA did not answer.

### Herbs with a medicine

`GET /assistant/herbs` lists the herbs and foods the check knows by name (`id`, `ar`, `en`). `POST /assistant/herbs` `{medicineId | name, herbs: [ids, 1 to 8], explain?, language?}` searches the medicine's whole official FDA label (boxed warning, contraindications, interactions, warnings, precautions, patient information) for each herb by name, and answers with the sections searched, each herb's sentences (`mentioned` true or false) and sentences about herbal products in general. A herb the label does not name is "not mentioned", never "safe". With `explain: true` and the AI assistant set up, `explanation` restates the found sentences in plain words (from those sentences only, counted against the assistant's daily limit); otherwise `explanation` is null and `explanationNote` says why. Same sign-in and limit as the medicine assistant.

### Health assistant (chat)

Signed-in users only, 12 requests per minute and `AI_DAILY_LIMIT` (default 40) per person per day. A chat about everyday symptoms, home care, herbs, medicines and vaccines. It needs a key for one model: **`GEMINI_API_KEY`** (Google, free to start) or **`ANTHROPIC_API_KEY`** (Claude, paid). Without a key it answers with a clearly labelled demo reply (`demo: true`), so the feature can be built and shown without spending anything. Nothing about the patient (name, email, medicines) is sent to the model, only the conversation. The prompt forbids diagnosis and, by default, doses (`AI_ALLOW_DOSES=true` changes that).

| Method | Path | Notes |
|---|---|---|
| GET | `/health-assistant/status` | `{provider: "gemini", "claude" or "demo", mealProvider and prescriptionProvider: "gemini" or "demo", dailyLimit, maxMessageLength}` |
| POST | `/health-assistant/chat` | `{messages: [{role: "user" or "assistant", content}], language: "ar" or "en"}`: the last 12 messages, each up to 1500 characters, ending with a user message |
| POST | `/health-assistant/meal` | Multipart form: `photo` (JPG or PNG, up to 5 MB, checked by its first bytes), optional `conditions` (comma separated: `diabetes`, `hypertension`, `heart`, `kidney`, `weight_loss`, `pregnancy`, `celiac`), optional `note` (up to 300 characters), `language`. Returns `{analysis: {isFood, title, servingBasis, dishes: [{name, portion}], calories: {min, max}, nutrients: {protein, carbs, fat, fiber} (grams), benefits, cautions, conditionNotes, tips, confidence}, demo, refused}`. The photo is kept in memory for the request and never saved. Uses the Gemini key (demo answer without one; Claude is not wired for photos); shares the daily limit with the chat; 8 a minute |
| POST | `/health-assistant/prescription` | Multipart form: `photo` (JPG, PNG or PDF up to 5 MB, checked by its first bytes) and `language`. Returns `{reading: {isPrescription, items: [{written, name, genericName, strength, form, legible, matches}], notes, confidence}, demo, refused}`; each match is a catalogue product `{id, name, genericName, strength, category, requiresPrescription, offerCount, availableCount, lowestPrice, match: "same" or "related"}`. Only names, strengths and forms are read, never dosing instructions. The file is kept in memory and never saved; the app attaches it to the order at checkout. Demo reading without a Gemini key (still matched against the real catalogue). Shares the daily limit; 8 a minute. |

Response: `{reply, emergency, demo, refused}`. `emergency: true` means the message described an emergency (chest pain, trouble breathing, poisoning, ...): the reply is a fixed "call 101" card, the model is not called, and it does not count against the daily limit. `refused: true` means the model declined and the reply points to a pharmacist. `429` is the daily or per-minute limit, `503` the model service being unavailable or the key refused.

### Checkpoints ("رايح وين؟")

Public, 60 requests per minute. The latest checkpoint updates from the Aween Rayeh partner API, which the server calls with `AWEENRAYEH_API_KEY` so the key never reaches the app. One copy is shared by everyone for 30 seconds (the source allows 30 requests per minute); if the source fails, the last copy is served for up to 30 minutes with `stale: true`, and a `429` from the source is respected for its `Retry-After`.

| Method | Path | Returns |
|---|---|---|
| GET | `/roads/checkpoints` | `{configured, source: {name: {ar, en}, url}, generatedAt, fetchedAt, stale, checkpoints: [{id, name, city, entering: {status, updatedAt}, leaving: {status, updatedAt}}]}` |
| GET | `/roads/map` | `{checkpoints: [{id, name, nameEn, lat, lon, state, ageMinutes, entering, leaving, updatedAt, source: "aweenrayeh" or "palestinedata"}], sources, stale}`: every checkpoint with a position across the West Bank, for the map |

`configured: false` (and no checkpoints) means no key is set. `status` is `{state: "open", "congested", "closed" or "unknown", text}` when the source sends one, otherwise `null`: the guide documents only the time each direction last changed. `503` means the source could not be reached and there was no recent copy.

The map's positions come from Palestine Data (<https://live-api.zaidlab.xyz>, no key, 50 checkpoints per question), asked about twelve points across the West Bank; an area holding more than 50 is asked again in four pieces. The copy is shared for two minutes, then served for up to ten more while a new one is fetched (the first request after starting takes several seconds). Where an Aween Rayeh checkpoint has the same name (after normalising Arabic spelling), its status replaces Palestine Data's and `source` is `aweenrayeh`. Both sources ask to be credited wherever their data is shown; some Palestine Data readings come from channels marked no-redistribution, so ask them before a public launch.

### Donations

Any logged-in user. A donation is only reviewed here; nothing is handed over through the app.

| Method | Path | Notes |
|---|---|---|
| POST | `/donations` | JSON, or `multipart/form-data` to include a package photo (field `photo`, JPG/PNG). Fields: `medicineName, strength, form, quantity, expiryDate, approximateArea, storageConditions?, notes?`. Expired medicines are refused. |
| GET | `/donations` | My donations |
| GET | `/donations/:id` | Mine, or any donation for a reviewer |
| GET | `/donations/:id/photo` | The package photo (owner or reviewer) |
| DELETE | `/donations/:id` | Withdraw. Only while `pending_review`. |

A donation is `{id, userId, donorName, medicineName, strength, form, quantity, expiryDate, storageConditions, notes, approximateArea, hasPhoto, status, reviewNote, reviewedAt, createdAt}`.

**Statuses:** `pending_review` → `under_review` → `preliminarily_accepted` or `rejected` (a pending donation can also go straight to `rejected`). Accepted and rejected are final.

**Review** (pharmacy_admin, platform_admin; all reviewers share one queue):

| Method | Path | Notes |
|---|---|---|
| GET | `/donation-review?status=` | Oldest first |
| PATCH | `/donation-review/:id` | `{status, note?}`. A rejection needs a `note` (the reason). |

### Rewards

`GET /rewards` (any user) → `{balance, rules: [{reason, points}], history: [{id, points, reason, refId, createdAt}]}`. Points are earned automatically: **10** when one of your orders is completed and **50** when a donation is preliminarily accepted. The same order or donation is never rewarded twice. There is nothing to redeem yet.

### Pharmacy admin

All paths start with `/pharmacy-admin` and need the `pharmacy_admin` role. A pharmacy admin only ever sees their own pharmacy, which a platform admin assigns.

**Pharmacy profile**

| Method | Path | Notes |
|---|---|---|
| GET | `/pharmacy` | Full profile (same shape as `GET /pharmacies/:id`) |
| PUT | `/pharmacy` | Any of `name, area, address, phone, latitude, longitude, deliveryAvailable`. Only the fields you send change. Send latitude and longitude together. |
| PUT | `/hours` | `[{day: 0, opens: "08:30", closes: "21:00"}, {day: 5, closed: true}, ...]`. Replaces the whole week. |
| PUT | `/delivery-zones` | `[{area: "رام الله", fee: 5}, ...]`. Replaces all zones. |

**Stock**

| Method | Path | Notes |
|---|---|---|
| GET | `/inventory` | `[{medicineId, name, genericName, strength, price, available, quantity, lowStockThreshold, expiryDate}]` |
| PUT | `/inventory/:medicineId` | `{price, available?, quantity?, lowStockThreshold?, expiryDate?}`. Adds or updates. Fields left out keep their value; send `null` to clear `quantity` or `expiryDate`. A quantity of `0` makes it unavailable. `quantity: null` means the pharmacy does not count units. |
| DELETE | `/inventory/:medicineId` | Remove from this pharmacy |

Counted stock is taken when the pharmacy **confirms** an order, and given back if it then rejects it.

**Orders and prescriptions**

| Method | Path | Notes |
|---|---|---|
| GET | `/orders?status=` | `[{id, status, fulfillment, total, createdAt, customerName, itemCount, pendingPrescriptions}]` |
| GET | `/orders/:id` | Order object plus `nextStatuses`: the statuses it may move to (use it to draw the buttons) |
| PATCH | `/orders/:id/status` | `{status}`. `409` with the `allowed` list if the move is not allowed. |
| POST | `/orders/:id/prescriptions/:prescriptionId/review` | `{decision: "approved"\|"rejected", note?}`. A rejection needs a `note`. Approving moves the order to `pending`. |

**Alerts**

`GET /alerts?days=30` → `{summary: {pendingOrders, prescriptionsToReview}, alerts: [...]}`. Each alert has `type` (`expired`, `out_of_stock`, `expiring_soon`, `low_stock`), `severity`, `medicineId`, `name`, `quantity`, `lowStockThreshold`, `expiryDate` and `daysLeft` where it applies. `days` is how far ahead to warn about expiry.

**Services and products**

| Method | Path | Notes |
|---|---|---|
| GET | `/services` | `{services: [...]}` |
| PUT | `/services` | `{services}` from `blood_pressure, blood_sugar, vaccines, night_duty`. Replaces the whole list. |
| GET | `/products` | `[{id, name, category, price, available}]` |
| POST | `/products` | `{name, category, price, available?}`. Categories: `skin, hair, vitamins, baby, firstAid`. |
| PUT / DELETE | `/products/:id` | Change (same fields as `POST`) or remove |

Patients see the services and the available products, but products cannot be ordered through the app.

### Platform admin

All paths start with `/platform-admin` and need the `platform_admin` role.

| Method | Path | Notes |
|---|---|---|
| GET | `/stats` | Counts: `users, pharmacies, medicines, availableOffers, orders, donationsToReview, ratings, pendingApplications, openComplaints` |
| GET | `/users` | All users |
| PATCH | `/users/:id/role` | `{role}`. You cannot remove your own admin role. |
| GET | `/pharmacies` | Every pharmacy with its admin: `[{id, name, area, adminUserId, adminName, adminEmail}]` |
| POST | `/pharmacies` | `{name, area, adminUserId?}`. The user becomes a `pharmacy_admin`. |
| PUT | `/pharmacies/:id/admin` | `{userId}`. Assign or change the pharmacy's admin. |
| DELETE | `/ratings/:id` | Remove a fake or abusive rating |

**Accounts.** None of these work on your own account or on another platform admin (remove that role first).

| Method | Path | Notes |
|---|---|---|
| POST | `/users` | `{name, email, password}`. Creates a `patient`. |
| PATCH | `/users/:id/suspension` | `{suspended}`. A suspended account cannot sign in and its open sessions stop working. |
| POST | `/users/:id/reset-password` | `{temporaryPassword}`, shown only in this answer. Also closes the account's open password-reset request. |
| GET | `/password-reset-requests` | Open "I forgot my password" requests, oldest first: `id, userId, name, email, phone, role, contact, createdAt` |
| POST | `/password-reset-requests/:id/dismiss` | Closes a request without a new password. `404` if it is not open. |
| DELETE | `/users/:id` | Erases personal details and saved data (see `src/services/accountDeletion.js`); past orders stay for the pharmacy's records. `409` while the account has orders in progress. |

**Pharmacies, medicines and orders**

| Method | Path | Notes |
|---|---|---|
| PUT | `/pharmacies/:id` | `{name, area, address?, phone?}` |
| PATCH | `/pharmacies/:id/suspension` | `{suspended}`. Hidden from patients and takes no new orders. |
| PUT | `/medicines/:id` | `{name, genericName, strength, category, requiresPrescription}` |
| DELETE | `/medicines/:id` | `409` once the medicine appears in an order |
| GET | `/orders?status=&search=` | Newest 200. `search` matches the order number, patient or pharmacy. |
| GET | `/orders/:id` | Order object. Prescriptions show only their status, never the file. |
| POST | `/orders/:id/cancel` | `{reason}`. Any unfinished order; counted stock is given back. |

**Content, support and rules**

| Method | Path | Notes |
|---|---|---|
| GET / POST | `/announcements` | `{audience: "all"\|"patients"\|"pharmacies", title, body}` |
| DELETE | `/announcements/:id` | |
| POST | `/videos` | `{titleArabic, titleEnglish, url}`. Web links only. |
| DELETE | `/videos/:id` | |
| GET | `/applications?status=` | Pharmacy applications: `pending`, `approved` or `rejected` |
| PATCH | `/applications/:id` | `{decision: "approved"\|"rejected", note?}`. A rejection needs a `note`. Approving creates the pharmacy and makes the applicant its manager. |
| GET | `/complaints?status=` | `open`, `in_progress` or `closed`, high priority first |
| PATCH | `/complaints/:id` | `{status?, priority?: "low"\|"normal"\|"high", reply?}` |
| GET | `/audit-log?filter=` | `all`, `accounts`, `pharmacies` or `deletions` (newest 300) |
| PUT | `/settings` | Any of `acceptApplications, deliveryEnabled, donationsOpen, maintenanceMode` (true/false). Maintenance mode refuses new orders. |

### Platform content, complaints and applications

| Method | Path | Who | Notes |
|---|---|---|---|
| GET | `/platform` | public | The four rules above |
| GET | `/videos` | public | Guidance videos |
| GET | `/products?search=&category=&pharmacyId=` | public | Available products with their pharmacy |
| GET | `/announcements` | any user | The latest ones meant for this account |
| GET / POST | `/complaints` | patient | `{subject, body, orderId?}`. At most 10 open at a time. |
| GET / POST | `/pharmacy-applications` | patient | `{pharmacyName, area, address, phone, licenseNumber}`. One pending application at a time. |

### Reports

Pharmacy admins use `/pharmacy-admin/reports/...` (their pharmacy only). Platform admins use `/platform-admin/reports/...` (everything).

| Path | Returns |
|---|---|
| `/summary` | Orders by status and total, `revenue` (completed orders only) split into `itemsRevenue` and `deliveryFees`, `averageOrderValue`, `cancellationRate`, completed orders by pickup/delivery, ratings, prescriptions reviewed. The platform version adds a `platform` section: users, pharmacies, catalog size, donations. |
| `/sales-by-day` | One row per day: `{date, orders, completed, revenue}`. Days without orders are zeros. |
| `/top-medicines?limit=10` | Best sellers among completed orders: `{medicineId, name, strength, units, revenue, orders}` |
| `/top-pharmacies?limit=10` | Platform only. Every pharmacy by revenue, with `completedOrders`, `averageRating`, `ratingCount`. |

All take `?from=2026-01-01&to=2026-01-31` (default: the last 30 days, at most 366 days). The three list reports also take `?format=csv` to download a spreadsheet file (opens correctly in Excel, including Arabic). Orders are counted on the day they were placed.

## Configuration

Set these in `backend/.env` (see `.env.example`).

| Variable | Default | Meaning |
|---|---|---|
| `PORT` | `3000` | Port the API listens on |
| `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` | `localhost`, `3306`, `root`, empty, `shifa` | MySQL connection |
| `JWT_SECRET` | required | Signs login tokens. At least 16 characters; `change-me` is refused. |
| `CORS_ORIGINS` | empty (any website) | Comma separated websites allowed to call the API from a browser. Set this in production. |
| `TRUST_PROXY` | empty | Number of reverse proxies in front of the server (usually `1` in production) |
| `GOOGLE_CLIENT_IDS` | empty | Google OAuth client ids, comma separated. Empty switches Google sign-in off. |
| `FACEBOOK_APP_ID`, `FACEBOOK_APP_SECRET` | empty | Facebook app credentials. Both are needed; empty switches Facebook sign-in off. |
| `OPENFDA_API_KEY` | empty | Optional free key from <https://open.fda.gov/apis/authentication/> for a higher daily limit |
| `GEMINI_API_KEY` | empty | Free-to-start key for the health assistant from <https://aistudio.google.com/apikey>. Never commit it. |
| `GEMINI_MODEL` | `gemini-3.5-flash-lite` | The Gemini model. `npm run ai-models` lists the ones your key can use. |
| `GEMINI_THINKING` | empty | Optional `minimal`, `low`, `medium` or `high`; not every model accepts every level |
| `ANTHROPIC_API_KEY` | empty | Key for the health assistant (<https://console.anthropic.com/>). Empty means demo replies. Never commit it. |
| `AI_MODEL` | `claude-opus-5-5` | The model. `claude-sonnet-5-5` and `claude-haiku-5-5` cost less. |
| `AI_EFFORT` | `low` | How much the model thinks: `low` to `max` |
| `AI_DAILY_LIMIT` | `40` | Assistant messages per person per day |
| `AI_ALLOW_DOSES` | `false` | `true` lets the assistant mention usual dose ranges |
| `AI_PROVIDER` | empty | `gemini`, `claude` or `demo`. Empty: Gemini if its key is set, else Claude, else demo. `demo` forces demo replies even with a key (the test runner sets it). |
| `AWEENRAYEH_API_KEY` | empty | Partner key for the checkpoints page from the Aween Rayeh team. Server-side only; never commit it or put it in the app. |
| `AWEENRAYEH_BASE_URL` | `https://db.aweenrayeh.com` | Only for testing against another address |
| `PALESTINE_DATA_BASE_URL` | `https://live-api.zaidlab.xyz` | Only for tests (the test runner points it at a closed port) |
| `AUTH_RATE_LIMIT_MAX`, `AUTH_EMAIL_RATE_LIMIT_MAX` | `20`, `10` | Login/register attempts per 15 minutes, per device and per account |

## Security

- Passwords are stored as bcrypt hashes. A missing account takes as long to reject as a wrong password.
- Login and register are rate limited, and the assistant is limited to 30 requests a minute per user.
- The role is read from the database on every request, so removing an admin or deleting an account takes effect at once.
- Standard security headers are sent (`helmet`).
- Uploaded files get random names, are checked by type and size, and can only be downloaded by the people allowed to see them.
- Spreadsheet (CSV) exports neutralise cells that start with `=`, `+`, `-` or `@`.
- A user can only see their own orders, reminders and donations. Another user's data answers `404`.
- Counted data such as prices is read on the server. The app cannot set the price of an order.

## Tests

The end-to-end suites in `backend/tests/` call the real API against the real database, the way the app does.

```bash
npm test                      # run every suite
npm test -- orders reports    # only suites whose file name contains one of these words
npm test -- --verbose         # also list every passing check
```

`npm test` starts its own temporary server on port 3300 (you do not need to run `npm run dev`), runs the suites one after another, prints one line per suite and stops the server. It needs MySQL running and `backend/.env` filled in. The assistant suite needs no internet: it talks to a fake openFDA server it starts itself.

| Suite | What it checks |
|---|---|
| `orders.e2e.js` | Orders for pickup and delivery, prices fixed at order time, status flow, prescriptions (upload, review, access rules), pharmacy profile, opening hours, delivery zones and fees |
| `reminders.e2e.js` | Medication reminders, dose logging, patient alerts, stock and expiry tracking, pharmacy alerts, stock taken and returned by orders |
| `donations-ratings.e2e.js` | Donations with photos and the review queue, ratings and averages, moderation |
| `administration.e2e.js` | Applications, account and pharmacy suspension and deletion, order cancelling, announcements, videos, complaints, products, services, the activity log and platform rules |
| `rewards.e2e.js` | Reward points (orders and donations, never twice), `pharmacyId` in offers, the platform admin's pharmacy list |
| `reports.e2e.js` | Pharmacy and platform reports against hand-computed totals, date ranges, CSV export, access rules |
| `assistant.e2e.js` | The OpenFDA assistant: label lookup, Arabic and English questions, missing topics, errors and timeouts, caching, rate limit |
| `hardening.e2e.js` | Security headers, login rate limits, roles applied at once, weak `JWT_SECRET` refused, CORS list |

**Warning:** the tests use the database named in `.env` and create temporary users, pharmacies and medicines (emails ending in `@test.local`, names starting with `E2E`). They delete all of it when they finish, but never run them against a database with real users.
