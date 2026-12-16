# Unit tests and state verification (sections 5 to 8, 10 to 12)

Date: 2026-12-15. Node 22.22.3. Lane L7, worktree `.factory-worktrees/027-L7/CC_SUIT_POS`, head `b3b014f` plus one README commit.

## Results

| Check | Result |
|---|---|
| `npm run test:ng` in `apps/terminal` | 32 files, 303 tests passed, 0 skipped |
| `tsc --noEmit -p tsconfig.json` | no error |
| ESLint (boundaries config) on `features/checkout` | no error |
| `npm run terminal:build` and `check:terminal-build` | ok; search of `dist/terminal/browser`: 0 hits for `completeWithTestSigner`, `createTestSigner`, `offline-script`, `bulkCatalogueRecords`, `drain-entries`, `features/checkout/testing` |
| `npm run test:slow --workspace @cc-suit/store-sqlite` (8.3) | N/A: the package has no `test:slow` script; the SQLite run does not exist yet (see below) |
| `npm run verify:fast` (8.4) | not run as a whole; typecheck, lint of the feature and the terminal tests above were |

## Speed (5.2), on the reference machine, not a requirement

50,000 presentations and 100,000 price entries, 200 scans (sales of 100 lines because a sale holds at most 172):

| Store | p50 | p95 | max |
|---|---|---|---|
| in memory | 8.9 ms | 11.2 ms | 68.6 ms |
| in memory, each write slowed by 10 ms | 13.4 ms | 15.8 ms | 16.9 ms |

## The 200 offline sales (5.3, 5.4)

In memory: about 10 s (budget 60 s). 200 `COMPLETED` sales with sequences 1 to 200, 200 `sale.completed` events with a valid chain and
no `UNKNOWN_CODE_SCANNED`, 200 `SALE` entries `PENDING` at level 0 with 200 distinct keys, 66 sales with a scale line, 20 with a manual discount
(4 approved), 28 with a voided line, `0.750000` for the butter 3 x 250 g sale, 200 `MATCH`, 0 calls of `fetch`. Drain through the reference
driver into the reference server: 200 `ACCEPTED`, a second drain 200 `ALREADY_KNOWN`, 200 stored `SALE` items, high-water mark 200. Run in two
halves on the same store (a new session after sale 100) the counts are the same.

## Mutation spot checks (6.1, 7.3), by hand, the file restored each time

| Mutation | Caught by |
|---|---|
| a line published before the write (`saleState.set` before `saveSale`) | 2 tests |
| the FIFO queue dropped (`work()` instead of the chain) | 1 test, added for it: it survived the suite before |
| the gate blocks a sale in progress | 1 test |
| the prefix accepted on a price-embedded code | 1 test |
| the unknown-code event dropped | 1 test |

## Findings

1. The first version of the 200-sale run passed with 66 `UNKNOWN_CODE_SCANNED` events: the catalogue lacked the scale records, so no weighted line was ever added. The test now asserts 0 unknown codes and 66 scale lines.
2. A wait written with microtasks starved the timer of the slowed store and hung a test run for two hours. The wait now yields to timers and fails at a deadline.
3. The service has no discount command: the run applies `applyManualDiscount` in the domain and goes to tender through the domain for those 20 sales.
4. The queue entries of a run need distinct times or the server sees the sequences out of order (`ACCEPTED_WITH_GAP`): the clock moves 5 s per sale.
5. The sync contract and the signing key need UUID identities: the run uses the ones of the conformance fixtures; the catalogue fixture takes the tenant as a parameter.

## Open (needs another lane or a decision)

- **5.5 on SQLite.** `tender.sqlite.ts` and `fiscal-journal.sqlite.ts` are stubs of other lanes (till and tender, signing journal): the 200-sale run needs both. The adapter and the runner load (`jiti`, `node:sqlite` cannot be bundled by the test runner); the draft is kept outside the repository. To do when those two repositories exist.
- **Lane ownership (12.1).** `check-lane-ownership L7` reports 2 paths outside the lane: `apps/terminal/tsconfig.json` (aliases `@cc-suit/test-signer`) and `apps/terminal/tsconfig.app.json` (excludes `src/**/testing/**` so that node-only helpers do not enter the app compilation); `tsconfig.spec.json` also includes `testing/**`. All three are one-line changes of shared files.
- **7.2.** The table scenario to test for the three specs other than speed is not written.

## Playwright scenarios (10.1, written in P23, not run here)

`scan-adds-line`, `quantity-prefix`, `weighted-item-with-scale`, `weighted-item-typed`, `void-line-with-confirm`, `search-add`, `unknown-code-feedback`, `blocked-stale-replica`, `blocked-no-till`, `draft-recovery-after-reload`, `keyboard-only-sale-to-pay`, `scan-to-line-timing` (design D10). Traces must not hold the PIN or the credential.

## Curl (9.1)

N/A: the change adds no HTTP endpoint or server.

## Lane ownership (task 12.1, 2026-12-16)

`ownership.json` is forbidden for lanes, so the integrator added `apps/terminal/tsconfig.json`, `tsconfig.app.json` and `tsconfig.spec.json` to the L7 entry on `factory/027-phase2-pos-and-signing`. L7 merged that branch and the check passes:

```
node scripts/check-lane-ownership.mjs L7 --base factory/027-phase2-pos-and-signing
51 paths checked, 0 outside   (exit 0)
```

L7 and L5 were then merged into the integration branch with no conflicts; on it `npm run typecheck` is clean and the terminal suite passes (32 files, 303 tests).
