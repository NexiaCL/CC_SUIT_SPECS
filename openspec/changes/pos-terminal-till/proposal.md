# POS terminal till (P09): open, close, cash in and out, blind close, variance, provisional close

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P09 of `architecture.md`. Roadmap increment 2.5 (till operations and reconciliation). Acceptance criterion 5, risk R5 (till variance), R-9 (till reconciliation view with P19).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.5 (first acceptance test: blind close and variance limit).
- **Wave**: 2. Lane L8 (first of P09, P10, P11).
- **Depends on**: P01 (permissions, `recordUploadedEventIn`, `TillContext`, `ApprovalRequester`, and the shared amount formatter `formatDecimal`, S-1 amendment A-14), P02 (SQLite adapter and runner), E4 (`TillRepository`, `UploadQueueRepository`), E5 (`TILL_EVENT` kind). Soft: P06 provides the operator and the approvals in wave 3.
- **Depended on by**: P10 (cash movements per tender, `tillId` on sales), P11, P19 (till report), P23 (criterion 5).
- **Frozen inputs** (consumed, never edited):
  - `@cc-suit/pos-core` `formatDecimal(amount, minorDigits, locale)` and `packages/pos-core/conformance/sale/format-vectors.json` (P01, amendment A-14).
  - `openspec/changes/pos-terminal-store-contract` (E4): `TillRepository` (`openTill`, `getOpenTill`, `getTill`, `appendMovement`, `listMovements`, `closeTill`), `TillSession`, `TillMovement` (kind `^[A-Z][A-Z0-9_]{1,31}$`, signed decimal amount), `TILL_ALREADY_OPEN`, `TILL_NOT_FOUND`, `TILL_CLOSED`, `UploadQueueRepository.list` (order `enqueuedAt` ascending, ties by `entryId`, `afterEnqueuedAt` exclusive, S-1 amendment A-7) and `counts`, `EventLogRepository`, areas (till 300 to 399).
  - `openspec/changes/pos-sync-upload-contract` (E5): kind `TILL_EVENT`, key parts (event log `seq` and `eventId`).
  - `openspec/changes/pos-terminal-store-contract` (E4) device ports: none used.
  - Same-repo changes of earlier waves: `pos-terminal-sale-domain` (P01: `evaluatePermission`, `Permission` list, `DEFAULT_POLICY_TABLE`, `recordUploadedEventIn`, `TillContext`, `ApprovalRequester`, `OperatorContext` and their defaults), `pos-terminal-local-store-sqlite` (P02: runner, driver, conformance run).
- **Owned paths** (lane L8, `parallel-plan.md` section 6): `packages/pos-core/src/till/**`, `apps/terminal/src/app/features/till/**`, `packages/store-sqlite/src/repositories/till.sqlite.ts` (replaces the E4 stub in place; `src/adapter/repositories.ts` is pre-created by E4, never edited, amendment A-10), `packages/store-sqlite/src/migrations/till/**` (this change uses 300 to 319; P10 uses 320 to 339), and the i18n key `till`. `packages/pos-core/src/payments/format.ts` is NOT owned here: `formatDecimal` is owned by P01 (`packages/pos-core/src/checkout/format.ts`, amendment A-14).

## Why

Cash is where money leaks. The roadmap asks for a till that opens with a float, records cash in and out, closes blind (the cashier counts without seeing the expected amount), limits the variance a cashier may leave without a supervisor, marks a close as provisional while its data has not reached the cloud, and never changes a closed till's totals afterwards. All of it must work with no connection.

## What Changes

- **Till domain** (`pos-core/src/till`): open with a float, cash movements with permission and limit checks, the expected-cash formula, close with a counted amount, variance, reason codes, supervisor approval above the limit, the frozen close snapshot (totals by tender method, sales count, gross total), refusal to close with a sale in progress, `TillContext` provider.
- **Provisional close**: derived from the upload queue and the close time, with the confirmation state computed on demand (no mutation of a closed till).
- **Screens** (`features/till`): open, status, cash in and out dialog, close wizard (blind count, variance, reason, approval), summary; keyboard-first, accessible, `till.*` strings.
- **SQLite**: `till.sqlite.ts`, migrations `till/300-till-session.sql` and `301-till-movement.sql` with an open-till uniqueness index and append-only triggers, conformance run of the `till` block.
- **Events**: `TILL_OPENED`, `TILL_CASH_MOVEMENT`, `TILL_CLOSED` as `TILL_EVENT` uploads, written in the same transaction as the change.

No tender or receipt (P10), no returns (P11), no till report view (P19), no cloud report (P20), no denomination counter, no safe drop automation.

## Capabilities

### New Capabilities

- `till-domain`: open, movements, expected cash, variance, limits, approvals, close snapshot.
- `till-provisional-close`: the derived confirmation state.
- `till-screens`: the terminal feature.
- `till-sqlite-repository`: tables, constraints, conformance.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `pos-core/src/till` is pure (ports injected).
- A till is the terminal's; a signed-in operator is recorded on every movement and on the close (OQ-P09-2).

## Open questions and findings (defaults in `design.md`)

OQ-P09-1 reason codes; OQ-P09-2 a shared till between operators; OQ-P09-3 the definition of "unsynced"; OQ-P09-4 float and amount ceilings; OQ-P09-5 sales in progress at close.
Findings resolved by S-1 amendments (A-7, A-10, A-14) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
