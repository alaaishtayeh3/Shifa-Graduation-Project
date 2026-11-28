# Shifa — Unified Multi-Pharmacy Order Business Contract

**Document type:** Phase 3 business and technical contract proposal.  
**Status:** Design proposal for review and explicit approval; not an implemented feature.  
**Scope:** one patient purchase spanning multiple pharmacies, with one global fulfillment choice and (for delivery) one courier batch.  
**Baseline:** current Flutter/Express/MySQL source and schema were inspected. This document does not modify or extend the running API or database.

> **Proposal label:** Every endpoint, payload, status, entity, field, constraint, and workflow below is proposed. Existing implementation is identified separately in §2. Do not treat proposed names/contracts as available APIs or persisted data.

## 1. Goals and Non-Goals

### Goals

- Let a patient submit one checkout containing lines from several pharmacies.
- Persist one **main order** for the patient and one independently managed **suborder per participating pharmacy**.
- Apply one fulfillment mode to the entire main order: pickup from each pharmacy, or delivery to one patient address through one courier batch.
- Keep pharmacy and courier access restricted to their assigned records, enforced by the backend.
- Preserve price/stock correctness, prescription review, auditable transitions, and safe retry behavior.
- Represent partial outcomes honestly; never claim a rejected or uncollected suborder was fulfilled.

### Non-Goals for this contract

- No implementation, Flutter screen, backend endpoint, schema, migration, seed, or test is created by this document.
- No commitment to online payment, real-time GPS tracking, maps, automated road/checkpoint feeds, medicine substitution, or pharmacy-to-pharmacy stock transfers.
- No client-side loop that creates independent `/orders` and presents them as a single purchase.

## 2. Current Implementation Baseline (Verified)

The existing `POST /orders` in `backend/src/routes/orders.js` is patient-only and accepts **one `pharmacyId`** with items, fulfillment, delivery address/area, and notes. It validates request shape, checks that the pharmacy sells the medicines, reads current prices/availability/quantity/expiry, verifies delivery against one pharmacy's zone, and inserts one `orders` row plus `order_items` in a DB transaction. It stores current server prices and returns the single order. The current schema has no parent/child order relationship.

At order creation, quantity is checked but not reserved. `backend/src/routes/pharmacyOrders.js` decrements tracked stock transactionally when the pharmacy confirms; the pharmacy can reject supported states and may return reserved stock on certain rejection transitions. Patient cancellation currently permits only `awaiting_prescription` or `pending`. Pharmacy transitions include confirm/reject, prepare, ready for pickup or `out_for_delivery`, then completed. `out_for_delivery` has no courier assignment/collection implementation.

Prescription upload and review are attached to one existing order. Prescription upload is restricted to the owner and an order awaiting prescription; the assigned pharmacy manager reviews it. Prescription file access is checked in `backend/src/routes/prescriptions.js`. Existing authorization reloads the role from the database in auth middleware; pharmacy order handlers scope records to the manager's assigned pharmacy. Current role enum contains patient, pharmacy admin, and platform admin only.

Current schema evidence is in `backend/sql/schema.sql` and `backend/sql/migrate.js`: `orders`, `order_items`, `prescriptions`, `pharmacies`, `pharmacy_medicines`, `delivery_zones`, and `ratings` exist. There are no main-order, delivery-batch, courier-assignment, collection-event, payment/refund, order-event-history, or idempotency entities. Current Flutter wrapper `shifa_app/lib/services/patient_api.dart` sends one-pharmacy `OrdersApi.create`; `checkout_screen.dart` is the live per-pharmacy checkout. The working-tree `cart_review_screen.dart` is a read-only prototype and does not submit a main order.

## 3. Contract Vocabulary and Core Rules

- **Main order:** patient-facing purchase aggregate, one checkout, one global fulfillment method, one total and aggregate lifecycle.
- **Suborder:** a child of the main order, owned by exactly one pharmacy and containing only that pharmacy's lines. Pharmacy decisions and preparation apply at this level.
- **Order line:** one medicine and quantity requested from one pharmacy. A medicine sold by two pharmacies creates two distinct lines in two suborders.
- **Delivery batch:** one courier assignment for one delivery main order, comprising all included suborders and their pickup stops.
- **Quote:** short-lived server-calculated view of price, stock, coverage, and fees. It is not a reservation or order.
- **Reservation:** stock held by the system against overselling. A quote alone does not reserve stock.
- **Ready:** pharmacy has finished preparing a suborder. It is eligible for courier pickup only if the main order is delivery and the suborder is part of the active batch.
- **Collected:** courier has confirmed physical handoff of that suborder. Only the backend can record this state.
- **Partial fulfillment:** when one pharmacy rejects its suborder, that child is excluded, the patient is notified, and every other accepted child continues automatically. No additional patient approval is required for that rejection.

Global invariants:

1. A main order has one patient, one fulfillment choice, and one currency.
2. A suborder belongs to exactly one main order and exactly one pharmacy. A main order has one suborder per pharmacy ID, not per pharmacy display name.
3. The server derives pharmacy identity from each submitted line's pharmacy ID and validates that the medicine is sold there. Flutter display prices, stock, role, totals, delivery eligibility, and status are untrusted.
4. No pharmacy can read or change another pharmacy's suborder. A courier can read/change only an assigned batch. A patient can read only their own main orders. Platform admin access is server-authorized and audited.
5. Parent state is derived/updated transactionally from child states and recorded events; clients cannot directly set arbitrary statuses.
6. A delivery suborder is not collectable before `ready`. A delivery main order cannot be marked delivered until all included suborders have collection events and the final handoff is confirmed, unless an explicitly approved partial-delivery decision changes the included set.
7. No pharmacy price changes, quantity reductions, or substitutions are silently accepted after checkout. The patient must see and approve a changed basket/total where the policy permits a change.

## 4. Actors and Permissions

All permissions below are **proposed** and must be enforced by backend middleware and resource ownership checks, not just Flutter route guards.

| Actor | Proposed reads | Proposed commands | Forbidden / limits |
| --- | --- | --- | --- |
| Patient | Own main order, all its suborders, own events, quote, own payment/refund details if later enabled. | Request quote/create main order; upload prescription to own child; view automatic partial rejection and revised totals; request cancellation; confirm pickup per pharmacy (for pickup); rate eligible completed pharmacy service. | Cannot choose/set roles, assign courier, set server totals/status, view another patient's records, or confirm courier collection. No patient partial-fulfillment approval action exists. |
| Pharmacy Admin | Suborders for the one pharmacy assigned to the authenticated user; their lines, required prescription files/status, and relevant patient fulfillment information. | Accept/reject own suborder; report unavailable line/reason; advance preparation; mark ready; communicate a supported exception. | Cannot view unrelated main-order lines from other pharmacies, change global fulfillment/delivery fee, alter another pharmacy's state, or mark courier collection/delivery. Patient identity fields should be minimized. |
| Delivery Personnel | Own assigned delivery batches, included pharmacy stop details, only required patient destination/contact details, and batch timeline. | Acknowledge/decline assignment within policy; confirm each eligible pickup; report failed pickup/exception; confirm final delivery or failed delivery. | Cannot see unassigned batches, collect unready suborders, modify pharmacy items/prices, read unrelated patient history, or set main-order payment/refund state. |
| Platform Admin | Platform order/suborder/delivery views needed for operations and support, pharmacy/account details, audit trail. | Assign/reassign courier; resolve operational exception; perform narrowly defined override/cancellation actions with required reason; manage complaint/escalation if separately approved. | Every elevated read/action should be logged. Do not edit line price or impersonate a patient/pharmacy without a separate audited support policy. |

