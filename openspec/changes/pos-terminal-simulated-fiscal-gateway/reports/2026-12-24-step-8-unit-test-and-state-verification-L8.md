# Step 8 Report - Unit Tests and State Verification (lane L8)

- Date: 2026-12-24
- Change: pos-terminal-simulated-fiscal-gateway (P26), lane L8
- Agent: cc-pos-agent (run 9, lane sim, worktree `.factory-worktrees/par9/sim/CC_SUIT_POS`, branch `par9/sim`, base `qa` ee43105)
- Commits: `ba9f613` (hand-off, task 3.2: sections 1, 2 and 3.1), `dbd3d6c` (tasks 3.3 to 3.9 and 11.1), `5cf4214` (the 200-run asserts). Nothing pushed.

## Decisions recorded first (CLAUDE.md section 7)
OQ-S1 to OQ-S8 accepted by the user on 2026-12-24 ("si a todo"); `design.md` (Open Questions, D3 sentence, findings note) and `proposal.md` now say "decided"; `openspec validate --strict` valid. One spec fix found by the build: the catalogue key of the marker is `receipt.label.nonFiscal`, not `receipt.nonFiscal` (design D9, spec sale-flows, task 3.6 corrected).

## Step 0.3 inputs found at `ee43105`
`FiscalGateway`, `FiscalReadiness`, `UNAVAILABLE_FISCAL_GATEWAY`, `orDefault`, `requestDocument`, `DocumentPolicy`, `FISCAL_POLICY`, `DEVELOPMENT_BUILD`, `signingKeyOf`, `checkTotals`, `canonicalJson`, `errorFor`, `noInstance`, `createSchemaValidators`, `startReturn`, `createBodyValidator` and `STATUS_SLOT` (`core/status-slot.ts`) are present. For L15 section 5: `attentionItems` (`reporting/attention.ts`), `syncReport` (`reporting/sync-report.ts`) and `REPORT_SIGNING` (`features/reports/reports.tokens.ts`) are present, so section 5 is not blocked.

## Commands executed
`npm run test:unit --workspace @cc-suit/pos-core` (baseline and final), `npm run terminal:test`, `npm run typecheck`, `npm run lint`, `npm run check:i18n`, `npm run terminal:build`, `npm run check:terminal-build`, `npx jest tests/terminal --selectProjects unit`, the SQLite block of `packages/store-sqlite/tests/store/payments-200.sqlite.test.ts`, `npm run verify:fast`, `node scripts/check-lane-ownership.mjs L8 --base ee43105`. No Docker, no database, no AWS, no network.

## Unit test results
- `pos-core`: baseline 85 suites, 1,073 tests; final 93 suites, 1,138 tests, 0 failed, 0 skipped (+8 suites, +65 tests).
- Terminal (`ng test`): final 96 files, 835 tests, 0 failed, 0 skipped (the baseline was not run; the change adds 4 tests in `tender.providers.spec.ts` and 1 in `returns.providers.spec.ts`).
- SQLite block (8.4), the whole file run (6 tests, 6 passed): simulated 200 sales and invoices 2.3 s, simulated 200 returns 6.2 s. In-memory: 200 sales and invoices 17.1 s, 200 returns 11.2 s. What each run asserts: every request and response schema-valid (0 violations) and every answered number equal to the sequence of its signing key (all four runs, through `auditedSimulator`); 0 `fetch` calls (all four runs, a failing spy); 200 of 200 `COMPLETED`; no duplicate (kind, series, number) for the sales run on both stores and the SQLite returns run (one store for the whole run). The in-memory returns run uses 10 fresh stores and one gateway per batch, so sequences restart per batch and uniqueness there holds per store only. 40 of the 200 sales are invoices.
- Typecheck exit 0, lint exit 0 (one old warning in `replica-status-slot.component.spec.ts`), `check:i18n` consistent, `terminal:build` exit 0, `check:terminal-build` ok, `tests/terminal` skeleton 9 suites 46 tests.
- `verify:fast` (8.5) stops at the root Jest run: 5 failing suites, none touched by this lane and none caused by it (no root file changed): the two known reds `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts`, and three more that come from the base `qa` itself: `tests/scaffold/scripts.test.ts`, `tests/docs/claude-md.test.ts` and `tests/docs/verify-chain.test.ts` (the root `package.json` of `qa` has `check:design-tokens` and the test lists do not; fix belongs to whoever owns that change). `git diff --quiet ee43105 HEAD -- package.json CLAUDE.md tests scripts` prints `untouched`, so this lane changed none of the files those suites read. Because the chain stops there, `terminal:test` was run on its own (above).
- Static specs (7.3): `tender-static.spec.ts` and the pos-core static tests pass; the test signer gateway of `features/tender/testing/` is still used only by the existing specs; the simulated modules are scanned for `node:crypto`, `@cc-suit/test-signer`, `@cc-suit/fiscal-client` and `fetch` (none), and no source outside `testing/` and specs imports `faulty-gateway`.

## State verification (8.1, 8.6)
No store file left (`openTempStore` writes `p02-*` under `os.tmpdir()`: 0 such directories after the runs, measured), no child process; no migration added (`schema_migrations` untouched); nothing under `vendor/**` changed; no `localStorage` key written by the tests; `git status` clean at the end. Existing goldens `receipt-32`, `receipt-48`, `credit-note-48` are byte-identical (their tests pass unchanged, the labels come from `receipt.test-support.ts`).

## Manual endpoint testing (9.1)
N/A: this change adds no endpoint and no server; the simulated gateway runs in process and makes no network call (every 200-basket run has a failing `fetch` spy with 0 calls). No `curl` was run.

