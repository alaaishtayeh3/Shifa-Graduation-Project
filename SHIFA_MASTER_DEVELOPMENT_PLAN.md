# Shifa — Master Development Plan

**Purpose:** a code-grounded reference for continuing the Shifa Graduation Project. This document records the current implementation, gaps against the intended four-role marketplace, dependency boundaries, and an incremental delivery plan.

**Audit boundary:** findings below are based on repository source, route/model structure, and the working tree visible during preparation. The current working tree contains user changes, including a draft unified cart review screen. Those changes were preserved. No application, test, backend, database, migration, or seed files were changed for this document. Tests and analysis commands were not run as part of this documentation-only task.

## 1. Executive Summary

Shifa is a bilingual Flutter application backed by an Express/MySQL API. Patient, pharmacy-admin, and platform-admin experiences exist. Authentication returns the backend profile and role; Flutter uses that role for navigation, while backend middleware reloads the role from the database and enforces permissions. Pharmacy-admin requests are scoped to the pharmacy assigned to that account.

The current order model and `POST /orders` support one pharmacy per order. The cart is a client-side in-memory singleton. The current working tree includes a unified, read-only cart review draft that groups cart items across pharmacies, offers one global fulfillment choice, and can load saved addresses and pharmacy delivery profiles. It explicitly cannot create a true parent order, coordinate suborders, verify delivery coverage for every pharmacy, calculate a trustworthy combined fee, or assign a courier. The existing per-pharmacy checkout remains the real submission path.

There is no Delivery Personnel role, dashboard, delivery API, assignment model, or delivery persistence. The database role enum contains only `patient`, `pharmacy_admin`, and `platform_admin`. There is also no pharmacy-to-pharmacy availability inquiry workflow. These capabilities require backend/security/data-contract work before a production Flutter workflow can claim them.

## 2. Status Legend and Evidence Rules

- **Implemented** — source and API behavior show a functioning persisted flow, subject to normal integration/environment testing.
- **Partially Implemented** — a real flow exists but has important functional or workflow gaps.
- **UI Only / Mock Data** — presentation or sample state exists without the required persisted business operation.
- **Not Implemented** — no supporting implementation was found in the inspected app/backend/schema.

“Implemented” does not mean that a feature was re-tested during this documentation task. Prototype, preview, and sample screens must retain their mock/draft labels and must not be represented as live transactions.

## 3. Repository Structure and Important Files

| Path | Responsibility |
| --- | --- |
| `shifa_app/lib/app/` | Flutter route names and role/session-aware routing. |
| `shifa_app/lib/models/` | API-facing models for roles, users, medicines, cart lines, orders, addresses, pharmacy profiles, reminders, donations, and admin data. |
| `shifa_app/lib/screens/patient/` | Patient account, catalogue, pharmacy, cart/checkout, orders, reminders, assistant, rewards, notifications, and donation screens. |
| `shifa_app/lib/screens/pharmacy_admin/` | Pharmacy dashboard, order processing, stock, and pharmacy profile screens. |
| `shifa_app/lib/screens/platform_admin/` | Platform overview, users, pharmacies, reports, donations, and ratings administration. |
| `shifa_app/lib/services/` | API clients, session management, patient/admin API wrappers, cart store, and social sign-in. |
| `shifa_app/lib/widgets/` | Shared navigation shells, async states, auth branding, common/admin widgets, and theme tokens. |
| `shifa_app/lib/l10n/` | Locale state and translation helpers for Arabic/English and directionality. |
| `shifa_app/test/` | Flutter widget, model/interaction, and service tests (26 `*_test.dart` files were present). |
| `backend/src/routes/` | Express route handlers for auth, profiles, medicines, pharmacies, orders, pharmacy/platform admin, reminders, donations, and related features. |
| `backend/src/middleware/` | Authentication and role/permission enforcement. |
| `backend/src/services/` | Business logic such as order and reporting operations. |
| `backend/src/db/` | MySQL access and database helpers. |
| `backend/sql/` | Database schema and SQL setup assets (confirm exact scripts before any future schema work). |
| `backend/test/` | API/end-to-end test suites. |
| `docs/` | Supporting design and implementation notes; verify these against source before treating older plans as current. |
| `design/` | Static HTML design references; these are not live Flutter screens or API integrations. |
| `README.md`, `PROJECT_NOTES.md` | Project overview and historical notes. Some notes describe earlier plans/states and should not override executable code. |

Flutter dependencies and platform folders are in `shifa_app/pubspec.yaml` and `shifa_app/{android,ios,linux,macos,web,windows}/`. The app includes Arabic/English directionality, Cairo font assets, responsive shells, secure session storage, HTTP, and Google/Facebook sign-in packages. The backend uses Node.js/Express, MySQL (`mysql2`), JWT, bcrypt, and related middleware.

## 4. Roles and Access Boundaries

| Role | Current implementation | Intended responsibility |
| --- | --- | --- |
| Patient (`patient`) | Implemented | Search medicines and pharmacies, manage account/addresses, create and track own orders, reminders, donations, ratings, and related patient tools. |
| Pharmacy Admin (`pharmacy_admin`) | Implemented, scoped to assigned pharmacy | Manage that pharmacy's profile, delivery zones, inventory, and only its orders. The backend rejects accounts without exactly one valid pharmacy assignment where that is required. |
| Delivery Personnel | Not implemented | See assigned main-order delivery batches, collect only ready suborders, confirm each handoff, follow a route, and confirm delivery. Requires a new server-authoritative role and assignment workflow. |
| Platform Admin (`platform_admin`) | Partially implemented relative to the product goal | Manage users, pharmacy assignments, platform reports, donations, and review moderation. There is no live order operations console, delivery control, complaints workflow, or audit trail evident in the current implementation. |

Flutter route guards are a user-experience boundary, not authorization. Backend middleware checks the token and current database role for protected requests. Future delivery permissions must be enforced in the backend for every delivery read/write; hiding a screen in Flutter is insufficient.

## 5. Authentication and Shared Application Behavior