## 5. Main Order and Suborder Relationship

### Proposed model

```mermaid
erDiagram
  USERS ||--o{ MAIN_ORDERS : places
  MAIN_ORDERS ||--|{ SUBORDERS : contains
  PHARMACIES ||--o{ SUBORDERS : fulfills
  SUBORDERS ||--|{ SUBORDER_ITEMS : includes
  MEDICINES ||--o{ SUBORDER_ITEMS : references
  SUBORDERS ||--o{ PRESCRIPTIONS : requires
  MAIN_ORDERS ||--o| DELIVERY_BATCHES : may_have
  DELIVERY_PERSONNEL ||--o{ DELIVERY_BATCHES : assigned
  DELIVERY_BATCHES ||--|{ DELIVERY_BATCH_SUBORDERS : collects
  SUBORDERS ||--o{ DELIVERY_BATCH_SUBORDERS : included
  MAIN_ORDERS ||--o{ ORDER_EVENTS : records
  SUBORDERS ||--o{ ORDER_EVENTS : records
  DELIVERY_BATCHES ||--o{ DELIVERY_EVENTS : records
```

This is a relationship proposal, not current schema. A main order is the patient-facing aggregate; `suborders` are not independent purchases pretending to be one. Each child stores pharmacy-specific lines and lifecycle. Parent totals are derived from included children plus the one main delivery fee and any explicitly approved adjustments. Snapshot the pharmacy display name/address and patient delivery address needed to preserve what was agreed at checkout; retain source foreign keys for identity and authorization.

### Proposed line grouping

- The request contains lines `{pharmacyId, medicineId, quantity}`. Server groups by validated pharmacy ID.
- Duplicate `(pharmacyId, medicineId)` lines are merged before price/stock checks.
- Same medicine from two pharmacies remains two lines with independent unit-price/stock records.
- Empty groups, duplicate conflicting values, unknown pharmacies, and medicine/pharmacy mismatches fail validation.
- Pharmacy notes are scoped to the relevant suborder. Patient-level delivery instructions are a main-order address snapshot, not copied into all pharmacy notes.

### Parent/child consistency

- Children cannot be moved to another parent or pharmacy after creation.
- Terminal rejected children remain visible in parent history and are immediately excluded from active included totals, pickup, and delivery; other accepted children continue automatically.
- Keep immutable line snapshots for requested quantity and server price. If the patient agrees to a changed price/quantity before acceptance, record the new accepted snapshot and event rather than overwriting history.
- Parent status and total must be recalculated atomically when child decision or cancellation changes included value.

## 6. Checkout Workflow and Global Fulfillment

### Proposed checkout sequence

1. Flutter sends all cart lines and one global fulfillment choice to a quote endpoint. It sends an address ID for delivery, not a trusted computed fee or coverage decision.
2. Server authenticates patient, resolves address owned by patient, validates catalog/pharmacy relationships, stock/availability/expiry, current prices, delivery coverage, and fee configuration. It returns pharmacy groups, totals, quote expiry, and actionable issues. Quote creates no order and reserves no stock.
3. Patient reviews server-calculated groups and totals. If price/stock changed, Flutter updates the display and asks the patient to review. There is no silent acceptance of changed prices.
4. Patient submits one create request with `quoteId`, all intended lines, fulfillment, address reference if delivery, and an idempotency key. There is no patient-controlled partial-fulfillment flag.
5. Server repeats all mutable validations under transaction/row locks. It does not rely solely on the quote. It atomically creates one main order and its pharmacy suborders/items and applies the approved reservation policy. The server returns the main order and child IDs/statuses.
6. Each pharmacy sees only its suborder and makes an acceptance decision. Prescription-required suborders cannot proceed to preparation until required prescription(s) are uploaded and approved.
7. Child preparation progresses independently after acceptance. If a pharmacy rejects its child, the server excludes it and other accepted children continue automatically; patient sees the rejection and revised parent totals without a confirmation prompt.
8. For pickup, patient collects each ready suborder separately and confirms each pharmacy pickup. For delivery, courier assignment occurs only under §11; courier collects each eligible ready child and confirms final handoff.

### Global fulfillment

- `fulfillment` belongs to the main order and is immutable after order creation except through an explicit cancellation/replacement flow.
- **Pickup:** every non-rejected accepted child is prepared at its pharmacy. Patient receives one pickup-ready event per included child and separately confirms collection at each pharmacy. Parent completes when every included child is collected; rejected children remain visible in history and make the parent a partial completion.
- **Delivery:** one destination and one courier batch for the included children. Every initially participating pharmacy must satisfy the selected destination coverage check at checkout. Before dispatch, revalidate coverage for the remaining included children. If a child has been rejected/excluded, only the other included children may enter the courier batch. Recalculate the delivery fee using the approved fee policy; that policy and treatment of changed fees remain pending (§9 and §21).
- A pharmacy that cannot deliver makes the global delivery quote unavailable for the current complete basket. Patient can choose pickup or remove the pharmacy's items and request a new quote. The system must not silently switch fulfillment or omit that suborder.
- Address data is stored as an order snapshot (or immutable address version), so later editing the address book does not change an existing order.

## 7. Price, Stock, and Reservation Rules

### Price revalidation

- Cart prices are display snapshots only. At quote and create, server retrieves current `pharmacy_medicines.price` and computes all amounts using decimal arithmetic and one currency precision.
- If price differs from the latest patient-reviewed quote at final create, return a structured `PRICE_CHANGED` conflict and create nothing. Return old/new unit prices and recalculated group/main totals; require a fresh patient confirmation/new quote.
- Once created, a suborder's accepted price is immutable unless an explicit patient-approved change event is recorded. Pharmacy cannot substitute another medicine or alter the price unilaterally.
- Quote expiration is short and configurable; it does not lock prices or stock.

### Stock revalidation and proposal for reservation

**Recommended proposal:** reserve tracked quantities atomically at main-order creation for all requested lines. Lock inventory rows in deterministic `(pharmacyId, medicineId)` order; validate all lines; if any tracked line cannot be reserved, roll back the whole create and return an itemized shortage response. Do not create a partial parent on checkout shortage. Untracked quantity (`NULL` in the current model) follows an approved policy and must not be treated as unlimited without an explicit decision.

- A stock reservation prevents two simultaneous unified checkouts from overselling. Introduce reservation records/quantity or an equivalent auditable atomic inventory mechanism; the current `pharmacy_medicines` schema does not define this contract.
- Reservation expiry must be explicit, long enough for pharmacy decisions, and released on expiry/cancellation/rejection. Pharmacy acceptance converts reservation to committed stock exactly once; preparation must not decrement again.
- If an accepted pharmacy later discovers an unavoidable shortage, it reports/rejects its suborder. Release only that child's reservation, notify the patient, exclude that child from included totals, and continue other accepted children automatically. Recalculate the parent delivery fee using the approved fee policy.
- If reservation implementation is not approved, the alternative is check-at-create/decrement-at-pharmacy-accept like current flow. This allows oversell races and requires a robust late-shortage/partial-order process. Do not mix these approaches accidentally.

### Unavailable item/quantity changes

