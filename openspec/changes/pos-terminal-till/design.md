# Design: POS terminal till (P09)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L8, wave 2. Sources: `docs/pos-platform/04-roadmap.md` section 6 (increment 2.5, criterion 5, risk R5), `docs/pos-platform/02-technical-architecture.md` sections 6.2 (till store, single writer: this terminal), 6.5 (till events travel up), 6.6 (till state conflicts: none while the till is local), 6.8; E4 design D3 (`TillRepository`), E5 D4 (`TILL_EVENT`); P01 design D9 and D12. Numbers marked placeholder are not recommendations. Tax statements: none.

## Context

E4 gives `TillSession { tillId, terminalId, operatorId, openedAt, floatAmount, status, closedAt, closeBody }` and an append-only `TillMovement { movementId, kind, amount, at, body }`; a second open till for a terminal throws `TILL_ALREADY_OPEN`; a closed till takes no movement (`TILL_CLOSED`). The store keeps and the lane decides: kinds, the expected-cash formula, limits, the close body. Money is a decimal string; the currency of the sale is the country profile's (CLP in the fixtures, 0 minor digits).

## Goals / Non-goals

**Goals**
- Every cash change is a movement written in the same transaction as its upload event.
- Blind close by role, a variance limit by role, a supervisor and a reason above it (criterion 5).
- A close with data not yet in the cloud is provisional, and a closed till's totals never change.

**Non-goals**
- The tender and receipt rules and the cash movement per sale (P10 writes `SALE_*` movements through the functions of this change). Returns (P11). The till report view (P19) and cloud report (P20). Denomination counting, safe drops, cash-up of several tills, a manager's override of a closed till.

## Decisions

### D1. Module layout

`packages/pos-core/src/till/` (no formatter file: `formatDecimal` comes from P01, see D7): `open.ts`, `movements.ts`, `expected.ts`, `close.ts`, `confirmation.ts`, `kinds.ts`, `errors.ts`, `index.ts` (barrel exists). `apps/terminal/src/app/features/till/`: `till.routes.ts`, `till.providers.ts`, `till-page.component.ts`, `till-open.component.ts`, `till-movement-dialog.component.ts`, `till-close-wizard.component.ts`, `till-summary.component.ts`, `till.service.ts`. Strings `till.*`.

### D2. Movement kinds and the expected-cash formula

Kinds (all `^[A-Z][A-Z0-9_]{1,31}$`, amounts signed decimal strings, positive adds cash to the drawer):

| Kind | Written by | Sign | Counts in expected cash |
|---|---|---|---|
| `CASH_IN` | this change | + | yes |
| `CASH_OUT` | this change | - | yes |
| `SALE_CASH` | P10, one per cash tender (the applied amount, change excluded) | + | yes |
| `REFUND_CASH` | P11, cash paid back for a return | - | yes |
| `SALE_<METHOD>` for other methods (for example `SALE_CARD_EXTERNAL`) | P10 | + | no |
| `REFUND_<METHOD>` | P11 | - | no |

`CASH_KINDS = {CASH_IN, CASH_OUT, SALE_CASH, REFUND_CASH}`. **Expected cash** = `floatAmount` + the sum of the amounts of the movements whose kind is in `CASH_KINDS`, computed with `Decimal` of `@cc-suit/pos-domain`, never with floating point. Worked example (recomputed in the test): float 50,000; three cash sales 50,000, 40,000 and 30,000 (`SALE_CASH` total 120,000); `CASH_IN` 10,000; `CASH_OUT` -5,000; expected cash = 50,000 + 120,000 + 10,000 - 5,000 = **175,000**. Totals by kind (for the report and the close snapshot) are the sums per kind of all movements, cash or not.
`appendCashMovement(tx, input)` takes a positive amount for `CASH_IN` and `CASH_OUT` and stores `CASH_OUT` with the minus sign; `appendSaleMovement` and `appendRefundMovement` are the functions P10 and P11 call (kind built from the tender method, sign by function, refusal of an amount of the wrong sign with `MOVEMENT_SIGN`).
Movement `body`: `{ operatorId, currency, reasonCode?, saleId?, tenderId? }` (no free text, no PIN).

