# Steps 6.3, 7.2 and 9 leftovers

- Date: 2026-12-22
- Change: pos-terminal-tender-and-receipts
- Agent: cc-pos-agent, lane par-ver (worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, head `4d2594d`)
- Two specs added in this lane sit in folders owned by other lanes (`features/checkout/` L7, `features/receipt/` L8): new files only, no edit of an existing file.
- Machine: shared with the three other parallel lanes; load average 55 to 75 during the runs. Node 22.22.3.

## Commands Executed
`npm run test:unit --workspace @cc-suit/pos-core` (61 suites; 913 of 914 passed; the one failure is the load-dependent `search.test.ts`, which passes alone, see the P01 report); `npm run test:conformance --workspace @cc-suit/store-sqlite` (78 passed); `npm run terminal:test` (53 files, 508 passed); mutation runs below.

## 6.3 Still blocked
The tender half runs on the Node SQLite adapter (`payments-200.sqlite.test.ts`, passing: 200 sales, tenders, till movements, restart). The document half cannot: `fiscal-journal.sqlite.ts` is the `NOT_IMPLEMENTED` stub of P24, and the sentinel test in that file fails the day it exists. 6.3 stays open.

## 7.2 Mutation spot checks by hand
| # | Named mutation | Mutation made | Run | Result |
|---|---|---|---|---|
| 1 | print before the journal response | in `receipt.service.ts` `load`, accept a sale that is not `COMPLETED` (a sale is completed only after the journal answered) | `ng test` of `features/receipt` | **SURVIVED** (7 passed): no test said that a sale awaiting its document is refused. Test added (`4d2594d`, `receipt/receipt-load-guard.spec.ts`: `load` of a draft ends in `ERROR`); with the mutant it fails (1 of 8), restored it passes (8 of 8) |
| 1b | same rule, pos-core side | drop the `RECEIPT_NO_DOCUMENT` guard in `reprint.ts` | `src/receipt/reprint` | killed: 1 failed |
| 2 | rebuild the draft on retry | `held ?? openRequest(...)` to always `openRequest(...)` in `request-document.ts` | `src/payments/request-document` | killed: 1 failed ("sends the same document, issuedAt included, after NO_INSTANCE, with one journal entry and one document") |
| 3 | complete on `MISMATCH` | drop the `BLOCKED_MISMATCH` return | `src/payments/request-document` | killed: 2 failed |
| 4 | drop the audit write of a reprint | remove the `RECEIPT_REPRINTED` event append in `reprint.ts` | `src/receipt/reprint` | killed: 2 failed |
| 5 | card reference without the guard | `storableReference` returns the text without `containsCardData` in `capture.ts` | `src/payments/capture` | killed: 1 failed ("drops a card-like reference that an adapter returns, before the repository sees it") |
All restored; `git status` clean after each. `requestDocument` never prints (its own comment says so); printing is the receipt service, so the named mutant 1 lives there.

## 9 State and runs
- 9.1 Baseline: temporary store folders `p02-*`: 0; `schema_migrations` of a fresh store: table absent (0 rows).
- 9.2 pos-core: 913 passed, 1 failed (load-dependent timing test, passes alone twice), 0 skipped.
- 9.5 `verify:fast` run as components, not as a chain; exit codes and the reason of each red one in the P02 report.
- 9.6 After the runs: 0 `p02-*` folders, no leftover process, `vendor/**` equal to `par/base`. One difference from the baseline (26 generated `.js` files of the root unit run) was removed; `git status` clean.
- 9.8 left open (depends on 9.5 and on the pos-core timing failure as the lane applies it).

## Outcome
- Step 9 status: OPEN (6.3, 9.5, 9.8 open).
- Tasks ticked: 7.2, 9.1, 9.2, 9.6. Open: 6.3 (blocked, P24), 9.5, 9.8.
- Defects found: none in production code. One missing test, added.