- Checkout shortages: reject the full create request, return all affected `(pharmacyId, medicineId, requested, available)` lines, and leave cart untouched.
- After create: pharmacy may accept or reject its whole suborder, or a future approved item-level negotiation. **Recommended v1 default:** pharmacy cannot silently reduce quantity or substitute; reject the suborder with a reason. A rejected suborder is excluded and all other accepted suborders continue automatically. Line-level partial acceptance/substitution remains a separate unapproved feature.
- If a medicine expires/becomes unavailable before commit, create/transition fails with a structured conflict and releases related reservation in the same transaction.

## 8. Pharmacy Acceptance, Prescription, and Partial Fulfillment

### Pharmacy decision workflow

- Each assigned pharmacy manager receives one isolated child with the main order reference, its own lines, requested fulfillment, minimum patient info, and prescription status relevant to that child.
- Pharmacy can accept the whole child or reject it with a required reason. Acceptance commits its reserved inventory according to §7. Rejection terminates/excludes that child, releases its reservation exactly once, updates parent totals, notifies the patient, and does not hold other accepted children.
- Pharmacy cannot alter global fulfillment, another pharmacy's suborder, patient-selected address, or combined delivery fee.
- If pharmacy confirms after the allowed response window or reservation expiry, return a conflict; do not silently recreate inventory reservation.

### Prescription-required child

- The server derives `requiresPrescription` from medicine catalog, never from a client boolean.
- A child containing any prescription-required line enters `awaiting_prescription`; pharmacy cannot accept/prepare it until all required prescription files are present and approved.
- Upload is bound to the patient-owned main order/suborder and restricted mime/size. The file read endpoint allows only that patient, that child’s pharmacy admin, and explicitly authorized platform support access with audit.
- Pharmacy review records decision, reviewer, timestamp, and rejection note. Rejection of a required prescription rejects/excludes only that suborder, releases its reservation, notifies the patient, and does not stop unrelated accepted suborders.
- Other children continue automatically while a child awaits prescription review. The parent status must disclose the waiting child and must not imply all lines are ready. Missing-file and prescription-review timeout behavior remains pending policy; do not infer automatic rejection before that policy is approved.

### Approved automatic partial fulfillment policy

**Approved by the user:** Option B applies. When a pharmacy rejects its suborder (including because it cannot fulfill the requested medicines or because a required prescription is rejected), the server records the rejection and reason, releases that child's reservation exactly once, excludes that child from the current included purchase, recalculates the parent medicine subtotal and total, notifies the patient, and lets every other accepted suborder continue automatically. No opt-in, confirmation prompt, or patient partial-decision action is required.

- Keep rejected children and their lines/status/reason in the main-order history; “excluded” means excluded from active fulfillment and payable totals, not deleted.
- Patient can still request cancellation of the remaining order under the separate cancellation policy. A cancellation request is not required to make other children proceed after rejection.
- Pending/accepted children continue their own lifecycle. A child waiting on prescription does not block unrelated accepted children; if its prescription is rejected, exclude that child and continue others.
- Update parent included child IDs, medicine subtotal, total, and event history atomically with rejection. Keep original checkout amount/lines as an immutable audit snapshot so the change is explainable.
- For delivery, verify coverage for every remaining included child and recalculate the combined fee under the still-pending fee policy (§9). Do not create/dispatch a batch from rejected children. If remaining delivery eligibility or a valid fee cannot be established, pause delivery and surface the specific operational issue; do not silently change fulfillment.
- Reservation duration/expiry and pharmacy response SLA remain unresolved. If an unrelated child expires or is cancelled under a later-approved timeout rule, apply the same exclusion/release/accounting rules and notify the patient; do not silently treat timeout as a pharmacy rejection before a timeout policy is approved.

## 9. Delivery Eligibility and Combined Fee

### Eligibility across every pharmacy

At quote and again at create, server must:

1. Resolve the patient-owned destination and normalize the area/address fields.
2. Confirm every participating pharmacy exists, is active/eligible for orders, has delivery enabled, and has a zone covering the destination under the approved area/geospatial rule.
3. Return per-pharmacy reason codes (`delivery_disabled`, `zone_not_covered`, `pharmacy_unavailable`, `coverage_unknown`) and global `eligible` boolean.
4. Prevent creating a delivery main order if any participating pharmacy cannot be verified as covered. Unknown coverage is not eligible for a guaranteed delivery quote.
5. Recheck at create; if eligibility changed since quote, return conflict with affected pharmacy IDs. No courier or fee is booked by the quote.

### Combined fee (not silently decided)

Current system stores a delivery fee per pharmacy-zone for a single-pharmacy order. That fee cannot automatically be summed or reused as the fee for a single multi-stop courier. Choose one policy before release:

| Option | Formula/owner | Trade-off |
| --- | --- | --- |
| A. Platform route fee (recommended) | One platform-owned main fee: configured base fee + configured additional-stop fee per extra pharmacy, optionally bounded by distance bands once route data is reliable. | Matches one courier trip; needs platform pricing policy and transparent payout accounting. |
| B. Sum pharmacy zone fees | Sum each participating pharmacy's zone fee and allocate each component to that pharmacy/courier pool. | Reuses present zone values but may overcharge for one combined route and does not reflect route effort. |
| C. Courier quote | Approved courier/provider returns one route quote for origin stops and destination, with source/expiry. | Most route-sensitive; requires provider and failure/fallback policy. |

**Recommended default for approval:** Option A for MVP with a configured base + extra-stop formula, no claim of map-optimized pricing. Existing pharmacy zone fees remain single-pharmacy quote inputs and are not silently summed. Store fee formula version and itemized components on the main order. If fee configuration is absent or quote expires, delivery checkout is unavailable; patient may choose pickup. Define whether pharmacies receive any allocated handling share separately from the patient's total fee.

## 10. Proposed Status Model and State Transitions

Statuses below are **proposals**; they differ from the current `orders.status` enum. Keep event history append-only and calculate the current status under transaction/locking. Every transition carries actor, timestamp, reason/code, and correlation/request ID.

### Proposed suborder statuses

`awaiting_prescription` → `pending_pharmacy` → `accepted` → `preparing` → `ready` → (`collected` for pickup, or `assigned` → `collected` for delivery); terminal outcomes `rejected`, `cancelled`, `expired`. A rejected child is immediately excluded and does not block other accepted children. A delivery child may additionally show `pickup_exception` as an event/exception flag while remaining `ready`; do not treat an exception as collected.

| From | To | Actor | Preconditions / effects |
| --- | --- | --- | --- |
| `awaiting_prescription` | `pending_pharmacy` | System after required prescriptions approved | Every prescription required for the child is present and approved. |
| `awaiting_prescription` | `rejected` | Pharmacy Admin | Rejection reason and prescription decision recorded; release reservation. |
| `pending_pharmacy` | `accepted` | Assigned Pharmacy Admin | Child belongs to the manager's pharmacy; reservation still valid. |
| `pending_pharmacy` | `rejected` | Assigned Pharmacy Admin | Required reason; release reservation. |
| `accepted` | `preparing` | Assigned Pharmacy Admin | Reservation/stock commitment is valid; no parent-level rejection hold applies. |
| `preparing` | `ready` | Assigned Pharmacy Admin | All child lines prepared; delivery children become pickup-eligible. |
| `ready` | `collected` | Patient (pickup) | Correct owner; pickup confirmation for this pharmacy/child; one-time command. |
| `ready` | `assigned` | System | Child included in active delivery batch. Still not collected. |
| `assigned` | `collected` | Assigned Courier | Batch assignment valid; state is ready/assigned; idempotent pickup confirmation. |
| `collected` | terminal/delivered child event | System at final batch delivery | Final handoff confirmed; record a delivery event; child is not independently marked completed before parent delivery. |
| Pre-collection cancellable state | `cancelled` | System/authorized actor | Parent cancellation policy allows; release/restore stock exactly once. |
| Any valid nonterminal | `rejected` | Pharmacy Admin | Only before collection; required reason; release uncommitted reservation. |