- The current working tree routes to a unified login screen. Email/password and supported social-provider flows use the existing auth service; the server returns a profile including its actual role. Registration and social-created accounts are patient accounts. Staff roles/assignments are managed through authorized admin paths.
- `AuthSession` persists/restores credentials and profile state, refreshes the current user through the auth API, and supports logout/session expiry handling. The exact storage implementation is in `shifa_app/lib/services/auth_session.dart` and `api_client.dart`.
- Role-aware app routing lives in `shifa_app/lib/app/app_router.dart`, route constants in `app_routes.dart`, and role/profile models in `account_role.dart` and `user_profile.dart`.
- Backend authentication/authorization is in `backend/src/routes/auth.js` and auth middleware under `backend/src/middleware/`. Protected requests resolve the user and current database role. Pharmacy-specific handlers scope data using the assigned pharmacy.
- Shared UI includes `PatientShell`, admin navigation/scaffold widgets, async loading/empty/error states, reusable form/card components, and shared theme tokens. Keep new screens inside these patterns rather than building parallel navigation or auth systems.
- Arabic/English locale and RTL/LTR behavior are provided through `shifa_app/lib/l10n/app_locale.dart` and shared localization extensions. New strings and layouts must follow these conventions.

## 6. Patient Experience Inventory

Key screen files are under `shifa_app/lib/screens/patient/`; API wrappers are primarily in `shifa_app/lib/services/patient_api.dart`.

| Capability / screens | Current status | Evidence and limits |
| --- | --- | --- |
| Welcome, login, registration | Implemented | `welcome_screen.dart`, `login_screen.dart`, `register_screen.dart`; patient self-registration, backend role-based routing, supported social sign-in. Password recovery is not a complete server-backed email recovery flow. |
| Home, medicine search/list/detail | Implemented | `home_screen.dart`, `medicines_screen.dart`, `medicine_detail_screen.dart`; catalogue and pharmacy offers come from API. Search/filter completeness depends on exposed API fields. |
| Medicine comparison | Implemented | `medicine_comparison_screen.dart`, `cart_comparison_screen.dart`; offer/catalogue-backed comparisons. |
| Pharmacy directory and storefront | Implemented | `pharmacy_directory_screen.dart`, `pharmacy_detail_screen.dart`; live pharmacy profile, stock/offers, hours, delivery zone/profile, and ratings where API returns them. |
| Unified cart storage | Partially Implemented | `services/cart_store.dart` is an in-memory singleton; cart lines capture prices and use pharmacy ID identity when present. Cart is not persisted across process restart. Preview lines without IDs must remain isolated from real pharmacy identity. |
| Cart screen | Implemented for client-side cart operations | `cart_screen.dart`; grouped lines, quantity/removal, pharmacy subtotals and total. No server reservation is created by editing the cart. |
| Unified cart review | UI Only / Mock Data (draft review) | Current working tree adds `cart_review_screen.dart`. It reviews groups, one global pickup/delivery choice, addresses, and known subtotals. It does not submit a main order, clear the cart, book a delivery, or establish combined coverage/fees. Preserve explicit draft wording. |
| Existing per-pharmacy checkout | Implemented for one pharmacy per order | `checkout_screen.dart`; real API accepts one `pharmacyId`, fulfillment, items, address/area, and notes. Server validates price/stock/zone. It is not a multi-pharmacy parent order. |
| Orders/list/detail/status | Partially Implemented | `orders_screen.dart`, `order_detail_screen.dart`; real per-pharmacy orders and server status. `out_for_delivery` is a status, not proof of courier assignment or live tracking. |
| Saved addresses | Implemented | `addresses_screen.dart`, `user_address.dart`, `AddressesApi`; persisted address CRUD and selection in supported flows. |
| Profile, password, preferences | Implemented | Account/personal info/change password/preferences screens and profile APIs. |
| Reminders and dose logging | Implemented | `reminders_screen.dart`, `reminder_form_screen.dart`; reminder CRUD/today/log APIs. Device-local scheduled notifications should not be claimed unless separately verified. |
| Notifications | Partially Implemented | `notifications_screen.dart` and `/alerts` derive/read alert data; preference endpoints exist. No general durable push/inbox delivery system was found. |
| Assistant | Partially Implemented | `assistant_screen.dart`; topic/medicine/search/ask API and cited medicine information. It is not a diagnosis service. |
| Rewards | Implemented for summary | `rewards_screen.dart`; rewards summary API exists. Redemption/payment behavior is not established by the inspected flow. |
| Donations | Partially Implemented | `donation_screen.dart`; create/list/photo/delete flows and admin review exist. Donation matching/distribution is outside the verified flow. |
| Family medication organizer | UI Only / Mock Data | `family_medication_organizer_screen.dart`; sample/local presentation, with no family-member backend model/API found. |
| Cart preview/demo | UI Only / Mock Data | `cart_preview_screen.dart`; preview/demo cart must not be confused with real offer identity or order submission. |

### Patient prescription, ratings, and complaints screens

