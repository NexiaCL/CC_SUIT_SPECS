# POS terminal reporting views (P19): till, sync and offline, variance

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P19 of `architecture.md`. Roadmap increment 2.8 (minimal reporting and audit views, terminal side). Risk R-9 (till reconciliation view), roadmap criterion 7 (offline approvals report on reconnection), criterion 5 (till totals frozen).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.8 (first acceptance test: totals equal the sum of stored sales for the same scope). The cloud reports (daily sales by store and tender, fiscal number and submission status, the cloud sync report) are P20.
- **Wave**: 4. Lane L15 (last of P24, P25, P19).
- **Depends on**: P09 (till bodies and movements), P14 (sync status, quarantine view and the sync-side event-log entries it writes, group B), P18 (writes the event-log entry `CONNECTIVITY_CHANGED` `{from, to}` on every connectivity state change, decision of the S-3 pass), P01 (`formatDecimal`, S-1 amendment A-14), P06 (approval events, snapshot state), P04 (lease), P03 (replica status), P24 and P25 (in-doubt and level information, earlier in the lane), E4, E5.
- **Depended on by**: P23 (acceptance).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-terminal-store-contract` (E4): `TillRepository.getTill`, `listMovements`, `SaleRepository.listByStatus`, `EventLogRepository.readFrom`, `lastSeq`, `UploadQueueRepository.counts`, `oldestPendingAt`, `list`, `FiscalJournalRepository.listUnanswered` (returns both unanswered states, oldest `requestedAt` first) and the entry fields `state` (`REQUESTED` | `IN_DOUBT` | `ANSWERED`), `inDoubtAt`, `inDoubtReason` (S-1 amendment A-6), `PrinterPort`, `ClockPort`.
  - `openspec/changes/pos-sync-upload-contract` (E5): ack level names, quarantine reason format `<origin>:<CODE>` (D7), kinds.
  - Same-repo changes: `pos-terminal-till` (P09: `closeBody` version 1, `closeConfirmation`, movement kinds, event types `TILL_OPENED`, `TILL_CASH_MOVEMENT`, `TILL_CLOSED`), `pos-terminal-operators-offline-credentials` (P06: event `APPROVAL_GRANTED` with `scope`, `snapshotState`), `pos-terminal-enrolment-and-identity` (P04: `evaluateLease`, `credentialStatus`), `pos-sync-replica-client` (P03: `ReplicaStatusService`), `pos-terminal-tender-and-receipts` (P10: `encodeCp858`, `PrinterPort` usage), `pos-terminal-sale-domain` (P01: `evaluatePermission`, `report.till` and `report.sync`, `OperatorContext`), `pos-terminal-signing-journal-client` and `pos-terminal-failover-client` (P24, P25: in-doubt and level data). P14 (`pos-terminal-sync-up`, group B, written in parallel) is named for the quarantine view and its sync-side events, and P18 for `CONNECTIVITY_CHANGED`; neither is an S-1 contract, and this change only reads what they write. Amounts are formatted with `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (P01 owns it; this change keeps no formatter).
- **Owned paths** (lane L15, `parallel-plan.md` section 6): `packages/pos-core/src/reporting/**`, `apps/terminal/src/app/features/{reports,supervisor}/**`, the i18n keys `reports` and `supervisor`.

## Why

A supervisor must be able to answer, on the terminal and with no connection: how did the till close and who approved the variance, is anything stuck, what has not reached the cloud, and what was approved offline. R-9 says the till reconciliation view is part of the answer to a lost terminal database. The numbers must be the stored ones, and a report that disagrees with the stored sales must say so.

## What Changes

- **Till and variance reports** (`pos-core/src/reporting`): a list of tills in a lookback (31 days default) from the till events, each with the frozen close numbers, the derived confirmation state, an integrity check against the stored sales, and a variance summary by period and operator.
- **Sync and offline report**: queue counts and ages, quarantined items with their reasons, items awaiting the cloud, unanswered journal entries, offline approvals (`APPROVAL_GRANTED` with scope `OFFLINE`), replica, lease, snapshot and credential state, offline periods from the `CONNECTIVITY_CHANGED` events that P18 writes.
- **Till reconciliation**: sales of a till not yet in the cloud.
- **Supervisor attention view** (`features/supervisor`): one list of what needs a person, with severity.
- **Screens** (`features/reports`, `features/supervisor`): tills, variance, sync and offline, till slip printing; keyboard-first; permission `report.till` and `report.sync`.

No cloud report (P20), no editing of any record, no export file, no chart, no data from other terminals.

## Capabilities

### New Capabilities

- `till-report-and-variance`: till list, integrity check, reconciliation, variance summary.
- `sync-and-offline-report`: queue, quarantine, journal, approvals, state lines, offline periods.
- `supervisor-attention-view`: the list of attention items.
- `report-screens-and-print`: screens, permissions, the till slip.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. The reporting functions are pure over repositories and read only.
- Reports read stored data; nothing here writes a record except the audit event of a printed till slip (`AUDIT_EVENT` `TILL_SLIP_PRINTED`).

## Open questions and findings (defaults in `design.md`)

OQ-P19-1 lookback and the way the till list is found; OQ-P19-2 attention thresholds; OQ-P19-3 offline periods source (decided: P18 writes `CONNECTIVITY_CHANGED`); OQ-P19-4 who may see expected cash; OQ-P19-5 the slip format.
Findings resolved by S-1 amendments (A-6, A-14), the connectivity-event decision of the S-3 pass, and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