### D3. Open

`openTill(store, deps, { operatorId, floatAmount })`: permission `till.open` through `evaluatePermission` (no limit); the float is a decimal string at the currency's minor digits, at least 0 and at most `MAX_TILL_AMOUNT` (99,999,999, placeholder, OQ-P09-4); in one `store.transaction`: `till.openTill`, and `recordUploadedEventIn(tx, { kind: 'TILL_EVENT', type: 'TILL_OPENED', payload: { tillId, operatorId, floatAmount, currency } })`. A terminal with an open till refuses with `TILL_ALREADY_OPEN` (the store code), including after a restart. The till id is a UUID from `SecureRandomPort`. The currency is the country profile's (from the catalogue cache). `TillContext.activeTill()` (P01 D12) becomes `{ tillId, openedAt, operatorId }`.

### D4. Cash in and out

`recordCashMovement(store, deps, { tillId, kind: 'CASH_IN' | 'CASH_OUT', amount, reasonCode, operatorId })`: till must be open (`TILL_CLOSED`, `TILL_NOT_FOUND` from the store); amount positive at the minor digits and at most `MAX_TILL_AMOUNT`; reason code in `CHANGE_FLOAT`, `SAFE_DROP`, `EXPENSE`, `OTHER` (OQ-P09-1, placeholders); permission `till.cash.move` with the limit `maxCashMovement` (placeholder 50,000 for a cashier): above it the movement needs an approval (`ApprovalRequester`, context `TILL`) and the approval is recorded in the event; a `CASH_OUT` that would make the expected cash negative is refused with `CASH_OUT_EXCEEDS_DRAWER` (the drawer cannot hold less than nothing; a supervisor corrects by a count at close). One transaction: movement and `TILL_CASH_MOVEMENT` event `{ tillId, movementId, kind, amount, reasonCode, operatorId, approvalId | null }`.

### D5. Close and variance (criterion 5)