| Screen / workflow | Purpose and main information | Available actions | Role / permission | Current status | Frontend-only vs backend dependency | Module dependencies |
| --- | --- | --- | --- | --- | --- | --- |
| Prescription list | A patient-facing list of all prescriptions across orders, with file name, pharmacy/order, upload date, review status, and review note. | Open/download a file; open related order. | Authenticated patient; only own records. | **Not Implemented as a dedicated screen/list.** Existing prescriptions are shown inside each related order detail; no patient `GET /prescriptions` list API exists. | A list view can be prototyped, but a complete cross-order list requires a patient-owned list API. | Auth/session, orders, prescription model and secure file access. |
| Prescription details | Show a prescription's file/preview and current review decision/note with the related order context. | View/download; navigate to order. | Patient can access own prescription only. | **Partially Implemented.** `order_detail_screen.dart` shows prescription name/status/note and provides image viewing; `GET /prescriptions/:id/file` is owner-restricted. There is no independent details route. | Existing order detail is real; standalone details/navigation is frontend work only if it consumes current order payload/file API. | Patient order detail, prescription download endpoint, file viewer. |
| Prescription upload and status tracking | Upload a JPG/PNG/PDF to an order that requires a prescription and see pending/approved/rejected state and pharmacy note. | Select/replace file, upload, view status/note and order state. | Authenticated order owner uploads; assigned pharmacy admin reviews; platform admin can download as permitted by API. | **Implemented within order details, not as a standalone prescription area.** `OrdersApi.uploadPrescription` posts to `/orders/:id/prescription`; order detail renders returned prescription states. The file endpoint enforces role/ownership. | Upload/status are backend-dependent and exist for per-pharmacy orders. A general prescription vault/list remains API-dependent. | Orders, file picker, prescriptions, pharmacy review, auth/ownership checks. |
| Pharmacy reviews and ratings | Browse pharmacy reviews and average/count; rate an eligible completed purchase. | Browse/paginate reviews; submit/edit/delete own order rating. | Public pharmacy reviews; patient may rate only own eligible order under server rules. | **Implemented.** Pharmacy detail loads `/pharmacies/:id/ratings`; order detail supports rating actions through `/orders/:id/rating`; platform admin can remove ratings. | Existing display and mutations use APIs; no new backend needed for this verified scope. | Pharmacy detail, completed order, ratings APIs, platform moderation. |
| Complaints submission | Submit a complaint linked to an order/pharmacy with category, description, and optional evidence. | Create, attach relevant order, see confirmation. | Authenticated patient may create own complaint; staff visibility must be scoped. | **Not Implemented.** No complaints screen, model, route, or schema entity was found. | Backend-dependent for durable submission and case ID; a frontend prototype must be labeled and cannot claim a case was filed. | Auth, orders/pharmacies, support policy, complaint API and persistence. |
| Complaint status tracking | List own complaint cases with status, responses, and update history. | View details, respond or add evidence if policy permits. | Patient sees own cases only. | **Not Implemented.** | Requires complaint API/data model and defined status/response policy. | Complaints, notifications, support/admin workflow. |

The patient account currently has a “My prescriptions” entry/help text, but that entry does not establish a prescription list route: the functional upload/review UI is tied to an order's detail screen. This distinction should remain explicit in acceptance criteria.

## 7. Pharmacy Admin Experience Inventory

Main files: `shifa_app/lib/screens/pharmacy_admin/dashboard_screen.dart`, `pharmacy_order_screen.dart`, `pharmacy_stock_tab.dart`, and `pharmacy_profile_tab.dart`; service wrapper in `services/admin_api.dart`; backend routes under `backend/src/routes/pharmacyAdmin.js`, `pharmacyOrders.js`, and related modules.

| Capability | Current status | Notes |
| --- | --- | --- |
| Dashboard summary, alerts, reporting | Implemented | Pharmacy-scoped summary/report APIs and stock/order alerts. |
| Order list and detail | Implemented | Server filters to the authenticated admin's assigned pharmacy; cross-pharmacy order lookup should remain denied. |
| Accept/reject/prepare/ready transitions | Partially Implemented | Pharmacy role advances order status, including `ready` for pickup or `out_for_delivery` for delivery. The latter currently does not hand an order to a courier. Prescription review constraints remain server-side. |
| Inventory and price/availability | Implemented | Pharmacy stock tab and API support per-pharmacy inventory updates; order creation revalidates live stock/price. |
| Pharmacy profile, hours, delivery zones | Implemented | Profile and zone settings are available; this is the source to consult for per-pharmacy coverage, but does not establish one shared multi-pharmacy delivery promise. |
| Reviews and donations review | Partially Implemented | Rating moderation and donation review exist. Donation review appears available to admin roles and is not a courier/delivery feature. |
| Pharmacy-to-pharmacy medicine availability inquiry | Not Implemented | No inquiry model/API/UI was found. |
| Suborder isolation under a main order | Not Implemented | Current order is already a single-pharmacy order; there is no parent/suborder relation. |

### Pharmacy Admin screen-level coverage

| Screen / workflow | Purpose and main information | Available actions | Role / permission | Current status | Frontend-only vs backend dependency | Module dependencies |
| --- | --- | --- | --- | --- | --- | --- |
| Pharmacy order list | Show orders belonging to the manager's assigned pharmacy with status, customer, item count, and pending-prescription count. | Filter by status; open an order. | `pharmacy_admin` with exactly the assigned pharmacy; server scopes query by pharmacy. | **Implemented** in dashboard/order tabs via pharmacy order APIs. | Live API-backed. | Pharmacy assignment, order API, alerts. |
| Pharmacy order detail and preparation | Display customer/order items, fulfillment/address, totals, prescription state and next permitted transition. | Accept/reject, begin preparation, mark pickup ready or delivery out-for-delivery; review prescription. | Assigned pharmacy admin only; status transitions validated by backend. | **Implemented for single-pharmacy orders.** `pharmacy_order_screen.dart` renders order details and permitted next actions. `pharmacyOrders.js` validates transitions and updates inventory at confirmation. Delivery status does not assign a courier. | Existing per-pharmacy workflow is backend-dependent and implemented. Main/suborder preparation under a parent order remains blocked on a future contract. | Order list/detail, inventory, prescription review, role/assignment middleware. |
| Prescription review (embedded in order detail) | Inspect prescription file, order context, current status, and prior review note. | Approve; reject with required reason; download/view file. | Only manager of the pharmacy tied to the order; platform admin may download file but does not have the pharmacy decision screen. | **Implemented as an embedded section/dialog, not a dedicated review queue screen.** Pharmacy dashboard exposes count of prescriptions to review; order detail performs the decision. Approval releases an awaiting order to pending. | Decision/file access are server-backed. A dedicated queue/list view can be added in Flutter using current order APIs only if the list returns enough information; otherwise add a scoped queue API. | Pharmacy orders, prescriptions, secure file endpoint, status transitions. |
| Pharmacy notifications/inbox | Durable event feed for order, prescription, stock, and account notifications with read/unread state. | Open linked order, mark read, filter/archive. | Assigned pharmacy manager sees only own pharmacy/account events. | **Not Implemented as a notifications screen.** Dashboard alert counts/stock/order alerts exist, but are not an inbox or read-state history. | A static UI can be prototyped; durable inbox/read state requires notification API and storage. | Alerts, orders, prescriptions, notification preferences/delivery. |
| Pharmacy account and settings | Manage manager account/profile, security, notification preferences, and operational settings. | Edit allowed account fields, change password, set preferences, logout. | Authenticated pharmacy admin; pharmacy operational fields scoped to assigned pharmacy. | **Partially Implemented.** Pharmacy operational profile/hours/delivery zones are editable in `pharmacy_profile_tab.dart`; no dedicated manager account/settings screen was found. General account/password/preferences screens are patient-facing and must not be assumed to be wired for this role. | Operational settings use existing APIs. A role-aware account screen may be frontend work for supported endpoints; unsupported account/preferences fields need API work. | Auth/session, pharmacy profile, profile/password/preferences APIs, admin shell. |
| Pharmacy profile, hours, delivery zones | Configure pharmacy public and fulfillment information. | Edit profile, hours, delivery toggle, zones/fees. | Assigned pharmacy admin only; enforced by backend scope. | **Implemented.** | Live APIs. | Pharmacy profile and delivery-zone APIs. |

