# Step 10 Report - Unit Tests and State Verification

- Date: 2026-12-22
- Change: pos-terminal-customer-facing-till
- Agent: Claude (Sonnet 5.5), main session

## Commands Executed
- `npm run terminal:test` (Node 22.22.3), before and after the change
- `npm run test:ng --workspace @cc-suit/terminal -- --include='<spec>'` for each new spec
- `npx tsc --noEmit -p apps/terminal/tsconfig.app.json`, `npx eslint apps/terminal/src/app/features/checkout apps/terminal/src/app/features/tender`
- `npm run check:i18n`, `check:secrets`, `check:no-key-deps`, `check:vendor`, `check:ownership`, `typecheck`, `lint`
- Seven by-hand mutations (below)

## Unit Test Results
- Baseline on `origin/qa` (077741f): 50 files, 505 tests, 0 failed.
- After the change: 57 files, 552 tests, 0 failed, 0 skipped (+7 files, +47 tests).
- New specs: `customer-view` (8), `customer-messages` (7), `customer-zone.component` (12), `idle-screen.component` (6), `customer-strings` (4), `checkout-page.customer` (9), `tender-page.customer` (1).
- Terminal typecheck and eslint on the changed folders: clean. `check:i18n`, `check:secrets`, `check:no-key-deps`: ok.
- Failures that are NOT from this change (same result on `qa` without it for `check:ownership`, checked with `git stash -u`; the others fail in files this change does not touch):
  - `npm run typecheck`: `services/sync` cannot find `@aws-sdk/client-ssm`.
  - `npm run lint`: 32 errors in `services/sync` and `replica-status-slot.component.spec.ts`.
  - `npm run check:ownership`: 1 failed (`packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts` is owned by L1 and L2).
  - `npm run check:vendor`: lists vendored `k2` files as gone from `CC_SUIT_ADMIN`.
- Note on method: the specs of the pure view, messages and page were seen failing before the code. The component specs of groups 3 and 4 and the pay-screen spec of group 6 were written before the code but their red run was not captured.

## Mutation Spot Check (9.3)
Each mutation made one spec fail; the file was restored after each.

| Mutation | Spec that failed |
|---|---|
| extra key in the customer view | `customer-view` allow-list |
| customer zone `aria-live="polite"` | `customer-zone.component` |
| `ReplicaStatusService` named in the zone source | `customer-zone.component` dependency test |
| `UNKNOWN_CODE` mapped to nothing | `checkout-page.customer` neutral text |
| cashier zone without `relative` | `checkout-page.customer` dialogs |
| confirm dialog `fixed` again | `checkout-page.customer` dialogs |
| pay total without `text-7xl` | `tender-page.customer` |

## Scenario Map (9.2)
Customer zone (`checkout-customer-zone`)

| Scenario | Test |
|---|---|
| Plain scan, Weighted item, Second line | `customer-view`, `customer-zone.component` (last line and total), `checkout-page.customer` (scanned line) |
| Quantity prefix | `customer-view` (prefix), `checkout-page.customer` (`3*`) |
| Line not saved | NOT tested directly: the zone reads only the saved sale, so a failed write leaves the view unchanged; no test forces a write error on the page |
| Line discount, Voided line | `customer-view`, `customer-zone.component` |
| Long cart, Reduced motion | `customer-zone.component` (scroll, cue with no animation class) |
| Contrast | `customer-zone.component` (palette tokens, light theme only; terminal has no dark theme, OQ-CF5) |
| Sizes | `customer-zone.component` (class to rem); computed sizes pending the E2E run |
| Cash payment, Card payment | `tender-page.customer` (sizes, no card data pattern) |
| Void confirmation open, Added line announced once | `checkout-page.customer` |
| Small till screen (1024 x 768, no scroll) | NOT tested: needs the real browser (group 12) |
| Missing key | `customer-strings`, `check:i18n` |

Shopper-safe messages (`checkout-shopper-safe-messages`)

| Scenario | Test |
|---|---|
| New field in the sale, Extra key in the view | `customer-view` |
| Selling offline | PARTIAL: the page has no offline indicator of its own (it lives in the shell status bar, outside this page); `checkout-page.customer` checks the zone is unchanged when the replica status goes to BLOCK |
| Stale replica with lines in the cart | as above (BLOCK level; the WARN level is not separately tested) |
| Dependency check | `customer-zone.component` static test |
| Unknown code, Product without a tax category, Neutral text clears | `checkout-page.customer` (unknown code and clearing), `customer-messages` (mapping of every key). The tax-category case is covered by the mapping, not by a page run with such a product |
| Replica too old, No till | `checkout-page.customer` (gate closed with `NO_TILL`; `REPLICA_TOO_OLD` is not run separately, both are gate reasons that the zone never reads) |
| Exhaustive mapping, Unknown key, Leak scan | `customer-messages` |
| Next shopper, Draft recovery at start | derived: the view is built from the sale and an empty sale shows idle (`checkout-page.customer` idle test). No page test opens a recovered draft |

Idle screen (`till-idle-brand-screen`)

| Scenario | Test |
|---|---|
| Page opens with no sale, Gate closed | `checkout-page.customer`, `idle-screen.component` |
| No logo configured, Image fails to load | `idle-screen.component` |
| First line | `checkout-page.customer` (scanned line replaces idle) |
| Back from a closed sale | derived (as Next shopper) |
| Scan from idle | `checkout-page.customer` (scans from the idle state) |
| Language en | `idle-screen.component` |

## State Verification
- There is no database in this change. State means the working tree and the in-memory store.
- `CC_SUIT_POS` working tree after the tests: only the intended files plus the user's own `apps/terminal/src/index.html` (CSP edit, untouched). Nothing under `vendor/**` changed. The mutation files were restored and the count of changed files matched before and after.
- Nothing is committed or pushed.

## Outcome
- Step 10 status: PASS for this change. The failures above come from other work and are recorded as such.
- Blocking issues: none for the unit tests. Group 12 (end-to-end) is blocked, see `tasks.md`.

## Manual Endpoint Testing with curl (group 11)
N/A: this change adds no endpoint or server; the customer zone and the idle screen are local screens.
