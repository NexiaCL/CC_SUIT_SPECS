# Design: POS terminal reporting views (P19)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L15, wave 4. Sources: `docs/pos-platform/04-roadmap.md` section 6 (increment 2.8, criteria 5 and 7, R5), `docs/pos-platform/02-technical-architecture.md` sections 6.2, 6.5 (queue and quarantine), 6.8 (R-9 till reconciliation), 8.5 (approvals listed in a report at reconnection), `architecture.md` (R-9, "Reporting views"), P09 design D5 and D6, P06 design D7, P01 design D9. Numbers marked placeholder are not recommendations. Tax statements: none.

## Context

Everything a report needs is already stored by earlier changes: the frozen `closeBody` of a closed till (P09), the till events and the `APPROVAL_GRANTED` events (event log and queue), the queue states, the journal, and the status functions of the identity, operator and replica changes. E4 has no "list all tills" and no "list events by type", so the till list is built from the event log. This change reads and presents; it never changes a till, a sale or a queue entry.

## Goals / Non-goals

**Goals**
- A supervisor sees every till of the last month with its frozen numbers and an honest integrity check, offline.
- One screen says what needs a person now.
- A report that disagrees with the stored sales says so instead of hiding it.

**Non-goals**
- Cloud reports (P20), export to a file, charts, scheduled reports, other terminals' data, correcting a till, resolving a quarantined item (P14), annulling a document (Phase 2S).

## Decisions

### D1. Layout

`packages/pos-core/src/reporting/`: `till-list.ts`, `till-report.ts`, `variance.ts`, `reconciliation.ts`, `sync-report.ts`, `attention.ts`, `slip.ts`, `slip-print.ts`, `event-scan.ts`, `errors.ts`, `json.ts` (defensive readers of stored bodies). `apps/terminal/src/app/features/reports/`: routes `tills`, `variance`, `sync` and their pages. `apps/terminal/src/app/features/supervisor/`: the attention page. Strings `reports.*` and `supervisor.*`.

### D2. Finding the tills (OQ-P19-1)

`scanEvents(eventLog, { sinceIso, types })` finds the first sequence whose `at` is at or after `sinceIso` by binary search over `readFrom(mid, 1)` (events are appended in time order; a clock jump backwards makes the search approximate, and the scan starts one page (500 entries) earlier to cover it), then reads forward in pages of 500 and returns the entries whose `type` is in `types`. The default lookback is 31 days (`reportLookbackDays`, placeholder). The till list is the set of `tillId` of `TILL_OPENED` and `TILL_CLOSED` entries in that window, each resolved with `TillRepository.getTill(tillId)` (the authoritative record). A till that was opened before the window and closed inside it appears from its `TILL_CLOSED`. A `tillId` that the store does not know (a restored database) is listed as `MISSING_LOCALLY` with the event's numbers. Cost: one binary search (about 17 reads for 100,000 events) plus a forward scan of the window; the test measures 100,000 generated events in under 2,000 ms on the reference machine (placeholder bound against a quadratic scan).

### D3. Till report row

```ts
interface TillReportRow {
  tillId; terminalId; operatorId; openedAt; closedAt: IsoTimestamp | null; state: 'OPEN' | 'CLOSED' | 'MISSING_LOCALLY';
  floatAmount; expectedCash: string | null; countedCash: string | null; variance: string | null;       // from closeBody; null while open
  reasonCode: string | null; approval: { approvalId; approverId } | null;
  provisionalAtClose: boolean | null; confirmationNow: 'CONFIRMED' | 'PROVISIONAL' | 'ATTENTION' | null;   // closeConfirmation of P09, derived now
  salesCount; salesGross: string; totalsByKind: Record<string, string>; movementCount;                     // from closeBody for a closed till, computed for an open one
  integrity: { storedSalesCount: number; storedSalesGross: string; matches: boolean } | null;               // D4
}
```
A closed till's numbers are **copied from `closeBody`**, never recomputed; an open till's numbers are computed from its movements and sales (read-only). Expected cash and variance are only in a row when the viewer has `report.till` (a viewer without it never gets the row, D6).

### D4. Integrity check