No separate pharmacy prescription queue, notification inbox, or account/settings route was found in the app router. Do not describe dashboard alert badges as notifications with history.

## 8. Platform Admin Experience Inventory

Main files: `shifa_app/lib/screens/platform_admin/overview_screen.dart`, `dashboard_home.dart`, supporting admin widgets/models and `PlatformAdminApi` in `services/admin_api.dart`. Backend modules include platform admin, reports, and donation review routes.

| Capability | Current status | Notes |
| --- | --- | --- |
| Overview statistics | Implemented | Uses live admin summary APIs. |
| Users and role management | Implemented | User listing/role operations are server-protected; adding delivery role requires coordinated server/schema/API changes. |
| Pharmacy creation/assignment/removal | Implemented | Existing pharmacy administration/manager assignment paths. A formal application, verification, approval, suspension, and audit lifecycle is not established by the current schema/workflow. |
| Reports | Implemented | Existing aggregate reporting endpoints. |
| Donations and rating moderation | Implemented | Review queue and rating removal paths exist. |
| Recent activity/order cards | UI Only / Mock Data | `data/platform_dashboard_preview_data.dart` provides preview content; do not treat it as platform-wide live order data. |
| Platform-wide order operations | Not Implemented | No platform order management API/workflow was found. |
| Courier accounts, assignments, route oversight | Not Implemented | No delivery role or assignment data. |
| Complaints/support cases, audit log, verification queue | Not Implemented | Requires defined policy, persisted records, authorized API, and admin UI. |

### Platform Admin screen-level coverage

| Screen / workflow | Purpose and main information | Available actions | Role / permission | Current status | Frontend-only vs backend dependency | Module dependencies |
| --- | --- | --- | --- | --- | --- | --- |
| Complaints management | Review incoming cases, patient/order/pharmacy context, priority, evidence, ownership, and status. | Assign, acknowledge, investigate, respond, resolve/escalate with audit history. | `platform_admin`; sensitive patient data limited to case needs. | **Not Implemented.** No complaint route/model/table or screen exists. | Backend-dependent for case creation, persistence, workflow, and audit; UI follows contract. | Patient complaint submission, orders, pharmacy identity, notifications, audit. |
| Admin notifications | Review platform-level alerts for security, complaints, pharmacy approvals, delivery exceptions, and system events. | Open linked records, acknowledge/mark read, filter. | `platform_admin` only. | **Not Implemented.** Existing platform stats/reports are not an admin notification inbox. | Durable feed requires event generation, API, persistence, and read state. | Admin events, complaints, pharmacy verification, main orders/delivery. |
| Platform settings | Configure supported system-wide operational policies and integrations. | Edit approved settings with validation and audit trail. | `platform_admin` with settings permission. | **Not Implemented.** No settings screen/API was found. | Backend-dependent for persisted configuration, validation, and change audit; UI is downstream. | Platform policy, delivery/provider configuration, auth/permissions, audit. |
| Pharmacy verification and approval | Review pharmacy applications/evidence, status, contacts, location, license metadata, and decision history. | Approve, reject with reason, request changes, suspend/reactivate where policy permits. | `platform_admin`; decisions audited. | **Not Implemented as a verification workflow/screen.** Existing platform admin can create pharmacies and assign/remove managers, but schema/routes do not show application evidence or verification status. | Backend/schema/API dependent before production UI; a mock design must be labeled. | Pharmacy onboarding, user assignment, document storage, audit, notifications. |
| Main-order monitoring | Search/filter parent purchases and inspect overall patient, fulfillment, totals, payment/exception and status timeline. | View, investigate, apply only policy-approved interventions. | `platform_admin`, read/write actions separately permissioned and audited. | **Not Implemented.** No parent order entity/API exists; current overview recent activity can be mock data. | Requires parent-order APIs and audit controls before live screen. | Main orders, suborders, payments, complaints, reports. |
| Suborder monitoring | Inspect each pharmacy suborder, pharmacy ownership, items, prescription decision, preparation/readiness and exceptions. | Filter by pharmacy/status; inspect transition history; escalate according to policy. | `platform_admin` with access to necessary order data. | **Not Implemented.** Existing pharmacy orders are independent single-pharmacy orders, not children of a parent. | Requires parent/suborder data contract and operational APIs. | Main orders, pharmacy scoping, prescriptions, order events. |
| Delivery operations monitoring | See delivery batch, assigned courier, participating ready suborders, pickup confirmations, destination, exceptions, and final delivery timeline. | Assign/reassign/escalate; inspect status. Any override must be audited. | `platform_admin`; sensitive location/contact access restricted and audited. | **Not Implemented.** No delivery role, assignment, batch, or tracking API. | Backend-dependent for assignments/events; route provider integration is a separate dependency. | Delivery personnel, main/suborders, route provider, notifications, audit. |

Current admin tabs are Overview, Users, Pharmacies, Reports, Donations, and Reviews. “Pharmacies” covers create/manager assignment, not a verification/approval workflow. “Overview” must not be treated as a live order-monitoring screen where its cards use preview data.

## 9. Cart, Checkout, and Order Architecture

### Current flow

