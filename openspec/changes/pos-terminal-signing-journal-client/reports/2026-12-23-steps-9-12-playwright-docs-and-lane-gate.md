# Steps 9 to 12 Report - curl, Playwright list, documentation and lane gate

- Date: 2026-12-23
- Change: pos-terminal-signing-journal-client (P24)
- Agent: cc-pos-agent, lane `par4-c24`, branch `par/c24` (base `824b20e`)

## Step 9: manual endpoint testing (task 9.1 stays open)
N/A for this session. The MFL local instance (port 3401) is not running (`lsof -i :3401` printed nothing) and no dev container was started (the lane starts no Docker). No `curl` was run, no token pasted. The task stays open until an instance is up.

## Step 10: Playwright (tasks 10.1 and 10.2)
`apps/terminal/e2e/` is not inside the owned paths of lane L15 (`packages/fiscal-client/**`, `packages/pos-core/src/reporting/**`, `apps/terminal/src/app/features/{reports,supervisor}/**`, two store-sqlite paths), so no spec file was written. The scenarios are listed here for P23 (design D9), one line each; none is written and none was run here. Before wave 6 no lane runs Playwright (`parallel-plan.md` section 1), and the screens they drive wait for the design rework.

| Scenario | Spec scenario it drives |
|---|---|
| `signing-status-shows-n0` | fiscal-readiness-and-level "Three states" and "Announcement" (status slot) |
| `no-signing-service-blocks-payment` | "Instance stopped" and "Pay screen opens with a stale probe" |
| `in-doubt-resolved-by-consult-after-restart` | journal-recovery-and-reconcile "Crash after commit, response lost" and the signing page "List and action" |
| `reconcile-today` | "All match", "Mismatch", "Terminal lost rows" and the signing page |
| `update-required-state` | "Unsupported version" and the status slot text "update required" |

Rule for P23: traces must not hold credentials. The PIN and the credential are never typed into a recorded step; use the fake enrolment.

## Step 11: documentation (11.1, 11.3, 11.4; 11.2 stays open)
- 11.1: `packages/fiscal-client/docs/fiscal-client.md` (commit `ca67dfd`): timeouts and the 16 s worst case, the readiness table, recovery, reconcile, the journal, the R-5 scans.
- 11.2 (open): `apps/terminal/src/app/features/supervisor/README.md` holds the provider part only (commit `ca67dfd`) and says plainly that `supervisor.providers.ts` still exports `[]`. The sections about the status slot, the signing page and the register screen wait for the design rework; the box stays unticked.
- 11.3: findings 1 to 5 of the design are the "Resolved by S-1 amendments and remaining notes" list of `design.md`: (1) the in-doubt mark is the explicit journal state of A-6, `markInDoubt` at the expiry of the bounded wait; (2) `deterministicEventId` and the optional `eventId` are P01 additions; (3) the instance addresses are `TerminalConfig.fiscal` of P04 (A-27), no configuration object here; (4) `FISCAL_POLICY` is declared by P10 and this change provides its production value; (5) the probe and status types come from the vendored terminal API file as hand-written minimal types checked in a test. The list also holds 6 (`N0` and `N1` only), 7 (the fetch from `createLanFetch`, A-2 and A-8) and 8 (only the journal stub is replaced, A-10).
- 11.4: design differences found by this session, written into `design.md` before this report (section "Differences found by the build", items 10 to 12): the `FISCAL_POLICY` statement of item 10 was stale (it is declared in `features/tender/tender.tokens.ts` with the default `{ requireFiscalGrade: true }`, so the provider has nothing to override); the client interface gained `consultOnce` (P25, additive); and the cadence constants are pinned by a test. The closure report of 2026-12-22 repeats the stale `FISCAL_POLICY` sentence; it is a dated record and is corrected here, not rewritten.

## Step 12: lane gate
- 12.1: `node scripts/check-lane-ownership.mjs L15 --base 824b20e` printed `4 paths checked, 0 outside` and exited 0 (after the three commits `686ab40`, `ca67dfd`, `a2955d1` of this lane).
- 12.2: contracts, ports and paths this change needed that no S-1 contract or section 6 row provides:
  1. The journal port has no range query: `reconcileWindow` takes `listWindow(windowStart, windowEnd)` from the wiring (design D6, difference 6).
  2. The app, not the package, implements `events.record(tx, { type, payload, discriminator })` over `recordUploadedEventIn` with `deterministicEventId('SIGNING_JOURNAL', discriminator)` (difference 4); no S-1 row names that glue.
  3. The tests of this change live under `packages/fiscal-client/src/tests/` and import the store-sqlite test support by relative path, because the lane owns no path under `packages/store-sqlite/tests/` and the package tsconfig covers `src` only (difference 1).
  4. The registration summary of P25 has no repository (P25 design note 1); not needed by P24.
  5. The provider needs a cloud client and a status-slot registration that depend on the design rework (tasks 2.2, 2.4, 4.4 stay open).
  The 3.4 integration lines of the closure report (wipe, store tests, conformance lists) are already on the base (`b414b8d`); nothing remains for the orchestrator from them.