## E2E scenarios for P23 (10.1, 10.2)
Playwright scenarios this change needs: `simulated-sale-receipt-marker`, `simulated-invoice`, `simulated-return-credit-note`, `simulated-banner-every-route`, `simulated-refused-on-production-build`, `switch-to-mfl-closes-simulation`, `supervisor-simulated-counts`. `apps/terminal/e2e` is not owned by L8 or L15, so P23 writes and runs them. Traces must hold no credentials: the PIN and the credential are never typed into a recorded step; use the fake enrolment.

## Mutation spot checks (6.1), each caught and restored
| Mutation | Result |
|---|---|
| return `nonFiscal: false` | 8 tests fail |
| real type code `39` for a receipt | 5 fail |
| number from a counter | 3 fail |
| accept a credit note of a real series | 1 fails |
| skip `checkTotals` | 1 fails |
| `requireFiscalGrade` kept true in `SIMULATED` (terminal) | 1 fails |
| allow `SIMULATED` on a non-development build | 2 fail |

## Scenario map (7.2)
| Scenario | Test file | Test |
|---|---|---|
| Truth table; default token on a production build | `payments/fiscal-mode.test.ts`; `tender.providers.spec.ts` | six combinations; FISCAL_MODE default token (DEVELOPMENT_BUILD true and false) |
| Simulated mode completes a sale; MFL stays blocked | `tender.providers.spec.ts` | SIMULATED is ready... SIM39; MFL without wiring blocks the sale |
| A simulated answer under MFL policy is refused | `returns/simulated-returns.test.ts` | is refused with NON_FISCAL_REFUSED and leaves the sale awaiting the document |
| Invoice; credit note of a simulated sale | `returns/simulated-returns.test.ts` | SIM33 invoice; SIM61 credit note referencing the original SIM39 |
| Simulated original under MFL; real original under simulation | `returns/simulated-returns.test.ts`, `returns.providers.spec.ts` | both refusals write nothing; the service shows `returns.error.ORIGINAL_FISCAL_MODE_DIFFERS` |
| Simulated receipt bytes; credit note bytes | `receipt/simulated-golden.test.ts` | simulated-receipt-48; simulated-credit-note-48 (marker 5 times each) |
| Reprint | `receipt/simulated-golden.test.ts` | reprints a simulated receipt with the marker, the copy label and no gateway (`reprintReceipt` takes no gateway) |
| Ingest accepts | `payments/simulated-upload.test.ts` | sale and return pass `createBodyValidator` and the K5 required paths |
| In-memory and SQLite 200 | `payments/simulated-200.test.ts`; `store-sqlite/.../payments-200.sqlite.test.ts` | both blocks |
| Receipt answered; Number from the sequence; Never a real folio; Other terminal's key | `payments/simulated-gateway.test.ts` | documents (2.1) |
| Stamp of a receipt; Predicate | `payments/simulated-gateway.test.ts`, `simulated-document.test.ts` | stamp and marker (2.2); isSimulatedDocument |
| Totals mismatch; credit note for a real document | `payments/simulated-gateway.test.ts` | validation (2.3) |
| Replay; same document after a reload | `payments/simulated-gateway.test.ts` | replay, reuse and consult (2.4) |
| Timeout after commit; offline then back; no fault API | `payments/simulated-flows.test.ts`, `simulated-gateway.test.ts` | requestDocument through the simulated gateway (2.6) |
| Ready at once; no network and browser-safe imports | `payments/simulated-gateway.test.ts` | readiness and sources (2.5); fetch spy in `simulated-200.test.ts` |

## Differences from the artifacts (11.3)
Marker key corrected (above). The fault wrapper is `faultyGateway(inner)` with `script({ kind })` and `consultFails(boolean)` (the four faults of D7). `fiscalMode` is a required member of `StartReturnInput` and `ReturnsServiceDeps`; every existing call site passes `MFL`. The 200-basket proof runs sales and invoices (`runScript`, `kindOf`) and returns (`runReturnsScript`, `simulated`) as two runs per store, not one mixed run. Test support widened: `ScriptOptions.gateway` is any gateway, `completedSale`, `completedReceipt`, `completedCreditNote` take a simulated gateway.

## Findings for the orchestrator (11.4)
- F-1: the MFL branch is the `null` in `tender.providers.ts`; documented in `features/tender/README.md`. P24 and P25 must be updated before their wiring is built.
- F-2: confirmed, the upload body carries `document.nonFiscal` true and a `SIM*` type code and passes the ingest validator; no change made.
- F-3: simulator follows the ZZ rule (no receiver on credit notes), as decided in OQ-S7.
- F-4: `DEVELOPMENT_BUILD` stays the only signal. The production bundle contains the simulator code (the factory references it) but `resolveFiscalMode` never selects it there.
- F-5: the glossary entry of P26 is the orchestrator's.
- New: sales completed under the simulated policy in a session that is later stopped and restarted as `MFL` are handled by lane L15 (close on switch, task 4.3). Nothing in L8 depends on it.

## Ownership (12.1)
`node scripts/check-lane-ownership.mjs L8 --base ee43105`: `40 paths checked, 0 outside` (exit 0). No ownership gap.

## Left to lane L15
Sections 4 and 5, 6.2, 11.2, 12.2; the banner, the stored `fiscal.mode`, the close on switch and the reports. Start from commit `ba9f613` (or `dbd3d6c`, which also holds the README and the returns guard).

## Outcome
Step 8 status: PASS for L8 (the only reds are the five root suites that fail on the base).
