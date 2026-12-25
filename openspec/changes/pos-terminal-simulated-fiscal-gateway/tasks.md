# Tasks: POS terminal simulated fiscal gateway (P26)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time; finish and verify a task before the next one relies on it.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`. Two lanes (design D13): **L8** runs sections 1 to 3, **L15** runs sections 4 and 5 and starts when L8 task 3.2 (the hand-off commit after the gateway binding) is done; each lane runs sections 0 and 6 to 12 for its own work. Reports go to `openspec/changes/pos-terminal-simulated-fiscal-gateway/reports/` of the specs workspace, one per lane (suffix `-L8`, `-L15`).
No Docker, no network, no MFL. `pos-core` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. Amounts are decimal strings, expected values recomputed with `Decimal`. Hashing in shipped code uses `defaultSha256Hex` of `@cc-suit/store-ports`, never `node:crypto`. Nothing under `vendor/**` changes.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of the lane that the factory worktree provides; outside the factory create `feature/pos-terminal-simulated-fiscal-gateway` from POS `qa` (L8) and `feature/pos-terminal-simulated-fiscal-gateway-l15` from the L8 hand-off commit of task 3.2 (L15). Do not create a second branch per lane (L8 done; L15 runs its own)
- [x] 0.2 Verify branch and clean status; run `npm run test:unit --workspace @cc-suit/pos-core` and `npm run terminal:test` and record the green baseline before any change (L8 done; L15 runs its own)
- [x] 0.3 Confirm the inputs and stop if one is missing (documents first: update the owning change and report): `FiscalGateway`, `FiscalReadiness`, `UNAVAILABLE_FISCAL_GATEWAY`, `orDefault` in `checkout/context.ts`; `requestDocument` and `DocumentPolicy` (P10); `FISCAL_POLICY` in `features/tender/tender.tokens.ts`; `DEVELOPMENT_BUILD` in `features/enrolment/enrolment.tokens.ts`; `signingKeyOf` format `SIGN:<terminal>:<sequence>:<uuid>`; `checkTotals`, `canonicalJson`, `errorFor`, `noInstance` exported by `@cc-suit/fiscal-port`; `createSchemaValidators` in `vendor/fiscal-port/fiscal-port/conformance/validators.ts`; `startReturn` (P11); `attentionItems`, `syncReport`, the till report and `REPORT_SIGNING` (P19); `STATUS_SLOT`; `createBodyValidator` of `@cc-suit/sync-store-pg` (L8 done; L15 runs its own)

## 1. Lane L8: fiscal mode and constants (specs/simulated-documents-in-sale-flows, specs/simulated-fiscal-gateway)

- [x] 1.1 Write failing tests for `resolveFiscalMode` (the six combinations of the truth table, `refused` only for `SIMULATED` on a non-development build); implement `packages/pos-core/src/payments/fiscal-mode.ts`; export it from the `pos-core` barrel; make pass
- [x] 1.2 Write failing tests for the constants and predicates of `simulated-document.ts`: `SIMULATED_TYPE_CODES`, the series rule (`SIM` + first 5 hex characters upper case, length 8), `isSimulatedDocument` (the three cases of the spec), `isSimulatorInstance` (simulator id true, `test-signer-1` false), `sequenceOfSigningKey` (valid key, wrong prefix, sequence 0, non-UUID parts); implement; export; make pass
- [x] 1.3 Write a failing Vitest test that `FISCAL_MODE` defaults to `MFL` with `DEVELOPMENT_BUILD` false and to `SIMULATED` with it true; declare the token in `features/tender/tender.tokens.ts`; make pass

## 2. Lane L8: the simulated gateway (specs/simulated-fiscal-gateway)

- [x] 2.1 Write failing tests for `sign` of a receipt, an invoice and a credit note: every member of design D2 (instance, `nonFiscal`, `registryCheck`, environment, currency, totals, `issuedAt`, `payloadHash`, type code, series, number from the sequence) and schema validity with `createSchemaValidators`; implement `createSimulatedFiscalGateway` in `payments/simulated-gateway.ts`; make pass
- [x] 2.2 Write failing tests for the stamp and marker (first print line, second print line, text barcode data, `verificationText`, decoded `signed.data` with `marker`, `mediaType`, no `pdf417` or `qr`, `documentHash` equal to the SHA-256 of the signed JSON); implement; make pass
- [x] 2.3 Write failing tests for validation (unsupported version, key format, other terminal, invoice without receiver, credit note without reference, credit note with a non-simulated original series, totals check 1 to 5 each, every error schema-valid against `error.schema.json`, nothing recorded after a refusal); implement; make pass
- [x] 2.4 Write failing tests for replay, payload reuse (`KEY_REUSED_DIFFERENT_PAYLOAD` with both hashes), `consult` (`signed`, `not_found`, never `known_elsewhere`) and the reload case (a new instance answers `not_found` and signs an equal document); implement the session map; make pass
- [x] 2.5 Write failing tests for `readiness` (ready, `test`, `N0`) and the static checks (no import of `node:crypto`, `@cc-suit/test-signer`, `@cc-suit/fiscal-client` in the simulated modules; the gateway object has exactly `sign`, `consult`, `readiness`); implement; make pass
- [x] 2.6 Write the test wrapper `payments/testing/faulty-gateway.ts` (`noInstance`, `timeoutAfterCommit`, `error(code)`, `consultFails`) with its own tests; write failing tests that run `requestDocument` through it (timeout after commit completes once after consult with number equal to the sequence; `NO_INSTANCE` then success completes on the second attempt; `RATE_LIMITED` gives `RETRYABLE`); make pass; extend the static test so no source outside `testing/` and specs imports the wrapper