1. Patient adds an offered medicine to `CartStore`; line identity uses `pharmacyId` when available and safe fallback identity for preview items. Store operations notify listening screens.
2. Cart groups by pharmacy and calculates captured-price line totals, pharmacy subtotals, and overall medicine subtotal. Cart state is in memory; app restart loses it.
3. Existing checkout is selected for one pharmacy. It collects fulfillment choice and, for delivery, an address/area and notes.
4. `OrdersApi.create` sends one request to `POST /orders` containing a single pharmacy ID and its line items. Server validates current stock/price and pharmacy delivery rules and persists that single order transactionally.
5. Pharmacy admin processes only that pharmacy order. Patient can inspect/cancel/rate through supported API flows. There is no cross-pharmacy parent order tying separate order IDs together.

### Current working-tree draft review

`CartReviewScreen` reviews all cart pharmacy groups in one screen and has a global fulfillment selection. It can use saved address APIs and per-pharmacy profiles to show information, but the current backend cannot authoritatively answer shared delivery eligibility or a combined delivery fee. The screen must remain read-only/draft. It must not loop over `OrdersApi.create`, synthesize success, clear the cart, or state that delivery is reserved/assigned.

### Target main-order model (requires future backend contract)

- Patient submits one main order with a single fulfillment method, destination (for delivery), and lines grouped/validated by pharmacy.
- Server creates a parent record and one suborder per participating pharmacy in one defined transaction or an equivalent recoverable/idempotent workflow.
- Each pharmacy sees and can change only its own suborder. Patient sees parent and child statuses, partial readiness/rejection/cancellation, and clear totals.
- A delivery batch references the main order and eligible ready suborders. Courier pickup is confirmed per pharmacy; final delivery is confirmed for the main order.
- Pickup presents distinct pharmacy pickup points/times for the suborders, even though fulfillment mode is global.
- The server—not Flutter—owns final prices, stock, delivery coverage/fees, state transitions, assignments, and authorization.

## 10. Delivery Personnel and Route Planning

**Current status: Not Implemented.** No `delivery_personnel` role, delivery-specific route/screen, assignment table/API, collection confirmation, map SDK, route planner, road-condition feed, or checkpoint feed was found. Pharmacy coordinates and address coordinates/delivery-zone fields exist for other purposes. `out_for_delivery` is an order status and must not be presented as live tracking.

### Delivery Personnel screen-level coverage (all currently absent)

Each screen below is **Not Implemented**. There is no delivery role/router/API/table. These specifications describe future requirements, not existing UI.

| Screen | Purpose and main information | Actions | Role / permission restriction | Status and implementation dependency | Dependencies |
| --- | --- | --- | --- | --- | --- |
| Assigned deliveries list | List only batches assigned to the signed-in courier, with due/priority state, stop count, pickup progress, and destination area. | Open batch; refresh; report an issue/decline only if policy allows. | Delivery Personnel; backend must filter by authenticated courier assignment. | **Not Implemented; backend-dependent** for role, assignment API, and persistence, then Flutter screen. | Delivery role, parent orders, assignment, notifications. |
| Delivery batch details | Explain the main order batch, participating suborders/pharmacies, sequence suggestion, status, and fulfillment notes. | Start/continue batch; open pharmacy stop; report exception. | Assigned courier only; expose minimum necessary patient details. | **Not Implemented; backend contract required.** | Parent/suborders, assignment, route plan, privacy rules. |
| Pharmacy pickup checklist | Show participating pharmacy stops and each suborder's readiness/collection state. | Navigate to stop; view pickup code/instructions where defined. | Assigned courier; show only suborders assigned to batch. | **Not Implemented; backend-dependent.** Must not list an unready suborder as collectable. | Pharmacy readiness, batch, per-stop status. |
| Individual pickup confirmation | Confirm handoff of a specific ready pharmacy suborder, with time and optional proof/exception. | Confirm collected; report unavailable/mismatch; retry after server error. | Assigned courier; server checks ready state and assignment; idempotent transition. | **Not Implemented; backend-dependent.** | Suborder transition API, audit/event record, offline/error policy. |
| Patient delivery details | Provide destination/address and only the contact/instructions needed for this assigned delivery. | View/call/contact only through approved mechanisms; open destination. | Assigned courier during active batch; least-privilege and time-limited access. | **Not Implemented; backend privacy and API policy required.** Existing patient address model is not itself courier authorization. | Address, assignment, consent/privacy policy, route view. |
| Final delivery confirmation | Complete the main batch after required pharmacy pickups and patient handoff. | Confirm delivered; capture approved proof or delivery exception. | Assigned courier; server validates all required pickups and current assignment. | **Not Implemented; backend-dependent.** | Main-order state machine, pickup events, proof/audit policy. |
| Delivery history and status timeline | Show completed/failed/cancelled batches and chronological assignment, pickup, and delivery events. | Filter/open details; view event timestamps and outcomes. | Courier sees own history; platform admin sees broader history under separate permission. | **Not Implemented; requires persisted event history and scoped APIs.** | Delivery batch/events, retention policy, admin oversight. |

No route map screen or route planning implementation exists either. A later route screen is separate from the checklist and must label provider/source and freshness; road/checkpoint-aware guidance remains unverified until a reliable provider is selected.

The target courier workflow requires backend support for account provisioning/role authorization, assignment and unassignment, readiness eligibility, per-suborder pickup confirmation, delivery confirmation, time-stamped event history, and conflict/idempotency rules. Flutter can later provide screens over that contract. A route display can only be called reliable if a chosen map/route provider and trustworthy road/barrier/checkpoint source are approved and available; otherwise show a clearly labeled route suggestion or manual sequence, with freshness/source indicators. Never imply that an unverified route reflects current road closures or checkpoints.

## 11. API Integration and Mock Boundaries

Flutter service entry points include `patient_api.dart`, `admin_api.dart`, `api_client.dart`, and `api_http.dart`. Current endpoint families include:

| API family | Use |
| --- | --- |
| `/auth/*` | Login, registration, provider availability, social sign-in, current-user refresh. |
| `/profile*`, `/profile/addresses*` | Profile/password/preferences and saved-address CRUD. |
| `/medicines*`, `/pharmacies*` | Catalogue, offers, pharmacy profiles, stock views, ratings. |
| `/orders*` | Single-pharmacy order creation/list/detail/cancel and supported ratings/prescription operations. |
| `/reminders*`, `/alerts*` | Reminder/dose-log operations and alerts. |
| `/assistant*`, `/rewards*`, `/donations*` | Patient tools. |
| `/pharmacy-admin/*`, `/pharmacy-orders*` | Assigned pharmacy profile, hours/zones, inventory, orders, alerts, reports. |
| `/platform-admin/*`, `/reports*`, `/donation-review*` | Platform management and aggregate/report/review operations. |

No main-order/suborder API, delivery assignment/pickup/drop-off API, pharmacy inquiry API, complaint API, or route/road/checkpoint API was found. The preview data and family organizer are mock/local UI. The draft cart review is not a live order API. Validate endpoint names against backend route mounting before future integrations; the table gives route families, not a promise that every action uses the same HTTP verb.

## 12. Feature Matrix Against the Desired Product

| Feature | Status | Current implementation / gap |
| --- | --- | --- |
| Patient account, medicine search, pharmacy offers | Implemented | Live existing auth/catalogue APIs. |
| Pharmacy manager limited to one assigned pharmacy | Implemented | Backend assignment resolution and scoped queries. |
| Platform admin user/pharmacy/report management | Partially Implemented | Core APIs/UI exist; operational oversight and workflow gaps listed above. |
| Delivery Personnel account and role | Not Implemented | Role enum, middleware policy, APIs, and UI absent. |
| One patient cart with multiple pharmacies | Partially Implemented | Client-side cart supports multiple pharmacy identities; no persistence/server cart. |
| Pharmacy grouping/subtotals/overall subtotal | Implemented | Client-side from cart's captured prices; server validates at submission. |
| One global pickup/delivery selection in review | UI Only / Mock Data | Draft review selection is global; does not create a backend order. Existing checkout is per pharmacy. |
| Saved address selection | Implemented | Address API; review can reuse it. |
| Verify delivery coverage for every pharmacy | Partially Implemented | Individual profile/zones can be inspected; no authoritative combined eligibility API/atomic recheck. Unknown must remain unknown. |
| Combined delivery fee | Not Implemented | No backend contract for combined fee. Do not add estimated sums and represent as confirmed. |
| Main order and pharmacy suborders | Not Implemented | Current API persists one pharmacy order at a time. |
| Each pharmacy independently prepares its suborder | Not Implemented for parent/suborder | Existing pharmacy order processing is real but has no parent order membership. |
| Patient view of parent and each suborder status | Not Implemented | Existing patient can view independent order records. |
| Courier sees only assigned ready suborders | Not Implemented | No courier identity/assignment/API. |
| Per-pharmacy courier pickup confirmation | Not Implemented | No event/action endpoint. |
| Combined delivery confirmation | Not Implemented | No courier delivery workflow. |
| Route across pharmacies and patient destination | Not Implemented | No route integration. |
| Road/checkpoint-aware route recommendation | Not Implemented | No trusted data provider or freshness model. |
| Pickup from every participating pharmacy | Partially Implemented | Single-pharmacy pickup exists; unified multi-pharmacy pickup is only represented in draft UI. |
| Patient prescription upload and status in order detail | Implemented | Per-order upload and prescription status/review note are real; not a separate prescription vault. |
| Patient prescription list and standalone details | Not Implemented | Account entry/help text does not have a list route or patient list API; current detail is embedded in order details. |
| Patient pharmacy reviews and ratings | Implemented | Public pharmacy ratings/review list and eligible order rating flow use API; platform moderation exists. |
| Patient complaints submission and status tracking | Not Implemented | No complaint UI, API, or persisted case model. |
| Pharmacy prescription decision in order detail | Implemented | Assigned pharmacy manager can view/download and approve/reject with reason; no dedicated queue screen. |
| Pharmacy prescription review queue screen | Partially Implemented | Dashboard shows a pending count; actual review is embedded in order detail. Dedicated queue is absent. |
| Pharmacy notifications inbox | Not Implemented | Dashboard alert summaries exist; no inbox/read-state workflow. |
| Pharmacy account/settings screen | Partially Implemented | Operational pharmacy profile settings exist; no dedicated role-aware manager account/settings screen. |
| Platform complaints management | Not Implemented | No case-management model/API or admin screen. |
| Platform admin notifications | Not Implemented | Reports/statistics are not a durable event inbox. |
| Platform settings | Not Implemented | No persisted admin settings UI/API. |
| Pharmacy verification/approval screens | Not Implemented | Create/assign pharmacy exists, but application/evidence/status/approval workflow does not. |
| Platform main-order/suborder monitoring | Not Implemented | No parent/suborder entity or platform order API. |
| Platform delivery operations monitoring | Not Implemented | No courier assignment/batch/events APIs or screens. |
| Courier assigned list, batch detail, pickup checklist/confirmation | Not Implemented | No courier role, assignment, or pickup transition. |
| Courier patient delivery details and final confirmation | Not Implemented | Address model exists, but no courier-scoped authorization or delivery completion workflow. |
| Courier delivery history/status timeline | Not Implemented | No persisted delivery event history or courier API. |
| Pharmacy availability inquiries | Not Implemented | No workflow/API/data model. |
| Complaint/support workflow | Not Implemented | No case-management API/model/UI. |
| Mock dashboard/demo isolation | Partially Implemented | Preview sources are identifiable; preserve labeling and avoid mixing sample IDs/actions with live APIs. |

## 13. Recommended Incremental Roadmap

Sequence work so that a Flutter screen never claims an operation the server cannot enforce. Each phase should define acceptance criteria, localize all new text, and run focused plus regression tests before marking complete.

### Phase 0 — Baseline and current-worktree reconciliation

- Record existing Git changes before implementation; do not reset, stash, stage, or discard them.
- Review current uncommitted cart identity and review-screen changes and their focused tests. Fix only agreed defects in a separate implementation task.
- Validate Flutter/backend setup and test commands in the developer environment; do not assume previous historical test output is current.
- **Likely files:** current cart, review, checkout/router, associated tests only if this phase is separately authorized.
- **Acceptance:** baseline status and failures are documented; mock/draft/live flows are distinguished.