Inputs: `countedCash` (decimal string at the minor digits, at least 0), optional `reasonCode` and `note` (at most 120 characters, no control characters), the operator, and an optional approval.
1. **Blindness.** An operator whose roles lack `till.close.review` is closing **blind**: the screen never shows the expected cash, the movements total or the variance before the count is submitted. After a confirmed close the summary shows the variance (the cashier learns it only then). An operator with `till.close.review` sees the expected cash while counting (non-blind). `mustCloseBlind(roles, policy)` decides; the test asserts that the string of the expected amount is absent from the rendered DOM of a blind session until the close is confirmed.
2. **Variance** = `countedCash - expectedCash` (negative is short). `abs` of it is compared with the limit.
3. **Decision** by `evaluatePermission(policy, roles, { permission: 'till.close.blind' (or 'till.close.review' for a reviewer), amount: abs(variance) })`: `ALLOW` closes; `REQUIRES_APPROVAL` needs **a supervisor and a reason**: the `ApprovalRequester` is asked with `permission: 'till.close.review'`, `amount: abs(variance)`, `context: 'TILL'`; the approver must themselves be `ALLOW` within their limit (P06 broker); and `reasonCode` is mandatory (`COUNT_ERROR`, `CASH_SHORT`, `CASH_OVER`, `UNKNOWN`, `OTHER`, placeholders). Without both the close is refused with `VARIANCE_APPROVAL_REQUIRED` or `VARIANCE_REASON_REQUIRED` and the till stays open.
   With the placeholder policy: a cashier closes alone when `abs(variance)` is at most 1,000; a supervisor can approve up to 10,000; above that only a manager (limit 9,999,999,999). Worked numbers on the example above (expected 175,000): counted 174,500 gives -500 (ALLOW); counted 173,500 gives -1,500 (supervisor approval and a reason); counted 160,000 gives -15,000 (the supervisor's own limit is exceeded, so `APPROVER_LIMIT` for a supervisor and an approval from a manager is needed); counted 175,000 gives 0.
4. **No close with a sale in progress**: inside the closing transaction, `sale.listByStatus('DRAFT')` (which holds `DRAFT`, `TENDERING` and `AWAITING_DOCUMENT`) is read, and a body whose `tillId` equals the till makes the close fail with `SALE_IN_PROGRESS` (the caller shows which). Suspended sales do not block (they take the active till when recalled, P08).
5. **Provisional flag** computed inside the closing transaction, before the close writes anything (a read of the queue, D6; the close's own event is therefore never counted): `provisional = (some entry with enqueuedAt up to now is not at ack level 2) or (any quarantined entry)`.
6. **The close** in one `store.transaction`: re-check D5.4, `closeTill(tillId, { closedAt, closeBody })` with `closeBody` version 1: `{ schemaVersion: 1, closedBy, countedCash, expectedCash, variance, reasonCode, note, approval: { approvalId, approverId } | null, provisional, totalsByKind: { [kind]: amount }, movementCount, salesCount, salesGross, currency }`, and the event `TILL_CLOSED` with the same numbers (no note text: only `hasNote`). `salesCount` and `salesGross` come from the completed sales whose body `tillId` equals the till (paged reads of `listByStatus('COMPLETED', {afterSequence, limit: 200})`; `salesGross` is the decimal sum of `totals.gross`).
7. **Frozen**: a closed till takes no movement (`TILL_CLOSED`), `closeTill` is refused a second time, `TillContext.activeTill()` becomes null, and the P10 and P01 completion paths refuse a sale whose `tillId` is a closed till (`SALE_TILL_CLOSED`, a check P10 adds). The numbers in `closeBody` are the only totals of a closed till; the report (P19) reads them and never recomputes them from later data.

### D6. Provisional and confirmed (derived, never stored)

Doc 3 section 6.2 keeps queue entries until acknowledged. A close is `CONFIRMED` when every upload entry enqueued **at or before** `closedAt` has reached ack level 2 (cloud) or has been purged after level 2; `PROVISIONAL` while one is at level 0 or 1 or in flight; `ATTENTION` while one is quarantined. In v1 neither E4 nor E5 offers a way out of quarantine (no release, requeue or delete operation, and no cloud route that accepts a quarantined entry again), so the close stays `ATTENTION` and the confirmation waits. The till screen says the confirmation is waiting and tells the supervisor to open a support case; the fallback is that the till stays provisional-closed (its `closeBody` and totals are valid and frozen, only the label does not reach `CONFIRMED`). A way out would be a new E4 and E5 operation, not part of this change.
`closeConfirmation(store, till)` reads `list('PENDING', {limit: 1, ackLevel: 0})`, `list('PENDING', {limit: 1, ackLevel: 1})`, `list('IN_FLIGHT', {limit: 1})` and `list('QUARANTINED', {limit: 1})` (each returns the oldest entry of its group: E4 guarantees the order `enqueuedAt` ascending, ties by `entryId`, amendment A-7) and compares the oldest `enqueuedAt` found with `closedAt`: not later than the close means the close is not yet confirmed (`ATTENTION` if the offender is quarantined, else `PROVISIONAL`). It costs 4 small queries and runs on the till page start and after each ack event. Because the state is derived, "closing does not change a closed till's totals afterwards" holds without mutating the till; the only thing that changes is the label.
The `closeBody.provisional` flag is the state **at the close** (what the cashier saw); the label on screen is the derived state now. A test closes with 3 pending entries (provisional), acknowledges them all at level 2, and sees `CONFIRMED` while `closeBody` is byte-equal to before.

### D7. Screens

Route `till` (E3 stub), children in `till.routes.ts`: `open` form (float field, Enter submits), `status` (open since, operator, movement list, cash in and out buttons, close button; non-reviewers see no expected amount), `close` wizard in two steps (count cash; variance result with reason and approval when needed) followed by the `summary` route of the closed till (built: the wizard navigates to `till/summary/:tillId` after the close), `summary` of a closed till (all numbers from `closeBody`, the confirmation label, a print command that P10 supplies later through the receipt port: not in this change).
Keyboard-first: the amount field has focus at each step, Enter advances, Esc goes back, digits only with the locale's grouping accepted on paste and normalised to a decimal string, minor digits enforced by the currency, a visible `till.error.*` text for each refusal, a loading state while the store opens, an error with retry, buttons disabled while a request runs, a double Enter runs once, the live regions announce "Till opened with 50.000" and "Cash out 5.000 recorded". Amounts are formatted with `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core`. It is owned by P01 (`packages/pos-core/src/checkout/format.ts`, wave 1, amendment A-14); this change owns no formatter. One parity test runs `packages/pos-core/conformance/sale/format-vectors.json` against the import the till screens use (OQ-P09-6, resolved).
`till.providers.ts` provides `TillContext` (a read-only signal fed by the open till), and the till service reads `OperatorContext`, `ApprovalRequester` and `SaleStartGate` optionally with the P01 defaults.

### D8. SQLite

`till/300-till-session.ts` (a TypeScript module, as every migration of the repository; the SQL below is its text): `till_session(till_id TEXT PRIMARY KEY, terminal_id TEXT NOT NULL, operator_id TEXT NOT NULL, opened_at TEXT NOT NULL, float_amount TEXT NOT NULL, status TEXT NOT NULL CHECK (status IN ('OPEN','CLOSED')), closed_at TEXT, close_body TEXT, CHECK ((status = 'CLOSED') = (closed_at IS NOT NULL))) STRICT` and `CREATE UNIQUE INDEX till_one_open ON till_session(terminal_id) WHERE status = 'OPEN'`. Migration 301 also creates `till_movement_by_till (till_id, ord)` for the movement list. `till/301-till-movement.ts`: `till_movement(ord INTEGER PRIMARY KEY AUTOINCREMENT, movement_id TEXT NOT NULL UNIQUE, till_id TEXT NOT NULL REFERENCES till_session(till_id), kind TEXT NOT NULL, amount TEXT NOT NULL, at TEXT NOT NULL, body TEXT NOT NULL) STRICT`, triggers `till_movement_no_update` and `till_movement_no_delete` (abort `TILL_MOVEMENT_APPEND_ONLY`), `till_movement_closed_guard` (`BEFORE INSERT` aborting with `TILL_CLOSED` when the till is closed), and `till_session_close_once` (`BEFORE UPDATE` aborting when the old status is `CLOSED`). `till.sqlite.ts` implements the six methods and maps the aborts to `TILL_CLOSED` and `TILL_ALREADY_OPEN`. The `till` block of `runStoreConformance` runs against SQLite. Numbers 300 and 301 are within the till range; P10 takes 320 and 321 for the tender table.

### D9. End-to-end specs (written by P23, listed here)

`open-till-with-float`, `cash-in-and-out`, `blind-close-within-limit`, `blind-close-needs-supervisor`, `close-blocked-by-open-sale`, `provisional-close-then-confirmed`, `closed-till-is-frozen`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Expected cash wrong because a sale movement is missing | False variance | P10 writes the movement in the tender transaction (spec of P10); a test sums movements against tenders of the generated shift |
| Cashier sees the expected amount and adjusts the count | Hides theft | Blindness test on the DOM (D5.1) |
| Supervisor approves their own variance | Fraud | `APPROVAL_SELF` of P01, approver must differ |
| A closed till gets a late sale | Totals change | Store trigger, `SALE_TILL_CLOSED`, frozen `closeBody` |
| Provisional label never clears | Confusion | Derived state, quarantined shows `ATTENTION` |
| Clock moves back and orders movements wrongly | Odd report order | Movements are ordered by `ord`, not by time |
| Drawer cannot go negative but real cash did | Cannot record a real payout | Supervisor records it as a larger `CASH_IN` then `CASH_OUT`, or closes with the count; flagged OQ-P09-7 |

## Resolved by S-1 amendments and remaining notes

1. **`list` order.** Resolved by S-1 amendment A-7: E4 guarantees `list(state, {afterEnqueuedAt?, limit, ackLevel?})` returns entries ordered by `enqueuedAt` ascending, ties by `entryId` ascending, `afterEnqueuedAt` exclusive. The confirmation relies on it; there is no assumption left and no fallback that reads more entries.
2. **No per-till query** on sales: `salesCount` and `salesGross` come from paging `listByStatus('COMPLETED')` and reading bodies (E4 has no filter by `tillId`). Acceptable for a shift of a few thousand sales; a `tillId` column would be a spec update of E4.
3. **Currency and minor digits** come from the catalogue cache of P01 (the country profile record), which P09 reads through the context; before the first sync no till can be opened (`NO_REPLICA`).
4. **`SALE_TILL_CLOSED`** is a refusal that P10 and P01 must make; P10 owns the call (this change exports `assertTillOpen(repos, tillId)`).
5. **`TILL_EVENT` key parts** need the event log entry's `seq`, so each event is written with `recordUploadedEventIn` of P01 (extended for this).
6. **The format helper.** Resolved by S-1 amendment A-14: P01 owns `formatDecimal`; this change deletes the `payments/format.ts` ownership and imports the P01 export.
7. **The SQLite wiring.** Resolved by S-1 amendment A-10: E4 pre-creates `packages/store-sqlite/src/adapter/repositories.ts`; this change replaces only `repositories/till.sqlite.ts` and edits no adapter file.

8. **What the build found (2026-12-16).** (a) `closeTillSession` reads the sales of the terminal by status (`DRAFT`, `COMPLETED`), page by page of 200, and takes `tillId` and `totals.gross` from the sale body; P10 must write both into the body it completes. (b) New domain codes: `SALE_TILL_CLOSED` (`assertTillOpen`) and `TILL_NOT_CLOSED` (`closeConfirmation` of an open till). (c) The domain check of a closed till on a movement is also enforced by the store, so a mutation of the domain check alone survives and the store layer (conformance block and trigger test) is what catches it. (d) The wipe of the SQLite store had to treat `till_movement` like `event_log` (drop and restore its append-only triggers, reset its sequence): integrator edit of `adapter/wipe.ts`, with the registration of the `till` conformance block, the `test:conformance` pattern, four store tests that expected the till stub or the old schema numbers, and two test paths added to the ownership of L8. (e) The screens reuse `CheckoutStrings` and `TrapFocusDirective` of the checkout feature (read-only imports). (f) `README.md` of the feature lists what P10 and P11 must call.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P09-1 | Reason codes (cash movement and variance) | The lists of D4 and D5 | Constants or tenant data |
| OQ-P09-2 | One till per operator or shared | Shared by the terminal, operator recorded on every movement and on the close | An operator check in `TillContext` |
| OQ-P09-3 | "Unsynced" for the provisional flag | Any entry up to the close time not at level 2 | Per-till keys (needs an E4 query) |
| OQ-P09-4 | Float and amount ceiling | 99,999,999 | Constant |
| OQ-P09-5 | Suspended sales at close | Do not block | Block or reassign |
| OQ-P09-6 | Format helper location | Resolved by A-14: one copy in P01, imported | None |
| OQ-P09-7 | Negative drawer | Refused | Allowed with a flag |