Reject invalid transitions with `409 INVALID_STATE_TRANSITION`, current status, and allowed actions. After collection, pharmacy cannot reject or mark stock returned without a return workflow.

### Proposed main order statuses

Parent statuses are aggregate, not independently set by a client. Suggested states: `awaiting_pharmacy_responses`, `awaiting_prescription`, `confirmed`, `preparing`, `partially_rejected`, `partially_ready`, `ready_for_pickup`, `ready_for_delivery_assignment`, `delivery_assigned`, `collecting`, `out_for_delivery`, `completed`, `partially_completed`, `cancellation_requested`, `cancelled`, `rejected`, `delivery_exception`, `expired`. `partially_rejected` means at least one child is rejected while at least one other included child remains active; the active children continue without patient approval. Child-level statuses remain authoritative for exact readiness.

| Parent state/event | Derived condition | Allowed next state / action |
| --- | --- | --- |
| Create | Main and all children committed; at least one needs pharmacy action | `awaiting_pharmacy_responses` or `awaiting_prescription` depending children. |
| Child awaiting prescription | One or more children have required unapproved prescription | `awaiting_prescription` while unresolved; unrelated accepted children continue. If prescription is rejected, exclude that child and notify patient. |
| Pharmacy rejects a child | One or more children are rejected and at least one other child remains included/active | `partially_rejected`; exclude rejected value, release that child's reservation, notify patient, and continue all accepted children. No patient decision state. |
| All children rejected before fulfillment | No included children remain | `rejected` (or `partially_completed` if any child was already fulfilled; never claim full completion). |
| Children accepted/approved for work | At least one included active child and no parent cancellation/exception hold | `confirmed` then `preparing` as pharmacies advance. |
| Some included children ready, others still preparing/prescription pending | Included children are not all ready | `partially_ready`, unless the aggregate remains `partially_rejected`; expose every child status and rejection history. |
| All included children ready; pickup | Every included child ready | `ready_for_pickup`; patient confirms each pickup. |
| All included children ready; delivery | Every included child ready and fresh coverage/fee validation succeeds | `ready_for_delivery_assignment`; create a batch containing only remaining included children. If any child was rejected, recalculate coverage and fee for this set first. |
| Courier assigned/collecting | Batch created and courier accepted | `delivery_assigned` / `collecting`; child pickup events are independent. |
| All included children collected | Delivery batch holds all included children | `out_for_delivery`; only after last pickup. |
| Final patient handoff confirmed | Every included child delivered; rejected children retained in history and excluded from active totals | `completed` if all original children were fulfilled, otherwise `partially_completed`. |
| Cancellation command accepted | Rules permit all remaining children to stop | `cancelled`, unless some child already delivered/collected, in which case cancellation request/exception workflow. |
| Courier pickup/delivery exception | Batch cannot progress normally | `delivery_exception`; platform/courier resolution, reassignment, or approved partial/return flow. |

### Status history / event proposal

Append events such as `main_order_created`, `pharmacy_accepted`, `pharmacy_rejected`, `suborder_excluded`, `parent_totals_recalculated`, `prescription_uploaded/approved/rejected`, `preparation_started`, `suborder_ready`, `courier_assigned`, `pickup_confirmed`, `pickup_failed`, `delivery_confirmed`, `cancellation_requested/approved/rejected`, `reservation_released`, and `refund_issued` (last only after payment integration). Store entity type/id, previous/new status, actor type/id, reason code, safe metadata, server timestamp, and correlation ID. Do not store secrets or unnecessary prescription data in event JSON.

## 11. Courier Assignment, Collection, and Delivery Confirmation

1. Create a delivery batch only when its included children are ready, except a later-approved dispatch policy. An early-ready child remains ready and is not collectible before assignment and the rest of the batch's readiness rule.
2. Assignment must be explicit and server-authorized. Courier accepts the batch; assignments can be revoked/reassigned with events. The courier app never selects arbitrary main order IDs.
3. Show each pharmacy stop with pickup identity and suborder reference. Courier confirms collection separately at each pharmacy; server validates ready state, batch membership, assigned courier, and that pickup has not already been recorded.
4. If one pharmacy cannot hand over, courier submits `pickup_failed` with reason. Do not change that child to collected or begin final delivery. Platform can contact pharmacy, reassign/retry, or invoke approved partial-delivery decision. Any already collected medicines remain in courier custody until a documented resolution; do not mark them returned by implication.
5. Only after all included stops are collected does the parent enter `out_for_delivery`. Courier confirms final delivery with timestamp and only approved proof (e.g. delivery PIN/signature policy). Server marks included children delivered and parent completed/partially completed atomically.
6. Failed final delivery enters exception workflow; do not auto-complete, auto-cancel, or claim return to pharmacy. Record custody, contact attempts, and the selected return/redelivery decision.

Road routing is advisory unless a reliable provider is approved. Route/checkpoint state does not determine legal fulfillment status. Store route source/freshness separately; stale route data must not suppress a manual exception flow.

## 12. Cancellation, Payments, and Refunds

No online payment/refund API or payment entities were found in the current order flow. Payment method must be decided; do not create a fake refund field/action in Flutter.

### Cancellation proposal

- Before pharmacy acceptance: patient can request cancellation of all nonterminal children; server cancels parent/children and releases reservations atomically.
- After one or more children are accepted/preparing but before collection: patient sends a main-order cancellation request. Server evaluates each remaining child: cancellable children are stopped/released; a pharmacy may reject cancellation once preparation has started if that is the approved policy. Parent becomes `cancellation_requested` until all child outcomes resolve. Previously rejected/excluded children remain rejected and are not reopened.
- After any delivery collection: patient cannot use ordinary cancellation. Route to support/exception handling; custody and return-to-pharmacy decisions must be recorded. Pickup children already collected cannot be “uncollected.”
- Pharmacy rejection automatically excludes only that suborder. Unrelated accepted children continue; a patient cancellation request is a separate action and is not needed to make them proceed.
- Platform Admin may override only explicit states with required reason and an audit event. No hard deletion; preserve order history.

### Payment/refund options requiring approval

| Option | Description | Recommendation |
| --- | --- | --- |
| Pay on pickup/delivery | No preauthorization; due amount reflects included suborders and agreed main delivery fee. | **Recommended first release** if operationally acceptable; no monetary refund is needed before handoff, but cancellation and reservation release still are. Define collection responsibility and proof. |
| Online charge for full main order | Authorize/charge once; capture/refund based on final accepted children. | Requires payment provider, authorization/capture semantics, child-level allocation, idempotency, reconciliation, and refund APIs. Do not start without finance approval. |
| Pay each pharmacy separately | Multiple payment transactions under one displayed parent. | Not recommended for unified experience; creates partial payment and reconciliation complexity. |

If later prepaid: allocate each line amount and delivery fee components; refund only cancelled/rejected undelivered value; make refunds idempotent with provider transaction IDs and event history. Decide whether delivery fee is refunded when any stop fails, all delivery fails, or only patient cancels.