### Phase 1 — Complete and harden the cart as a client-side feature

- Confirm pharmacy-ID identity, safe no-ID preview isolation, quantity/line removal, captured-price display, group totals, empty state, and lifecycle behavior.
- Decide whether to persist cart locally; if approved, version the local format and clear/partition it on logout/account switch. Local persistence is not a server reservation.
- **Likely files:** `models/cart_item.dart`, `services/cart_store.dart`, `screens/patient/cart_screen.dart`, `screens/patient/cart_review_screen.dart`, cart tests.
- **Acceptance:** duplicate pharmacy names cannot merge distinct IDs; preview items cannot merge with real pharmacies; no cart operation changes server inventory.

### Phase 2 — Stabilize the unified review prototype

- Keep the draft route separate from real per-pharmacy checkout. Make global fulfillment state visibly global and preserve cart on back navigation.
- Load addresses with explicit loading/error/empty states. For delivery, display per-pharmacy coverage evidence and label incomplete/unknown results; do not show a combined fee unless server data establishes it.
- Label the action as review/draft only; no order submission, reservation, courier assignment, or cart clearing.
- **Likely files:** `screens/patient/cart_review_screen.dart`, `app/app_router.dart`, `app/app_routes.dart`, `patient_api.dart` only if reusing existing APIs needs a wrapper, related tests.
- **Acceptance:** multi-pharmacy totals reconcile; address selection works; unknown coverage remains explicit; mock/demo branch makes no network order request; the legacy checkout test still passes.

### Phase 3 — Approve the order and delivery business contract (backend prerequisite)

- Define parent/suborder IDs and lifecycle; global fulfillment semantics; partial rejection/cancellation; prescription review across suborders; stock/price revalidation; delivery fee ownership; payment model; pickup details; and idempotency/retry behavior.
- Define atomicity and recovery when one pharmacy cannot accept a line after other suborders have been created.
- Define API response fields for parent totals, suborder status, per-pharmacy coverage, fee breakdown, and status history.
- **Flutter work:** none beyond wireframes/contracts until backend contract is agreed. This phase necessarily requires backend/database design and is outside a Flutter-only implementation authorization.
- **Acceptance:** reviewed API/schema contract and state transition diagram; no implicit multi-call emulation from Flutter.

### Phase 4 — Backend parent order and suborders (required before real unified submit)

- Implement secure create/read/cancel/status APIs and persistent parent/child relations, transaction/recovery rules, server pricing/stock checks, address/coverage/fees, and audit events.
- Enforce pharmacy scoping at the suborder level and patient ownership at the parent level.
- **Flutter follow-up files:** `models/order.dart` or new order models, `services/patient_api.dart`, `checkout_screen.dart` or a dedicated unified submit screen, patient order list/detail, pharmacy order screens; tests.
- **Acceptance:** API tests prove one submission returns one parent with independent children; retries do not duplicate orders; cross-patient/pharmacy access is denied.

### Phase 5 — Unified patient order placement and tracking

- Replace draft action with real submission only after Phase 4 contract ships. Preserve legacy per-pharmacy flow until migration compatibility is decided.
- Show parent totals and each suborder's pharmacy, pickup/delivery details, prescription state, and status; represent partial readiness/rejection honestly.
- Add a parent-order detail/timeline and make existing prescription upload/review states discoverable from the relevant suborder. A standalone “My prescriptions” list/details view is a separate patient UI/API decision; do not imply the existing order-embedded view is that list.
- Keep pharmacy review browsing and completed-order ratings on their current live API paths. Complaints submission/status screens are not part of current order APIs and require a complaint case contract before a live UI.
- **Likely files:** patient order/checkout screens, order/address models, patient API wrapper, localization, widget/service tests.
- **Acceptance:** successful submit maps to one parent ID; failures preserve cart and explain retry safety; status refresh is authoritative; no false courier claims.

### Phase 6 — Delivery role and secure assignment workflow (backend prerequisite)

- Add approved delivery identity/provisioning, role-based middleware, assignment/claim model, ready-only eligibility, per-pharmacy pickup confirmations, delivery completion, timestamps, and auditability.
- Define whether couriers can see patient phone/address and the minimum required disclosure/time window.
- **Flutter follow-up files:** new delivery models/API wrappers, delivery route/dashboard/screens, role router/navigation, localization, tests.
- **Acceptance:** courier can access only assigned batches; cannot collect unready suborders; duplicate/invalid transitions are rejected server-side; role cannot be self-assigned by client.

### Phase 7 — Courier workflow UI

- Build the explicitly scoped screens: assigned deliveries list; delivery batch detail; pharmacy pickup checklist; individual pickup confirmation; patient delivery details; final delivery confirmation; and delivery history/status timeline.
- Each action must invoke a server-authorized transition for the assigned courier. Show only assigned batches and minimum necessary destination/contact data. Patient delivery details depend on address authorization/privacy policy; final confirmation depends on server proof/exception rules.
- Provide offline/network error behavior without pretending an unacknowledged action succeeded.
- **Likely files:** new `screens/delivery/` and delivery service/model files, role route/navigation, shared async widgets, tests.
- **Acceptance:** state comes from server; pickup progress updates per suborder; no route/location claims without source data.

### Phase 8 — Route and road-condition integration

- Select provider and verify licensing, offline needs, geographic coverage, road closure/checkpoint reliability, cost, privacy, and refresh interval.
- Start with an explicitly advisory ordered stop list if real-time signals are unreliable. Expose source and last-updated time; allow manual reordering if approved.
- **Likely Flutter files:** delivery route view/map widget and provider adapter; backend proxy/cache may be needed for credentials and trust.
- **Acceptance:** stale/missing road data is visible; routing never blocks safe manual completion; map output is not described as checkpoint monitoring unless supported.

### Phase 9 — Pharmacy-to-pharmacy availability inquiry