For a closed till the report also recomputes `storedSalesCount` and `storedSalesGross` from the completed sales whose body `tillId` equals the till and whose `kind` is `SALE` (returns are counted separately: `returnsCount`, `returnsGross`), and shows `matches` when they equal `closeBody.salesCount` and `salesGross`. **The rule of the close (found in the build, 2026-12-24):** `closeTillSession` of P09 counts every completed record of the till into `salesCount` and `salesGross`, with no filter on `kind`, so a `RETURN` record (P11, positive total, A-28) is part of the closed figures. `matches` therefore compares `closeBody` with the sum of the `SALE` and `RETURN` records (`recordedCount`, `recordedGross`); the row still shows `storedSalesCount` and `storedSalesGross` for `SALE` only and `returnsCount` and `returnsGross` apart. When P09 later filters the close by `kind`, only that comparison changes (finding for P09, named in the report). A mismatch is shown in the row with the text `reports.integrity.mismatch`, never hidden, and is an attention item (D7). This is the terminal's form of the roadmap acceptance test "totals equal the sum of stored sales for the same scope". Worked example (test data): a shift of 4 sales of gross 50,000, 40,000, 30,000 and 20,000 closes with `salesCount` 4 and `salesGross` 140,000; the check recomputes 4 and 140,000. If a completed sale of 10,000 is inserted by a test directly into the store for the closed till, the check shows `storedSalesCount` 5, `storedSalesGross` 150,000 and `matches` false while `closeBody` is unchanged.

### D5. Variance summary

`varianceSummary(rows, period)` over the closed tills of the period (a day, a week or the lookback): closes, exact (variance 0), short (negative), over (positive), the sum of short amounts, the sum of over amounts, the net variance, the largest absolute variance, the number of closes that needed an approval, and a table by closing operator with the same counters. All amounts are decimal strings added with `Decimal`. A close with a null variance (a till still open) is excluded and counted as `open`. Example (test data): variances `-500`, `0`, `-1,500` (approved), `+1,500` (approved) give closes 4, exact 1, short 2, over 1, sum short `-2000`, sum over `1500`, net `-500`, largest 1,500, approvals 2.

### D6. Permissions

The reports routes need `report.till` (tills, variance, expected cash) or `report.sync` (sync and offline report); the supervisor page needs either. `evaluatePermission` (P01) gives `ALLOW`, or `REQUIRES_APPROVAL` with a supervisor PIN through the `ApprovalRequester` for a limited time (the approval is single-use and unlocks the page once, 300 s, P06), or `DENY`. A cashier sees their own open till's movements on the till screen (P09) and nothing here. Reading is audited only for printing (D8).

### D7. Sync and offline report

`syncReport(deps)` returns, all read-only: queue `counts()` (`pending`, `inFlight`, `awaitingCloud`, `quarantined`, `acknowledged`), `oldestPendingAt` and its age in seconds, the first 100 quarantined entries (entry id, kind, key, `quarantineReason` split into origin and code, `enqueuedAt`), the number and age of entries at level 1, `FiscalJournalRepository.listUnanswered()` (it returns both unanswered states, A-6; the report splits the count by the entry `state`: `requested` and `inDoubt`, with the oldest `requestedAt` of each, the oldest `inDoubtAt` and the `inDoubtReason` codes with their counts, never a body), the offline approvals of the lookback (events `APPROVAL_GRANTED` with `payload.scope` `OFFLINE`: time, approver, requester, permission, context, amount or percent, sale id), the replica status (P03), the lease (P04), the operator snapshot state (P06), the credential status (P04) and, **when present**, the offline periods: events of type `CONNECTIVITY_CHANGED` with `payload {from, to}` give the periods spent offline from the branch server and from the cloud (the `from` and `to` are the K9 states `S0` to `S5` of `deriveState` in `sync-core/src/hint/connectivity-state.ts`: the branch server is reachable in `S0` and `S1` and not in `S2` and `S3`, the cloud is reachable in `S0`, `S2` and `S4` and not in `S1`, `S3` and `S5`; `S4` and `S5` are a terminal with no branch server, which has no branch periods; found in the build) (OQ-P19-3, decided by the S-3 pass: P18 writes the event-log entry `CONNECTIVITY_CHANGED` `{from, to}` on every connectivity state change and P14 writes the sync-side entries; this change only reads them; the text `reports.offline.notRecorded` is the fallback only when no such event exists in the lookback). "Unsynced sales of a till" (`reconciliation(tillId)`): the sale key strings of the till's completed sales are computed (P01 `saleKeyString`), the queue is read by state (`PENDING` level 0, `PENDING` level 1, `IN_FLIGHT`, `QUARANTINED`, each page of 200 up to 5 pages) and matched, giving `notInCloud` (levels below 2), `notAtBranch` (level 0), `quarantined` for that till. This is the R-9 reconciliation view: after a terminal loss it shows what was never acknowledged.

### D8. Attention view and thresholds

`attentionItems(deps)` returns items `{ code, severity: 'HIGH' | 'MEDIUM' | 'INFO', count, detail }`:

| Code | Severity | Rule (placeholders in brackets) |
|---|---|---|
| `QUARANTINED_ITEMS` | HIGH | any quarantined entry |
| `SALE_AWAITING_DOCUMENT` | HIGH | any sale in `AWAITING_DOCUMENT` (P10 outcomes) |
| `JOURNAL_IN_DOUBT` | HIGH | any journal entry whose `state` is `IN_DOUBT` (explicit state set by P24 with `markInDoubt` at the bounded-wait expiry, S-1 amendment A-6; the detail shows `inDoubtReason` and `inDoubtAt`, not derived from age) |
| `JOURNAL_UNANSWERED` | HIGH | a journal entry in state `REQUESTED` older than [5 minutes] (a request still waiting, not yet marked in doubt) |
| `TILL_INTEGRITY_MISMATCH` | HIGH | D4 mismatch in the lookback |
| `TILL_CLOSE_ATTENTION` | HIGH | a close whose derived state is `ATTENTION` |
| `SIGNING_PAIR_SUSPECTED` | HIGH | any `SIGN_PAIR_SUSPECTED` event in the lookback (two documents may exist for one sale key, P25) |
| `SIGNING_UNCHECKED` | MEDIUM | any `SIGN_UNCHECKED` event in the lookback (a fallback signed with the registry unreachable, P25) |
| `SIGNING_NOT_REGISTERED` | MEDIUM | a local or standby target flagged `NOT_REGISTERED` or a registration `EXPIRED` or `REVOKED` (P25) |
| `OLD_PENDING` | MEDIUM | oldest pending entry older than [15 minutes] |
| `TILL_CLOSE_PROVISIONAL` | MEDIUM | a provisional close not yet confirmed |
| `LEASE_EXPIRING` | MEDIUM | lease state `EXPIRING` or `EXPIRED` |
| `SNAPSHOT_EXPIRING` | MEDIUM | operator snapshot `EXPIRING` or `EXPIRED` |
| `CREDENTIAL_EXPIRING` | MEDIUM | credential `EXPIRING` or `EXPIRED` |
| `REPLICA_STALE` | MEDIUM | replica level `WARN` or `BLOCK` |
| `UPDATE_REQUIRED` | INFO | a 426 outcome (P03) or an unsupported port version (P24) |
| `OFFLINE_APPROVALS` | INFO | offline approvals in the last 24 hours (count) |
Sorted by severity then code. A count of zero omits the item. The view shows the signing level (N0 or N1) and the instance in use from P24 and P25 when those changes provide them; it never shows N2.

### D9. Screens and printing

`reports/tills` (list with state, variance and confirmation labels, integrity text; Enter opens the detail; the detail shows every number of the row and the movement list; `P` prints the till slip), `reports/variance` (period selector with the keys `D`, `W`, `M`, the table), `reports/sync` (the sections of D7 with counts, links to the quarantine view of P14 by route when it exists, a refresh button, a loading state, an error with retry). `supervisor` (the attention list, Enter on an item opens its detail or the report that explains it). Keyboard-first, `role="table"` semantics, live announcements on refresh, no colour-only severity (icon and text), disabled buttons while a request runs.
**The till slip** (`renderTillSlip(row, labels, { columns })` in `reporting/slip.ts`) builds ESC/POS bytes with the same minimal command set as the receipt (`1B 40`, `1B 74 13`, text encoded with `encodeCp858` of P10, feed, `1D 56 42 00`): header, till and operator, opened and closed times, float, movements by kind, expected, counted, variance, reason, approver, state at close, a line `PROVISIONAL` when applicable. The command constants repeat those of P10's `escpos.ts` (flagged). Printing writes an `AUDIT_EVENT` `TILL_SLIP_PRINTED` `{ tillId, operatorId }` first (P01 `recordUploadedEvent`); a failed audit write refuses to print. A slip printed for a blind operator after their own close contains the variance (they have seen it) but never the expected cash unless they hold `till.close.review`.

### D10. End-to-end specs (written by P23, listed here)

`till-list-and-detail`, `variance-summary`, `sync-report-with-quarantine`, `supervisor-attention-list`, `till-slip-print`, `report-denied-for-cashier`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| The till list misses a till | Incomplete report | Authoritative `getTill`, `MISSING_LOCALLY` marker, scan starts a page early |
| A report recomputes a closed till and shows other numbers | Loss of trust | Closed numbers are copied from `closeBody`; recomputation is only the integrity check (D3, D4) |
| Expected cash shown to a blind cashier | Defeats blind close | Permission check, absent from the row (D6) |
| Slow scan on a big log | Frozen screen | Binary search, paging, the 2,000 ms test, a loading state |
| Offline periods not recorded | An empty section | P18 writes `CONNECTIVITY_CHANGED`; honest text only when no event exists |
| Reports used to edit data | Integrity | Read-only functions; a test spies for write calls |