## 3. Lane L8: sale flows, receipts, returns and upload (specs/simulated-documents-in-sale-flows)

- [x] 3.1 Write failing Vitest tests in `tender.providers.spec.ts` for both modes (`SIMULATED`: ready, sale `COMPLETED`, document `SIM39`, policy `{ requireFiscalGrade: false }`; `MFL`: `NO_INSTANCE`, blocked, policy `{ requireFiscalGrade: true }`), replacing the assertions of the single blocked default; add the `FiscalGateway` and `FISCAL_POLICY` providers of design D4 to `tender.providers.ts` (identity read at the first `sign`); make pass
- [x] 3.2 Hand-off: commit sections 1, 2 and task 3.1 (conventional message) so lane L15 can start from them (it needs `FISCAL_MODE`, the predicates, the gateway and its binding); record the commit id in the L8 report. Tasks 3.3 to 3.10 continue in parallel with L15 (L8 build: commit `ba9f613` of branch `par9/sim`, run 9)
- [x] 3.3 Write a failing `pos-core` test that a journal entry holding a simulated answer gives `NON_FISCAL_REFUSED` with `requireFiscalGrade` true and leaves the sale `AWAITING_DOCUMENT`; make pass (no change to `requestDocument` expected; if one is needed, stop and report)
- [x] 3.4 Write failing tests for the invoice (`SIM33`, number equal to the sequence) and the credit note of a simulated sale (`SIM61`, reference to the original `SIM39`, refund movement as in P11) through the real flows; make pass
- [x] 3.5 Write failing tests for `ORIGINAL_FISCAL_MODE_DIFFERS` in `startReturn` (simulated original under `MFL`, real original under `SIMULATED`, nothing written in either case); add the `fiscalMode` input to `startReturn` and pass `FISCAL_MODE.mode` from `returns.providers.ts`; add the error text under `returns.*` in `es-CL` and `en`; run `npm run check:i18n`; make pass
- [x] 3.6 Change `receipt.label.nonFiscal` to `SIMULADO - SIN VALOR TRIBUTARIO` (`es-CL`) and `SIMULATED - NO TAX VALUE` (`en`); write failing golden tests `simulated-receipt-48` and `simulated-credit-note-48` built with the `es-CL` labels (marker at top and bottom, print lines, text barcode); create the goldens; confirm the existing goldens are byte-identical; update any terminal spec that read the old label text; make pass (L8 build: the catalogue key is `receipt.label.nonFiscal`; goldens `simulated-receipt-48` and `simulated-credit-note-48` in `packages/pos-core/src/receipt/__golden__/`)
- [x] 3.7 Write a failing reprint test for a simulated receipt (0 gateway calls, marker and copy label present); make pass
- [x] 3.8 Write a failing test that the upload items of a simulated sale and a simulated return pass `createBodyValidator` of `@cc-suit/sync-store-pg` and every required path of `contracts/k5/sale-body-expectation.json` (return: `kind` `RETURN`, positive `total`, negative tenders); put it in `packages/pos-core/src/payments/simulated-upload.test.ts`, or, if the import boundaries forbid that package from `pos-core` tests, name the place used in the report; make pass (L8 build: `payments/simulated-upload.test.ts`; `@cc-suit/sync-store-pg` resolves from the pos-core Jest project, no ownership gap)
- [x] 3.9 Write the failing 200-basket run (seeded receipts, invoices and partial returns) with the simulated gateway on the in-memory store (`payments/simulated-200.test.ts`) and on SQLite (a block in `packages/store-sqlite/tests/store/payments-200.sqlite.test.ts`): all `COMPLETED`, all `MATCH`, number equal to the sequence, no duplicate kind, series and number, every request and response schema-valid, 0 calls on a failing fetch spy; make pass; record elapsed times (L8 build: sales and invoices in `payments/simulated-200.test.ts`, returns through `runReturnsScript` with a simulated gateway; in-memory 17.5 s and 10.6 s, SQLite 2.8 s and 7.6 s)
- [x] 3.10 Run `npm run terminal:build` and `npm run check:terminal-build`; both exit 0