## 13. Retry Safety, Concurrency, and Idempotency

### Create request

- Patient supplies a UUID `Idempotency-Key` header per logical checkout attempt. Unique scope: `(user_id, idempotency_key)`.
- Server stores a canonical request hash and final response/order ID. Same key + same normalized payload returns the same result; same key + different payload returns `409 IDEMPOTENCY_KEY_REUSED`.
- Idempotency record and parent/children/items/reservations commit in one DB transaction. A lost response after commit can be safely retried and resolves to the created parent.
- A failed transaction has no visible parent/children/reservation and can be retried with the same key if the failure was transient; validation conflicts require fresh quote/new key after patient changes inputs.
- Do not use only a timestamp or cart ID as idempotency key. Do not let retry duplicate stock reservations, pharmacy notifications, reward points, or delivery batches.

### Transition requests

- Status commands use a unique command/request ID or deterministic idempotency token; each transition checks current status under row lock/version and writes event once.
- Conflicting simultaneous pharmacy/courier/patient actions return 409 with latest resource state. `PATCH`/command retries return the already-recorded transition when same command ID is repeated.
- Event/notification dispatch should use an outbox or equivalent transaction-safe mechanism so a DB commit cannot lose the business event or deliver duplicates without deduplication.

### Quote and stale data

- Quote ID is opaque, user-bound, expires, and binds normalized items, address, fulfillment, price/fee version. It is not authorization by itself.
- Create revalidates every mutable value. Out-of-date quote returns `QUOTE_EXPIRED` or a specific conflict; no server field is trusted from Flutter.
- Lock inventory rows in deterministic order. Deadlock retry is bounded and safe through idempotency key.

## 14. Proposed API Contract (All Endpoints Are New Proposals)

Names and JSON below are design proposals only. The current API has no `/main-orders` contract. Existing `POST /orders` remains a single-pharmacy endpoint and must not be called in a loop to emulate this API.

### 14.1 Quote

`POST /api/main-orders/quote` (**PROPOSED**) — patient-authenticated. Body:

```json
{
  "fulfillment": "delivery",
  "addressId": 42,
  "items": [
    { "pharmacyId": 8, "medicineId": 103, "quantity": 2 },
    { "pharmacyId": 12, "medicineId": 103, "quantity": 1 },
    { "pharmacyId": 12, "medicineId": 207, "quantity": 1 }
  ]
}
```

Successful quote example:

```json
{
  "quoteId": "q_opaque_user_bound_token",
  "expiresAt": "2026-12-01T12:05:00Z",
  "currency": "ILS",
  "fulfillment": "delivery",
  "deliveryEligibility": {
    "eligible": true,
    "address": { "id": 42, "label": "Home", "area": "Area A" },
    "pharmacies": [
      { "pharmacyId": 8, "eligible": true, "reason": null },
      { "pharmacyId": 12, "eligible": true, "reason": null }
    ]
  },
  "groups": [
    {
      "pharmacyId": 8,
      "pharmacyName": "Pharmacy North",
      "items": [{ "medicineId": 103, "quantity": 2, "unitPrice": 6.0, "lineTotal": 12.0 }],
      "subtotal": 12.0
    },
    {
      "pharmacyId": 12,
      "pharmacyName": "Pharmacy South",
      "items": [
        { "medicineId": 103, "quantity": 1, "unitPrice": 6.5, "lineTotal": 6.5 },
        { "medicineId": 207, "quantity": 1, "unitPrice": 9.0, "lineTotal": 9.0 }
      ],
      "subtotal": 15.5
    }
  ],
  "medicineSubtotal": 27.5,
  "deliveryFee": { "amount": 8.0, "formulaVersion": "platform-stop-fee-v1", "components": [] },
  "total": 35.5,
  "issues": []
}
```

Amounts are illustrative. The fee formula and currency scale require approval. Quote response must include stable line identities, price/availability, eligibility, and all user-actionable issues. An ineligible quote returns `deliveryEligibility.eligible=false` with per-pharmacy reasons; it must not report delivery as bookable.

### 14.2 Create one main order

`POST /api/main-orders` (**PROPOSED**) — patient-authenticated, `Idempotency-Key: <UUID>`.

```json
{
  "quoteId": "q_opaque_user_bound_token",
  "fulfillment": "delivery",
  "addressId": 42,
  "items": [
    { "pharmacyId": 8, "medicineId": 103, "quantity": 2 },
    { "pharmacyId": 12, "medicineId": 103, "quantity": 1 },
    { "pharmacyId": 12, "medicineId": 207, "quantity": 1 }
  ]
}
```

201 response example:

```json
{
  "id": "MO-2026-001234",
  "status": "awaiting_pharmacy_responses",
  "fulfillment": "delivery",
  "currency": "ILS",
  "medicineSubtotal": 27.5,
  "deliveryFee": 8.0,
  "total": 35.5,
  "address": { "id": 42, "street": "Example St", "area": "Area A", "city": "City" },
  "suborders": [
    { "id": "SO-801", "pharmacyId": 8, "pharmacyName": "Pharmacy North", "status": "pending_pharmacy", "subtotal": 12.0 },
    { "id": "SO-802", "pharmacyId": 12, "pharmacyName": "Pharmacy South", "status": "awaiting_prescription", "subtotal": 15.5 }
  ],
  "createdAt": "2026-12-01T12:00:00Z",
  "events": [{ "type": "main_order_created", "at": "2026-12-01T12:00:00Z" }]
}
```

### 14.3 Read and decide

- `GET /api/main-orders` (**PROPOSED**): patient list, paginated and owner-scoped.
- `GET /api/main-orders/:id` (**PROPOSED**): parent summary, all children, line totals, prescription states, fulfillment, event timeline, allowed patient actions.
- Pharmacy rejection automatically updates the parent response returned by `GET /api/main-orders/:id`; there is no partial-decision endpoint or patient confirmation step.
- `POST /api/main-orders/:id/cancel` (**PROPOSED**): body `{ "reasonCode": "patient_request" }`; responds with per-child cancellation outcomes and `cancellation_requested` if pharmacy decisions remain.
- `POST /api/suborders/:id/prescriptions` (**PROPOSED**): patient-owned multipart upload; file controls apply. Current upload endpoint is bound to an existing single order.

Example parent response after one child is rejected in a **pickup** order (illustrative values):

```json
{
  "id": "MO-2026-001234",
  "status": "partially_rejected",
  "fulfillment": "pickup",
  "originalMedicineSubtotal": 27.5,
  "includedMedicineSubtotal": 12.0,
  "deliveryFee": 0.0,
  "total": 12.0,
  "suborders": [
    { "id": "SO-801", "pharmacyId": 8, "status": "preparing", "included": true, "subtotal": 12.0 },
    { "id": "SO-802", "pharmacyId": 12, "status": "rejected", "included": false, "excludedSubtotal": 15.5, "rejectionReason": "prescription_rejected" }
  ],
  "availablePatientActions": ["request_cancellation"],
  "events": [
    { "type": "suborder_rejected", "suborderId": "SO-802" },
    { "type": "suborder_excluded", "suborderId": "SO-802" },
    { "type": "parent_totals_recalculated" },
    { "type": "other_suborders_continue", "suborderIds": ["SO-801"] }
  ]
}
```

For delivery, after exclusion the server rechecks coverage for the remaining included pharmacies and recomputes the delivery fee using the selected approved fee policy. The numeric fee formula and behavior if recalculation changes the quoted amount are still pending; do not hard-code this example's pickup fee behavior for delivery.