- Define a structured inquiry (medicine/strength/form, requested quantity, requesting pharmacy, response/expiry), visibility, response SLA, and whether it reserves stock (recommended default: it does not).
- Backend persistence and authorization first; then pharmacy inbox/outbox and status notifications in Flutter.
- **Likely Flutter files after API exists:** pharmacy inquiry list/detail/create widgets, models, admin API, localized strings, tests.
- **Acceptance:** no stock changes without explicit order/transfer transaction; only permitted pharmacies see inquiry data; expired answers are marked stale.

### Phase 10 — Platform operations and support

- Add explicit platform screens only after their contracts exist: complaints queue/case detail and resolution timeline; admin notifications inbox/read state; platform settings; pharmacy verification/application queue and review detail; main-order monitor; suborder monitor; and delivery operations monitor.
- These screens depend on complaint persistence/workflow, notification events, settings authorization/audit, pharmacy verification status/evidence, parent/suborder APIs, and delivery assignments/events respectively. Do not build live-looking controls against sample data.
- Replace preview activity cards with live endpoints or keep them clearly marked as demo.
- Pharmacy-admin follow-up UI should separately add a prescription review queue if the current per-order embedded review is insufficient, a pharmacy notifications inbox, and role-aware account/settings. The existing dashboard counts and pharmacy profile tab do not supply those screens. Queue/inbox requires API support for pending records/read state; account settings can reuse only account APIs that actually accept the pharmacy role.
- Patient support follow-up should add complaint submission and case tracking only after the complaint contract is ready; a standalone prescription list/details view requires a patient-owned list API. Existing per-order upload/status and pharmacy ratings remain reusable.
- **Likely files:** platform admin screens/API/models and tests; backend contracts required for live data.
- **Acceptance:** every action has an authorized server transition and audit record; sample data is never presented as live activity.

### Phase 11 — Cross-cutting quality and release readiness

- Accessibility/keyboard/screen-reader pass, Arabic RTL and English LTR layout checks, responsive mobile/tablet/web checks, error/loading/empty/offline states, secure logging and privacy review.
- Run `dart format`, `flutter analyze`, relevant `flutter test` suites, backend tests, and integration tests against a controlled test database/environment. Do not use production data for tests.
- **Acceptance:** actual command output is recorded; known failures are classified as baseline or introduced; no test is removed to make a suite pass.

## 14. Decisions to Resolve Before Related Work

1. Is unified checkout strictly one global fulfillment method (the current product requirement), even when pickup requires visits to several pharmacies? What pickup instructions and readiness rules apply?
2. How should a parent order behave if one pharmacy rejects, lacks stock, or requires a prescription while other suborders are ready? Can the patient accept a partial order?
3. Who pays delivery fees, how are fees calculated for multiple pharmacy stops, and may the server quote a fee before all suborders are accepted?
4. What is the cancellation/refund/payment model at parent and suborder level? Which transitions are reversible?
5. How are delivery personnel approved, assigned, paid, and prevented from accessing unrelated patient data?
6. Which map/road/checkpoint source is sufficiently reliable for the target geography, and what wording is permitted when source data is stale/unavailable?
7. Should pharmacy availability inquiries be anonymous, pharmacy-identified, time-limited, and non-reserving? Who may respond?
8. What complaint escalation and pharmacy verification policies should platform administrators enforce?
9. Is local cart persistence desired, and what should happen when a patient logs out or signs into another account on the same device?
10. Which test database and local API URL are canonical for reproducible integration tests?

## 15. Regression and Security Checklist

- Auth: login, refresh, logout, social sign-in, patient registration; actual backend role determines route.
- Authorization: patient cannot access another patient's order; pharmacy admin cannot access another pharmacy's stock/orders; platform actions require platform role; future courier reads/writes are assignment-scoped server-side.
- Cart: same pharmacy IDs merge as intended; different IDs never merge despite matching names/areas; preview/no-ID entries remain isolated; captured prices and quantities reconcile; remove-one-group does not remove another group.
- Checkout: existing single-pharmacy flow remains valid; server price/stock/zone failures are surfaced; retry does not fabricate success; draft action never invokes order creation.
- Unified order (after backend exists): parent/child totals and status transitions reconcile through partial failures, cancellation, prescription review, and retries.
- Delivery (after backend exists): only ready suborders are collectable; each pickup is confirmed once; only assigned courier can transition it; destination and patient data are minimized; route-data freshness is shown.
- UI: Arabic RTL and English LTR; narrow phone, tablet, and desktop/web; keyboard/focus behavior; loading, empty, error, and offline states.
- Admin: preserve pharmacy assignment, stock, report, review, and role management checks; sample dashboard data is identified as sample.

## 16. Files and Test Inventory Pointers

Core Flutter paths: `shifa_app/lib/app/`, `shifa_app/lib/models/`, `shifa_app/lib/services/`, `shifa_app/lib/screens/patient/`, `shifa_app/lib/screens/pharmacy_admin/`, `shifa_app/lib/screens/platform_admin/`, `shifa_app/lib/widgets/`, `shifa_app/test/`.

Core backend paths: `backend/src/routes/`, `backend/src/middleware/`, `backend/src/services/`, `backend/src/db/`, `backend/sql/`, `backend/test/`.

Relevant Flutter suites include `cart_store_test.dart`, `cart_screen_test.dart`, `cart_review_screen_test.dart`, `cart_comparison_interactions_test.dart`, `orders_flow_test.dart`, `order_tracking_test.dart`, `patient_addresses_test.dart`, `navigation_shells_test.dart`, `auth_session_test.dart`, `role_login_test.dart`, and admin dashboard suites. The repository contained 26 Flutter `*_test.dart` files at audit time. Backend E2E tests are under `backend/test/` and include auth/profile, addresses, orders, pharmacy assignment/storefront, reports, reminders, social auth, rewards, donations/ratings, assistant, and related suites. Exact passing/failing counts must be obtained by running them in a configured environment; none are asserted in this plan.

## 17. Change Record

- Added this planning document only: `SHIFA_MASTER_DEVELOPMENT_PLAN.md`.
- No Flutter source, backend source, database schema, migration, seed, or test file was modified to prepare it.
- Existing user modifications and untracked files were preserved; no staging, commit, reset, clean, stash, or discard operation was performed.