## 4. Lane L15: the switch, the guard and the banner (specs/fiscal-mode-switch)

- [x] 4.1 Write failing tests for `fiscal.mode` in `validateTerminalConfig` (`SIMULATED`, `MFL`, absent, null, `TEST` refused with `CONFIG_MEMBER_UNKNOWN` naming `fiscal.mode`, existing configurations still valid); add the optional member in `packages/pos-core/src/identity/config.ts` (outside both lanes, design D13: name it in the report); make pass (L15 build: `identity/config.ts`; the member is left out of the validated object when absent, spec amended; `config.test.ts`)
- [x] 4.2 Write failing Vitest tests for `supervisor/fiscal-mode.provider.ts` (`FISCAL_MODE` from the stored configuration and `DEVELOPMENT_BUILD`: default `SIMULATED` on a development build, `SIMULATED` refused on a non-development build with no simulated gateway created and fiscal grade required); implement; register it in `supervisor.providers.ts`; make pass (L15 build: `supervisor/fiscal-mode.provider.ts`, registered in `supervisor.providers.ts`; `fiscal-mode.provider.spec.ts`)
- [x] 4.3 Write failing tests for the close on switch (applied key `cc-suit.fiscal-mode.applied`; a sale left `AWAITING_DOCUMENT` whose journal entry holds a simulator answer is completed first through `requestDocument` with `requireFiscalGrade` false and no gateway call; `SIMULATED` then `MFL` writes one `FISCAL_SIMULATION_CLOSED` with `throughSequence`, `disposition` `DISCARDED` and the deterministic id, queued once after a stop before the applied key is stored; no event for `SIMULATED` then `SIMULATED` or `MFL` then `MFL`; a gateway spy gets 0 calls for the completed simulated sales); implement; make pass (L15 build: `supervisor/fiscal-mode-close.ts` run from an `APP_BOOTSTRAP_LISTENER`; looks for an existing close event first because the payload holds `closedAt`; `fiscal-mode-close.spec.ts`)
- [x] 4.4 Write failing Vitest tests for the status slot `fiscal-mode` (text and icon in `SIMULATED` with `role="status"` and no close control, shown on `/checkout/pay`; refusal with `role="alert"`; `Fiscal: MFL` otherwise; not colour alone); implement `fiscal-mode-status.component.ts` and the `supervisor.fiscalMode.*` strings in `es-CL` and `en`; run `npm run check:i18n`; make pass (L15 build: banner rendered by `app.ts` on every route because the shell hides the status bar on `/checkout*`, slot only for `Fiscal: MFL`; spec and D10 amended; `fiscal-mode-banner.spec.ts`)

## 5. Lane L15: reports and the supervisor view (specs/simulated-documents-reporting)

- [x] 5.1 Write failing tests for the derived state (`SIMULATED_DISCARDED` at or below `throughSequence`, `SIMULATED_PENDING_SUBMISSION` above, journal stays `ANSWERED`) and for `simulatedDocuments(events)` (the mixed-events case of the spec, test signer answers not counted, first and last time); implement `packages/pos-core/src/reporting/simulated.ts`; make pass (L15 build: `reporting/simulated.ts`, `simulated.test.ts`)
- [x] 5.2 Write failing tests for the sync report section `simulated` (mode, counts, own error with the other sections intact); add it to `syncReport`; write failing Vitest tests for its rendering on `/reports/sync` with the id `simulated`; implement; make pass (L15 build: `syncReport` section `simulated`, `sync-page.component.ts` id `simulated`)
- [x] 5.3 Write failing tests for the till detail count (22 simulated records of a closed till, `closeBody` figures unchanged); implement in the till report and the tills page; make pass (L15 build: `TillReportRow.simulatedDocuments`, tills page detail line `d-simulated`)
- [x] 5.4 Write failing tests for the attention items `FISCAL_SIMULATED` (`HIGH`, shown at count 0 in `SIMULATED`, absent in `MFL`) and `FISCAL_SIMULATION_REFUSED`, Enter to `/reports/sync#simulated`, and `REPORT_SIGNING` in `SIMULATED` only (`N0`, `SIMULATED`); add `fiscalMode` to `AttentionDeps` and the provider; make pass (L15 build: `attention.ts`, `AttentionDeps.fiscalMode`, `REPORT_SIGNING` from the provider)
- [x] 5.5 Run `npm run terminal:build` and `npm run check:terminal-build`; both exit 0 (L15 build: `terminal:build` and `check:terminal-build` exit 0, see the L15 report)

## 6. Mutation spot checks