## Resolved by S-1 amendments and remaining notes

1. **No list of tills and no event query by type in E4.** The till list is built from the event log by a time search (D2). A `listTills({since})` in E4 would replace it.
2. **Connectivity events.** Decision of the S-3 pass: P18 writes the event-log entry `CONNECTIVITY_CHANGED` `{from, to}` on every connectivity state change and P14 writes the sync-side entries; this change reads them. The "not recorded" text stays only as the fallback when no event exists in the lookback.
3. **In-doubt state.** Resolved by S-1 amendment A-6: `IN_DOUBT` is an explicit E4 journal state (`inDoubtAt`, `inDoubtReason`), so the attention table reads it from `listUnanswered()` and does not infer it from age. The signing level and instance data of P24 and P25 are read through functions those changes export; their names are fixed when those specs are merged (this change is last in the lane, after them).
4. **A quarantine view** is P14's (group B); this report links to its route when it exists and shows the list read-only.
5. **P20 and the cloud** hold the other half of the reports (daily sales by store and tender, fiscal status); no number here claims to be the cloud's.
6. **The slip's command constants** repeat P10's (different lane) and the terminal has no `escpos` shared module outside the receipt area.
5. **Amount formatter.** Resolved by S-1 amendment A-14: slips and screens import `formatDecimal` from `@cc-suit/pos-core` (P01); no formatter here.

## Build notes (2026-12-24, found while building; the artifacts above already say it)

1. **D4**: `matches` compares `closeBody` with `SALE` plus `RETURN` records, because `closeTillSession` (P09) counts every completed record of the till. Finding for P09 and P11: if the close should count `SALE` only, filter by `kind` in `closing.ts` and change one comparison in `integrityOf`.
2. **D3**: the row has `closedBy`; the expected cash of an open till stays null (it is not shown before the close); `includeCash` false (a viewer without `report.till`) nulls `expectedCash` and `variance`.
3. **D5**: `periodWindow(key, nowIso)` gives the windows of `D` (1 day), `W` (7) and `M` (31); the end is the instant plus one millisecond because the end is exclusive.
4. **D7**: `syncReport` returns sections `{ ok: true, ... } | { ok: false, error }`; the replica status, the lease, the snapshot and the credential come through `readStateLines`; offline periods use the K9 mapping of D7; a period that began before the lookback has no recorded start and is not listed.
5. **D8**: `attentionItems` returns `{ items, errors, signing }`: a source that fails is named in `errors` (`queue`, `sales`, `journal`, `tills`, `events`, `state`, `signing`) and the other items stay; the signing client enters as the plain `SigningInput` (`level`, `instanceKind`, `updateRequired`, `registrations`) so pos-core imports nothing from `fiscal-client`; the terminal reads it from the optional token `REPORT_SIGNING`, which `supervisor.providers.ts` does not provide yet (the P24 and P25 wiring is open), so `SIGNING_NOT_REGISTERED` and the signing level wait for it. The signing events are read from the event log by their own type (`SIGN_PAIR_SUSPECTED`, `SIGN_UNCHECKED`) with `payload.signingKey`: this is the assumed shape of what the app will write through `recordEvent`; confirm when that wiring is built. `OLD_PENDING` counts the level-0 entries when the oldest is older than the threshold; `UPDATE_REQUIRED` comes from the replica status flag or the signing input.
6. **D9**: `printTillSlip` (`slip-print.ts`) needs `report.till` or that the actor closed the till; the expected cash is printed only when the actor holds `till.close.review`. `/reports` shows the till list itself (no redirect, so the shell route spec keeps its URL). Times on the pages and on the slip use the offset of the terminal (`utcOffsetMinutes`, as the receipt feature). Entries `nav.reports` and `nav.supervisor` are added to both catalogues (the key `nav` is outside the `jsonKeys` of L15, an ownership gap named in the report).

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P19-1 | Lookback and how tills are found | 31 days, from the event log | An E4 `listTills` |
| OQ-P19-2 | Attention thresholds | 5 minutes, 15 minutes | Constants |
| OQ-P19-3 | Offline periods | From `CONNECTIVITY_CHANGED` events written by P18 (decided) | Another source |
| OQ-P19-4 | Who sees expected cash | `report.till` holders | A separate permission |
| OQ-P19-5 | Slip layout | Plain text lines at 48 or 32 columns | A template |
| OQ-P19-6 | Approval to open a report | Single-use approval allowed | Role only |