### 14.4 Pharmacy APIs

- `GET /api/pharmacy-admin/suborders?status=...` (**PROPOSED**): only assigned pharmacy's children; list includes main reference, own items, age, prescription count, allowed next actions.
- `GET /api/pharmacy-admin/suborders/:id` (**PROPOSED**): full own child details; 404 for other pharmacies, as current order scoping does.
- `POST /api/pharmacy-admin/suborders/:id/decision` (**PROPOSED**): `{ "decision": "accept" | "reject", "reasonCode": "...", "note": "..." }`; reject requires reason. Prescription gate and reservation checks enforced server side.
- `PATCH /api/pharmacy-admin/suborders/:id/status` (**PROPOSED**): restricted commands such as `preparing`, `ready`; never accepts arbitrary transitions.

### 14.5 Courier and platform APIs

- `GET /api/delivery/batches` (**PROPOSED**): courier sees only assigned batches.
- `GET /api/delivery/batches/:id` (**PROPOSED**): assigned batch stops, eligible children, minimum destination/contact details, timeline.
- `POST /api/delivery/batches/:id/accept` (**PROPOSED**): accept assigned batch.
- `POST /api/delivery/batches/:id/suborders/:suborderId/pickup` (**PROPOSED**): `{ "commandId": "...", "proofType": "..." }`; server enforces ready + assignment + not already collected.
- `POST /api/delivery/batches/:id/pickup-exception` (**PROPOSED**): `{ "suborderId": "SO-802", "reasonCode": "pharmacy_closed" }`.
- `POST /api/delivery/batches/:id/complete` (**PROPOSED**): final handoff command and approved proof; server ensures all included suborders collected.
- `GET /api/platform-admin/main-orders` and `GET /api/platform-admin/delivery-batches` (**PROPOSED**): platform operational views; sensitive access audited.
- `POST /api/platform-admin/delivery-batches/:id/assign` (**PROPOSED**): courier ID and reason; platform-admin authorization and assignment validation.

### 14.6 Error envelope (PROPOSED)

```json
{
  "error": {
    "code": "STOCK_UNAVAILABLE",
    "message": "Some items are no longer available in the requested quantity.",
    "requestId": "req_abc",
    "retryable": false,
    "details": [
      { "pharmacyId": 12, "medicineId": 207, "requested": 2, "available": 1 }
    ]
  }
}
```

Suggested status codes: 400 invalid fields; 401 missing/invalid session; 403 role forbidden; 404 not found/foreign owner (avoid leaking existence); 409 price/stock/quote/state/idempotency conflict; 413 upload too large; 415 unsupported file; 422 valid shape but ineligible fulfillment; 429 rate limit; 5xx transient server/database failure. Error responses must not leak another pharmacy's or patient's details.

## 15. Proposed Database Entities and Relationships

All tables/columns below are **design proposals only**. Names may be adapted to project naming conventions. This is not a migration plan and does not alter `backend/sql/schema.sql`.

| Proposed entity | Key data / constraints | Purpose |
| --- | --- | --- |
| `main_orders` | PK; `user_id`; public reference; fulfillment; status; currency; original and current included medicine subtotals; delivery fee/fee formula version; current total; address snapshot + optional source address ID; quote reference/hash; timestamps. | Patient-level purchase aggregate. One parent per checkout; no patient-controlled partial-fulfillment consent field. |
| `suborders` | PK; FK `main_order_id`; FK `pharmacy_id`; status; subtotal; reservation state/expiry; pharmacy response reason; timestamps/version. Unique `(main_order_id, pharmacy_id)`. | Independent pharmacy execution unit. |
| `suborder_items` | PK; FK `suborder_id`; FK medicine; requested/accepted quantity; immutable unit price snapshot; line total; requires-prescription snapshot; line state/rejection reason. Unique `(suborder_id, medicine_id)`. | Pharmacy-specific products and agreed amount. |
| `prescriptions` extension or `suborder_prescriptions` | FK to suborder (and optionally relevant item IDs); file metadata; status; review note; reviewer; timestamps. | Associate RX with correct child. Existing `prescriptions.order_id` is for the old one-pharmacy order model. |
| `stock_reservations` | FK suborder/item and pharmacy inventory key; quantity; state; expiry; unique active reservation key. | Prevent oversell and release/commit stock exactly once. |
| `order_events` | Main/suborder ID; actor type/id; event; old/new state; reason; safe JSON; request/correlation ID; timestamp. | Append-only order audit/status timeline. |
| `idempotency_records` | user ID; idempotency key; request hash; processing/result state; main order ID/response; expiry; unique `(user_id,key)`. | Safe retries for create/commands. |
| `delivery_personnel` profile or role-linked user | User FK; active/approval state; operational profile. User role enum/middleware must be updated separately. | Courier eligibility/identity; no courier role exists today. |
| `delivery_batches` | PK; main order FK; assigned courier FK; status; assignment/accepted/started/completed timestamps; route version/source if used. Unique active batch per main order. | One coordinated multi-stop delivery. |
| `delivery_batch_suborders` | Batch FK; suborder FK; stop sequence; pickup state; pickup timestamp/proof metadata. Unique `(batch_id,suborder_id)`. | Each pharmacy handoff in the combined route. |
| `delivery_events` | Batch FK; suborder optional; actor; event/reason; timestamp; safe proof metadata/location only under approved privacy rules. | Pickup/delivery timeline and exception recovery. |
| `order_outbox` (or equivalent) | Event type, aggregate key, payload, dispatch/dedup state. | Reliably publish notifications after transaction commits. |
| `payment_transactions` / `refunds` (only if prepaid approved) | Provider references, amount, currency, state, idempotency, parent/suborder allocation. | Payment capture/reversal and reconciliation; absent today. |

Relationship constraints:

- Every suborder's pharmacy and every item-to-pharmacy inventory relationship must match. Enforce in service transaction and, where practical, DB constraints.
- No `delivery_batch_suborders` row may refer to a child of a different main order than the batch's parent.
- One active courier assignment per batch unless reassignment closes prior assignment/event.
- Use decimal columns appropriate for currency, not binary floating point. Store all fee components and totals at agreed precision.
- Prefer soft terminal statuses and immutable events over deletion. Define retention for sensitive prescription files and delivery proof.
- Decide compatibility: keep legacy `orders` APIs/table for existing records and old clients while new `main_orders`/`suborders` are introduced, or migrate through a separately approved compatibility plan. Do not overload legacy `orders` status meanings silently.

## 16. Notifications and Communication Events

Notification delivery is proposed, not currently part of a durable event inbox for these order milestones. Generate events transactionally (outbox) and deliver through the approved channels (in-app/email/SMS/push); notification failures must not roll back committed orders.

| Event | Recipient | Minimum content |
| --- | --- | --- |
| Main order submitted | Patient; participating pharmacy managers | Main reference; each pharmacy receives only its own child details. |
| Pharmacy accepted/rejected | Patient; platform ops only where exception rules require | Pharmacy name, child status, reason and revised parent state. |
| Prescription required/uploaded/decision | Patient and that pharmacy | Child reference, next action, status/note; never expose prescription file in notification body. |
| Child preparation started/ready | Patient; pharmacy actor receives confirmation | Which pharmacy child changed, pickup/delivery implications. |
| Suborder rejected/excluded | Patient | Which pharmacy child was rejected, safe reason, updated included total, and confirmation that other accepted children continue. |
| Courier assigned / pickup updates | Patient and assigned courier; relevant pharmacy for its stop | Batch reference, ETA only if reliable, stop-specific progress. |
| Pickup failed / delivery exception | Patient, assigned courier, platform ops | Safe reason and next action; minimize address/contact exposure. |
| Delivery complete / cancellation / refund | Patient; affected pharmacies/ops as appropriate | Final included children, amount disposition, next steps. |