- [x] 6.1 L8, by hand: return `nonFiscal: false`, use a real type code `39`, take the number from a counter, accept a credit note for a real series, skip `checkTotals`, keep `requireFiscalGrade` true in `SIMULATED`, allow `SIMULATED` on a non-development build; the suite fails each time; restore; table in the L8 report
- [x] 6.2 L15, by hand: count test signer answers, omit `FISCAL_SIMULATED` at count 0, write the close event twice, make the banner dismissible, resolve a stored `SIMULATED` on a non-development build; the suite fails each time; restore; table in the L15 report (L15 build: table in the L15 report)

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the tests of every package and feature the lane touches; fix any test that fails only because a signature, a provider or a label moved in this change (documents first: if the cause is a requirement, update the spec before the test) (L8 done; L15 runs its own)
- [x] 7.2 Map every scenario of the lane's specs to a test in the lane report (table: scenario, test file, test name); add the tests that are missing (L8 done; L15 runs its own)
- [x] 7.3 Confirm the static specs still hold: `tender-static.spec.ts` (no test signer, no `testing/` import), the pos-core static tests, and that the test signer gateway of `features/tender/testing/` is still used by the existing specs only (L8 done; L15 runs its own)

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: record the files in the temporary store directory used by the tests (expected: none) and the `schema_migrations` baseline of a fresh SQLite store (expected: 0 rows); record that no migration is added by this change (L8 done; L15 runs its own)
- [x] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected) (L8 done; L15 runs its own)
- [x] 8.3 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected) (L8 done; L15 runs its own)
- [x] 8.4 L8 only: run the SQLite block of `packages/store-sqlite/tests/store/payments-200.sqlite.test.ts`; record counts and elapsed time
- [x] 8.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); record totals, runtime and any known red test of the worktree layout by name (L8 build: `verify:fast` stops at the root Jest run on 5 reds of the base `qa`, see the L8 report; typecheck, lint and every check before it exit 0) (L8 done; L15 runs its own)
- [x] 8.6 Verify the post-test state equals the baseline (no leftover store file, no child process, no change under `vendor/**`, no `localStorage` key left by the tests); restore if not (L8 done; L15 runs its own)
- [x] 8.7 Create `openspec/changes/pos-terminal-simulated-fiscal-gateway/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification-<lane>.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2 (L8 done; L15 runs its own)
- [x] 8.8 Mark this step complete only after the tests pass and the report exists (L8 done; L15 done: report `-L15`, the only red is a 50 ms timing test under load that passes alone, plus the two known root reds)

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in each lane report: this change adds no endpoint and no server; the simulated gateway is in process and makes no network call (task 3.9 proves 0 calls). No `curl` is run (L8 done; L15 runs its own)

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 10.1 List in the report the Playwright scenarios this change needs: `simulated-sale-receipt-marker`, `simulated-invoice`, `simulated-return-credit-note`, `simulated-banner-every-route`, `simulated-refused-on-production-build`, `switch-to-mfl-closes-simulation`, `supervisor-simulated-counts`. `apps/terminal/e2e` is not an owned path of L8 or L15, so the specs are listed only and P23 writes and runs them (L8 done; L15 runs its own)
- [x] 10.2 Record that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment) (L8 done; L15 runs its own)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 L8: add a section "Simulated fiscal mode" to `apps/terminal/src/app/features/tender/README.md` (the mode, the binding of design D4, the marker, the numbering, what MFL wiring must do: finding F-1) and a line to `features/returns/README.md` (`ORIGINAL_FISCAL_MODE_DIFFERS`)
- [x] 11.2 L15: update `apps/terminal/src/app/features/supervisor/README.md` (the switch, the guard, the close on switch, `REPORT_SIGNING` in `SIMULATED`, the banner; item 3 of the provider list now points to the `MFL` branch of `tender.providers.ts`) and `features/reports/README.md` (the `simulated` section and the till count in the table of sources) (L15 build: `supervisor/README.md`, `reports/README.md`)
- [x] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a path), documents first (AGENTS.md section 7), and name it in the lane report (L8 done; L15 runs its own)
- [x] 11.4 List in the lane report findings F-1 to F-5 of `design.md` with what the build learned, for the orchestrator (L8 done; L15 runs its own)

## 12. Lane gate

- [x] 12.1 L8: `node scripts/check-lane-ownership.mjs L8 --base <lane base>` exits 0, or exits 1 only for the paths named in design D14; paste its output in the report
- [x] 12.2 L15: `node scripts/check-lane-ownership.mjs L15 --base <lane base>` exits 0, or exits 1 only for `packages/pos-core/src/identity/config.ts` and its test (design D13); paste its output in the report (L15 build: output in the L15 report)
- [x] 12.3 Each lane runs `python3 factory/jobs/027-phase2-pos-and-signing/glossary/build.py` in the specs workspace before its handoff and reports it; the orchestrator publishes (CLAUDE.md section 8) (L8 done; L15 runs its own)