Deduplicate notifications by event ID. Do not send one pharmacy another pharmacy's item list, notes, prices if not needed, prescription files, or patient data. Preferences can suppress noncritical channels but not erase security/transaction events; policy must define critical communication fallback.

## 17. Failure Scenarios and Recovery

| Scenario | Expected contract behavior | Recovery / patient-visible result |
| --- | --- | --- |
| One pharmacy accepts while another rejects | Accepted and rejected child decisions are recorded separately. Rejected child is excluded, reservation is released exactly once, parent included totals are recalculated, patient is notified, and all other accepted children continue automatically. | No partial-decision request or patient approval is required. Rejected child remains visible in history; patient may separately cancel remaining children under cancellation rules. |
| One pharmacy has insufficient stock at final checkout | Atomic revalidation detects shortage before any main/child order is committed; return line-level conflict. | No order, no reservation, cart retained. Patient adjusts quantity/removes line, requotes, confirms again. |
| Stock shortage after order create / pharmacy acceptance | Pharmacy cannot confirm/decrement beyond available; reject/exclude that child with reason and release its reservation exactly once. | Notify patient, exclude the child from included totals, recalculate parent amount/fee, and continue other accepted children automatically. Never leave hidden negative stock. |
| One suborder requires a prescription | That child remains `awaiting_prescription`; required files are owner-uploaded and pharmacy-reviewed. | Other accepted children continue while it waits. If prescription is rejected, exclude only that child, release its reservation, notify patient, and continue unrelated accepted children. Missing-file/review timeout policy remains pending. |
| Some suborders become ready before others | Each included child is visible at its own status; parent reflects partial readiness (or retains `partially_rejected` while included children continue). | Pickup: each ready included child may be collected separately. Delivery: only after dispatch policy permits; default recommendation is wait for all remaining included children to be ready. Readiness of a rejected child is irrelevant; it is never included. Timeout/rolling dispatch remains pending. |
| One pharmacy cannot deliver to selected address | Quote marks global delivery ineligible and names each failing pharmacy/reason. Create rechecks and rejects if changed. | Patient may choose global pickup or remove that pharmacy's lines and requote. Never silently omit a pharmacy or switch mode. |
| Courier cannot collect from one pharmacy | Record pickup exception; affected child stays included but uncollected; previously collected items remain in courier custody. | Pause final handoff and reassign/retry under operations policy. Automatic pharmacy-rejection policy does not convert a courier failure into a pharmacy rejection. Partial delivery after courier failure remains a separate pending decision. Do not mark child delivered. |
| Patient cancels before pharmacy acceptance | Cancel all nonterminal children and release reservations transactionally. Previously rejected children remain in history. | Parent becomes cancelled; duplicate cancel is idempotent. |
| Patient cancels after acceptance/prep but before collection | Create cancellation request and evaluate each remaining included child against the still-pending cancellation policy; pharmacy may confirm or reject cancellation. | Parent stays cancellation_requested until remaining child outcomes resolve. Stop only allowed children; release/restore stock once. No unconditional “cancelled” success if some child continues. |
| Patient cancels after one or more courier collections | Ordinary cancel is rejected or becomes a support/return request. | Maintain custody state; decide return/redelivery/refund manually under approved policy. Do not erase delivery batch or claim patient received goods. |
| Request retried after network timeout | Same idempotency key and same payload returns original main order/response. | Flutter can safely refresh main-order detail; no duplicate parent, child, stock reservation, notification, reward, or courier batch. |
| Same idempotency key, changed payload | Return `409 IDEMPOTENCY_KEY_REUSED`. | Require new quote/key after patient reviews changes; never mutate old order. |
| Medicine price changes after cart review | Final create compares server current price with reviewed quote. | `409 PRICE_CHANGED`, no order/reservation; show old/new line and total, obtain confirmation, requote. No silent charge. |
| Delivery fee changes/config unavailable | Quote expires or create revalidation conflicts; no stale fee accepted. | Show new fee for approval or disable delivery. Do not charge an estimate. |
| Pharmacy, DB, or notification service unavailable | DB failure before transaction commit leaves no order. Notification outbox retries after commit. | Retryable 5xx with request ID for transient failure; idempotency resolves uncertain commit. Notification delay does not invalidate order. |
| Pharmacy admin loses assignment while request in progress | Backend re-reads current assignment/role and rejects subsequent command; resource ownership checked at mutation. | Existing child remains; platform can assign an authorized manager. Never trust stale Flutter role/token claims. |
| Courier loses assignment/reassigned during action | Lock/version check rejects stale courier action. | Refresh batch. One pickup event only; platform reassignment has timeline event. |
| Courier app offline after pickup | Do not display server-confirmed collection until acknowledged. | Retry same command ID. Ops reconciliation/manual proof path is separately authorized and auditable. |

## 18. Validation Rules

### Request and catalog

- Authenticated actual database role must be `patient` for quote/create. Client role claims are ignored.
- At least one line; bounded total line count; positive integer quantity within configured limits; duplicate lines merged by `(pharmacyId, medicineId)`.
- Every pharmacy and medicine is active/orderable; item is offered by the stated pharmacy; availability and expiry validated; sale restrictions enforced.
- Server resolves pharmacy manager from current assignment and never accepts `pharmacyAdminId` from request.
- Reject unknown JSON fields where practical; validate lengths and enumerate code values; sanitize notes. Do not accept client totals, fees, unit prices, prescription requirement, status, or courier ID.

### Fulfillment and address

- `fulfillment` exactly `pickup` or `delivery`, one value for the main order.
- Pickup request contains no delivery-only fee/address requirement, though patient delivery address may remain on profile.
- Delivery requires an address owned by patient and all pharmacy coverage checks pass. Do not allow arbitrary unverified area text as the final authority.
- Snapshot required address fields; validate coordinates as a pair and normalize area matching consistently.
- Destination changes after create require explicit cancellation/replacement/ops decision; do not mutate a courier's destination under an active batch without audit.

### Totals, prescription, and states

- Recompute every line/group/main total on server using current price and approved rounding. Fee formula version included.
- One active main order has no duplicate suborder for the same pharmacy; one pharmacy cannot receive another pharmacy's lines.
- Prescription requirements derive from catalog; upload type/size and owner/order association validated; pharmacy decision reason required on rejection.
- Status command must be a legal edge from current state; actor must have action permission; include reason where required; event and state update atomic.
- Ensure parent aggregate state cannot report completed while an included child is not delivered/collected or unresolved.

## 19. Acceptance Criteria

1. One patient create request with lines from N pharmacies returns one main-order ID and exactly one child per distinct pharmacy; no repeated legacy create calls.
2. Patient sees the parent and all children; another patient's ID returns non-disclosing 404.
3. Pharmacy A cannot list, read, or mutate pharmacy B's child, including when both belong to one parent.
4. Only assigned courier can see batch; unassigned courier receives 404/403; courier cannot collect an unready child.
5. Global fulfillment is consistent on all children and cannot be changed per pharmacy.
6. Delivery quote checks every pharmacy; any false/unknown coverage blocks a guaranteed delivery quote and returns a reason; pickup remains available where valid.
7. Client price/fee/role/status tampering is ignored or rejected; create uses server values.
8. Stock is not oversold under concurrent checkout; shortage response creates no partial parent/reservation under recommended atomic reservation policy.
9. Price change after quote produces a review conflict and no order; patient can requote/confirm.
10. Prescription child cannot progress before required approval; rejection excludes that child, releases its reservation, notifies the patient, and unrelated accepted children continue without a patient approval step.
11. Pharmacy rejection immediately removes that child's value from included parent totals, preserves original totals/history, and leaves other accepted children active; cancellation of those remaining children is a separate patient command.
12. Idempotent create retry after timeout returns same parent and does not duplicate side effects; key reuse with a different payload conflicts.
13. Each delivery pickup is a separate idempotent event; only all included pickups allow final delivery; failure preserves custody/status truth.
14. Cancellation/refund behavior follows approved phase boundary; no payment/refund success is shown when no provider transaction exists.
15. Notifications are deduplicated, recipient-scoped, and do not reveal another pharmacy's child or unnecessary prescription/patient data.
16. Existing `/orders` records and old per-pharmacy behavior remain readable and unchanged during migration/compatibility rollout.

## 20. Proposed Test Scenarios

### API/business tests

- Create 1-pharmacy and N-pharmacy main orders; assert parent-child-item relationships and totals.
- Same medicine across two pharmacies remains separate; duplicate same-pharmacy lines merge.
- Tamper with price, fee, role, owner, pharmacy grouping, status, and courier ID.
- Quote and create delivery where every pharmacy covers address; then test disabled delivery, uncovered area, missing/unknown zone, inactive pharmacy, and address owned by another patient.
- Price changes between quote and create; stock decreases between quote/create; simultaneous creates for last unit; transaction rollback leaves no partial rows/reservations.
- One pharmacy accepts and another rejects; assert automatic exclusion, exactly-once reservation release, patient notification, recalculated parent totals, and continued accepted child with no patient confirmation endpoint/action.
- Prescription-required child, missing file, pending review, approval, rejection with/without note; on rejection only that child is excluded and unrelated accepted children continue. Missing-file/review timeout behavior is tested only after its policy is decided.
- Pickup: each child ready/collected independently; parent completes only after all included pickups.
- Delivery: some children ready early; no premature pickup; courier assignment, each collection, duplicate collection retry, wrong courier, unready collection, failed stop, reassignment, final confirmation and failed-delivery recovery.
- Cancellation before acceptance, during preparation, after one pickup, and duplicate request; correct reservation/stock/fee/payment handling.
- Idempotency: timeout-after-commit retry, same key/same payload, same key/different payload, concurrent duplicate requests, transition command replay.
- Authorization matrix for patient, pharmacy admins of each pharmacy, courier assigned/unassigned, and platform admin; verify event audit.
- Legacy `/orders` contract and records continue to pass existing order tests.

### Flutter contract-driven tests (after API is approved/implemented)

- Quote loading/error/stale price/stock states; patient must re-confirm changed totals.
- One global pickup/delivery choice and server coverage reasons across all groups.
- Create sends one parent request and one idempotency key; timeout retry does not clear cart or duplicate order.
- Parent detail renders included/rejected children, prescription state, revised totals, patient notification, event timeline, and per-child fulfillment status without a partial-approval prompt.
- Pharmacy sees only its child and permitted actions; courier sees assigned batch only and can confirm stops independently.
- Arabic RTL, English LTR, narrow mobile/tablet/web; long addresses, pharmacy names, status reasons, loading/empty/error/offline states.
- No screen states “booked”, “assigned”, “paid”, “refunded”, “collected”, or “delivered” until server confirms that transition.

## 21. Decisions Requiring User/Business Approval

These are not silently settled by this proposal. Recommended defaults are suggestions, not approval.

1. **Pharmacy response and reservation timeout:** response SLA, reservation expiry, and whether a timeout expires/excludes the child and automatically continues the other children or needs a distinct exception state. The approved automatic policy specifically covers a pharmacy rejection; do not silently equate timeout with rejection until this is decided.
2. **Stock policy:** approve atomic reservation at parent creation versus current-style check-at-create/decrement-at-pharmacy-confirm; how to represent unknown quantity (`NULL`), reservation expiry, and pharmacy confirmation.
3. **Price policy:** approve strict price-change conflict/reconfirmation; define quote TTL and rounding/currency.
4. **Line-level partial quantities/substitution:** keep v1 all-or-nothing per suborder (recommended), or allow partial line acceptance? Are substitutions ever permitted and who approves them?
5. **Prescription policy:** upload at checkout or after parent creation; one file per child or per required line; timeout/expiry when patient does not upload or pharmacy does not review; validity/reuse/retention of prescriptions. Approved behavior: while one child awaits prescription, unrelated accepted children continue; prescription rejection excludes only that child.
6. **Delivery coverage:** area equality or geospatial zones; what counts as unknown/unverified coverage; handling a zone change after checkout.
7. **Combined delivery pricing:** choose platform base+stop fee, sum zone fees, or provider quote; determine pharmacy/courier/platform fee ownership, recalculation after a child is excluded, and treatment of any changed final fee.
8. **Courier dispatch:** assign only after all remaining included children are ready (recommended) or allow early/rolling pickup; ready timeout; max stops; courier refusal/reassignment and custody of already collected items.
9. **Pickup completion:** patient confirmation method at each pharmacy (button, code, staff confirmation); what happens if patient collects only some children.
10. **Cancellation:** pharmacy cancellation authority after preparation begins; patient right after pickup/collection; returns, expiry, and stock restoration rules. Pharmacy rejection does not itself cancel unrelated accepted children.
11. **Payment:** approve pay-on-pickup/delivery for first release or select online payment; define COD collection owner and proof. Refund processing requires provider/finance rules.
12. **Partial delivery after courier failure:** whether partial courier delivery can occur after a failed pickup, who may authorize it, how fee changes, and what happens to already-collected goods. This is distinct from the approved automatic continuation after pharmacy rejection.
13. **Role governance:** who approves courier accounts, suspension, workload limits, assignment disputes, and emergency reassignment.
14. **Privacy and proof:** minimum patient data shown to pharmacy/courier/platform, delivery PIN/signature/photo policy, retention and access logs.
15. **Notifications:** required channels, language, retry/escalation, and which events cannot be opted out of.
16. **Legacy compatibility:** duration and behavior of single-pharmacy `/orders`; whether unified orders coexist or replace it after migration.

## 22. Approval Gate and Implementation Sequence

1. Resolve the open decisions above and approve state diagrams, total/fee rules, partial and cancellation behavior.
2. Produce a versioned API contract and schema/data migration proposal, including backfill/legacy compatibility, indexes, transaction boundaries, and rollback plan.
3. Review threat model and authorization matrix, then implement backend contract plus API tests first. Do not expose a production unified-submit action before server support exists.
4. Add Flutter models/API wrappers and quote/review/submit UI against the approved contract; retain current single-pharmacy route until cutover is approved.
5. Add pharmacy, courier, and platform workflows against their scoped APIs, then run integration, concurrency, responsive, and legacy regression suites.

**No implementation was performed in this phase.** This document is a proposal requiring the approvals above; it does not modify current behavior or create any API/database artifact.
