# Tasks: POS terminal sale domain (P01)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L1, wave 1. Reports go to `openspec/changes/pos-terminal-sale-domain/reports/` of the specs workspace.
No Docker, no SQLite, no network: the tests run against `createInMemoryStore` of `@cc-suit/store-ports`. Jest runs with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable.
Money and quantities are decimal strings everywhere. Every example number is recomputed in the test with `Decimal` from `@cc-suit/pos-domain`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L1 that the factory worktree provides; outside the factory create `feature/pos-terminal-sale-domain` from the wave 1 base. Do not create a second branch (worktree branch factory/027-L1)
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change (baseline: 640 unit tests green; one environment failure, `with-docker-slot` mkdtemp ENOSPC from a full disk, passed on re-run; after section 3: lane gate green, exit 0)
- [x] 0.3 Confirm the frozen inputs exist: `packages/store-ports` (E4, conformance green), `contracts/sync-v1/vectors/keys.json` (E5), `vendor/pos-domain`, `vendor/k4`, `vendor/fiscal-port` (E7 copy, with `test-signer`), the amended E4 members this change reads (`ReplicaCursorState.appliedSeq`, `OperatorSnapshot.roleDefinitions` only through the type of `RoleDefinition` used by tests) and the E5 fixture `saleKindValidator` with `SALE_BODY_KINDS`, `contracts/k5/sale-body-expectation.json` (owned by P13, the single source of the sale body paths; frozen input of task 6.3, if missing stop and report), and `apps/terminal` is not touched by this change. If `vendor/fiscal-port` is missing, stop and report: the totals check cannot be built (E4, E5 vectors, vendor/pos-domain, k4, fiscal-port with test-signer present; `appliedSeq` present; `saleKindValidator`/`SALE_BODY_KINDS` present in sync-core conformance; `contracts/k5/sale-body-expectation.json` is NOT in the repo yet: it is a frozen input of task 6.3 only, so not blocking sections 0 to 3; S3 must re-check it before 6.3)

## 1. Boundaries and shared types (no behaviour yet)

- [x] 1.1 Write failing tests: the four areas (`sale`, `checkout`, `idempotency`, `permissions`) import nothing from `node:*`, `window`, `document`, `fetch`, `setTimeout`, `Date.now`, `Math.random`; `@cc-suit/pos-domain/cost` is not imported; the static amount check of the spec scenario "No floating point" runs (tests in `packages/pos-core/src/sale/boundaries.test.ts`, in the owned folder; skips `*.test.ts` and `*.test-support.ts`; arithmetic and rounding checks accept the marker comment `// int-ok` for integer counters)
- [x] 1.2 Create `SaleDomainError` (code, no body in `details`), `SALE_STATES`, `SaleBody`, `SaleLine`, `Approval`, `DocumentState` types (design D3, D4); make 1.1 pass (`Approval` lives in `permissions/approval.ts`, design D9; `SaleDomainError.details` accept strings and numbers up to 128 characters only)
- [x] 1.3 Write failing test for `SALE_BODY_VERSION_UNSUPPORTED` (versions 2 and missing); implement `readSaleBody` (`readSaleBody` takes `unknown`: a `SaleBody` interface is not assignable to `JsonValue`; `toStoredBody` is the one cast the other way)

## 2. State machine (specs/sale-state-machine)

- [x] 2.1 Write the failing exhaustive test of the 36 ordered pairs (9 succeed, 27 `ILLEGAL_TRANSITION`) and the six condition scenarios (finished source states throw `SALE_IMMUTABLE`, the other 15 refused pairs `ILLEGAL_TRANSITION`: spec scenario clarified; empty cart means no ACTIVE line; every context fact fails closed when not stated)
- [x] 2.2 Implement `ALLOWED_TRANSITIONS`, `transitionSale`, `storeStatusOf`; make 2.1 pass
- [x] 2.3 Write failing test: a store round trip `DRAFT`, `SUSPENDED`, `DRAFT`, `TENDERING` keeps `status` equal to `storeStatusOf(body.state)` (uses `createDraft`, `updateDraft`, `suspend`, `resume`)
- [x] 2.4 Implement the thin store functions `startSale`, `saveSale`, `suspendSale`, `resumeSale`, `cancelSale` over `SaleRepository`; make 2.3 pass (the store changes body and status in separate calls, so callers run these inside `store.transaction` and pass `tx.sale`; `cancelSale` of a suspended sale resumes first so the body is written while the store status is DRAFT)
- [x] 2.5 Write failing tests for `SALE_IMMUTABLE` on completed and cancelled sales (4 functions) and for the sequence after a cancelled draft (7 then 8); make pass (S1 covers `transitionSale`, `saveSale`, `suspendSale`, `resumeSale`, `cancelSale`; `changeQuantity`, `voidLine`, `applyManualDiscount` do not exist until section 4: S2 adds their `SALE_IMMUTABLE` cases there)
- [x] 2.6 Size test of a `MAX_LINES` cart (canonical JSON at most 262,144 bytes); if it fails, lower `MAX_LINES`, record the number in the report (worst-case lines of 1,516 bytes: 200 lines measured 303,200 bytes, 173 lines 262,349; `MAX_LINES` lowered from 200 to 172; spec, design and task 4.5 updated)

## 3. Catalogue reader (specs/catalogue-reader)

- [x] 3.1 Write failing test with the records of `vendor/k4/contracts/k4/fixtures/snapshot-page.json` loaded into `createInMemoryStore().repositories.replica` (counts: 2 price entries, 1 profile, 1 tax category, 1 tax rate, 1 presentation) (the fixture repeats the entityId of its two price entries, so the test gives the second its own id)
- [x] 3.2 Implement `createCatalogueCache` (paged read, mapping of K4 `data` fields to the library types, `profile()`, `masterVersion()` from `getCursorState().appliedSeq` as decimal text, or `"0"` when the cursor state is null; no reserved record); make 3.1 pass (also reads `BARCODE_SCALE_PATTERN`; K4 has no prefix rules or per-store sellability, so `prefixRules` default to none via options and `variantSellableInStore` is true; `retiredAt` is null; rows missing a required field are dropped, which fails closed)
- [x] 3.2a Write failing tests for `masterVersion()` (cursor state with `appliedSeq` 123 gives `"123"`, null cursor state gives `"0"`, spy shows no read of an entity type starting `REPLICA_`); make pass
- [x] 3.3 Write failing tests: barcode lookup with no repository call after build (spy counts 0), retired barcode, unknown code, empty replica gives `NO_PRICE` (an empty replica gives NO_PROFILE and a replica with profile but no entry gives NO_PRICE: spec clarified)
- [x] 3.4 Implement `replicaPort()` and `pricingSnapshot()`; make pass
- [x] 3.5 Write the failing concurrency test (1,000 lookups during `refresh()`), implement the whole-map swap; make pass
- [x] 3.5a Write failing tests for `search` (accents and case, ranking order, retired and unsellable excluded, short query, limit 20 and 51, 100 two-token queries on the large catalogue under 50 ms with no repository call); implement the token index at build and refresh; make pass (index is a folded haystack per presentation, not a token hash: matching is by substring; the 50 ms placeholder holds, one run under a loaded machine measured 54 ms before bounded top-N insertion was added)
- [x] 3.5b Write failing tests for `resolvePresentation` (butter equals the scanned line, unknown, retired and unsellable give null); implement; make pass
- [x] 3.6 Write the budget test (50,000 presentations, 60,000 barcodes, 100,000 price entries); make pass; record the elapsed time in the report (build of 50,000 / 60,000 / 100,000 measured 630 to 970 ms)

## 4. Lines and stamps (specs/checkout-lines-and-stamps)

- [x] 4.1 Write failing tests for the butter case (3 packs, base quantity `"0.750000"`, gross 5,970, net 5,017, tax 953, stamps present) using a fixture catalogue built in the test (S2: fixture catalogue from `catalogue.test-support`; tests in `checkout/lines.test.ts`)
- [x] 4.2 Implement `addLineFromResolution` for FIXED presentations; make 4.1 pass (code in `checkout/lines.ts` and `checkout/pricing.ts`)
- [x] 4.3 Write failing tests for the weighted line (`"1.500"` kg, gross 3,735, net 3,139, tax 596), the scale-embedded code (`"0.640"`) and the three quantity errors plus the seven-decimals case
- [x] 4.4 Implement VARIABLE and scale-code handling and the error wrapping (library code kept); make 4.3 pass (a quantity text that is not a decimal gives `QUANTITY_INVALID`; see the build notes in design D4)
- [x] 4.5 Write failing tests for `changeQuantity` and `voidLine` (totals after void 3,735 / 3,139 / 596, last line voided gives null totals, line numbers stable, `LINE_VOIDED`, `CART_FULL` at line 173, that is `MAX_LINES` + 1) (also the `SALE_IMMUTABLE` cases of section 2.5 for `changeQuantity`, `voidLine`, `applyManualDiscount`, `removeManualDiscount`, and `SALE_NOT_EDITABLE`; `voidLine` takes `deps`)
- [x] 4.6 Implement `changeQuantity`, `voidLine`, `MAX_LINES`; make 4.5 pass
- [x] 4.7 Write failing tests for manual discount (10 percent on butter: 1,791.0000 / 5,373 / 4,515 / 858; worse than a promotion; survives quantity edit to 4 giving 7,164.0000; removal restores 1,990.0000; value bounds; `APPROVAL_REQUIRED`) (tests in `checkout/discount.test.ts`; the permission decision is a dependency of the call, `evaluatePermission` comes in section 7)
- [x] 4.8 Implement `applyManualDiscount` and `removeManualDiscount` with the synthetic override of design D5; make 4.7 pass
- [x] 4.9 Write failing test: a replica change between two edits re-stamps both lines and the body; implement the re-pricing rule; make pass (in `checkout/discount.test.ts`)
- [x] 4.9a Write failing tests for `buildSuspendSummary` (two lines, 41 lines gives null items, 40 lines at most 4,096 bytes, label cleaned) and `markSuspendPublished` (current and stale) and for `suspend.count` in the state machine; implement; make pass (`checkout/suspend.ts`; the `suspend.count` test sits in `suspend.test.ts`, the machine itself was done in section 2)
- [x] 4.10 Refactor: one pricing helper used by add, change and discount; no duplicated rounding or conversion code

## 5. Totals and the port check (specs/sale-totals-and-port-check)

- [x] 5.1 Write failing tests for `computeTotals` (9,705 / 8,156 / 1,549 for the two lines; zero active lines gives null) (done with section 4 because `voidLine` needs `computeTotals`; `sale/totals.ts`)
- [x] 5.2 Implement `computeTotals`; make pass (done with section 4)
- [x] 5.3 Write failing tests for `buildDocumentDraft` (two-line draft validates against the vendored `sign.request.schema.json`; voided line renumbering; document-level rounding allocation; `MIXED_TAX_MODES`; `REFERENCE_REQUIRED`)
- [x] 5.4 Implement `buildDocumentDraft` and the allocation function (isolated in its own file so the Chile plug-in can replace it); make pass (`sale/document-draft.ts`, `sale/document-allocation.ts`)
- [x] 5.5 Write failing tests for `verifyDocumentAgainstSale` (match through `createTestSigner().port.sign`, one unit off, numerically equal text, three differences, port `TOTALS_MISMATCH` path) (`sale/verify-document.test.ts`; schema check through Ajv over the vendored schemas, because the conformance index does not export its validators)
- [x] 5.6 Implement `verifyDocumentAgainstSale`; make pass
- [x] 5.7 Write the seeded generator `conformance/sale/baskets.mjs` with a test of determinism (same seed equal, other seed different) (the generator is an ES module run in a child process by `sale/baskets.test.ts`: Jest runs CommonJS)
- [x] 5.8 Write the failing 1,000-basket test (500 line-rounding profile, 500 document-rounding profile, expected sums recomputed with `Decimal`, five port equalities, test signer, comparison) and the mutant that rounds half-down (it must fail the test)
- [x] 5.9 Make 5.8 pass; record the elapsed time and the counts (1,000 match, 0 mismatch) in the report (1,000 match, 0 mismatch, 0 equality failures, 0 port rejections; elapsed 1.7 to 2.8 s of the runner on this machine; the half-down mutant gave 454 match and 546 failures in `baskets.mutant.test.ts`)

## 6. Keys, completion, recovery (specs/sale-idempotency-and-completion)

- [x] 6.1 Write failing tests for `saleKeyString` (80 and 81 characters, vectors of `keys.json`, bad parts) and `signingKeyOf` (alphabet, length 80 and 95, 10,000 distinct, never equal to a sale key, return differs from sale) (keys.test.ts: 18 tests, vectors of keys.json read from the repo, 10,000 distinct keys)
- [x] 6.2 Implement both functions; make pass (idempotency/keys.ts)
- [x] 6.3 Write failing tests for `buildSaleUploadBody` (paths and types of the two-line sale with a cash tender of 10,000, voided line moves to `voids`, stamps present, root member `kind` `SALE` and `RETURN` accepted by `saleKindValidator`, `REFUND` throws `UPLOAD_BODY_KIND_INVALID`; the frozen-input test: every path of `contracts/k5/sale-body-expectation.json` is present with its type in the body of a sale and of a return, including the return-only `reference.originalSaleKey.{terminalId,sequence,uuid}` and the root `kind`, `reference` is `null` for a sale; the file missing fails the test; a return body has positive line amounts and `total` and negative tender amounts); implement it; make pass (sale/upload-body.ts and upload-body.test.ts; BLOCKED IN PART: `contracts/k5/sale-body-expectation.json` does not exist in the lane base (it belongs to lane L5, wave 2, `contracts/k5/**`), so the 3 frozen-input tests fail on the missing file by design (never skipped, no copy kept). The file format is not fixed by any spec: the test reads entries with `path`, `type`, optional `appliesTo` and takes entries under a key containing "audit" as the audit body. With `K5_EXPECTATION_FILE` pointing at a scratch file built from P13 D7 the 3 tests pass (10 of 10); to be re-checked when P13 merges (P23 at the latest). S5 re-run with `K5_EXPECTATION_FILE` set to the PROVISIONAL file the orchestrator added in the integration worktree (`.factory-worktrees/027-integration/CC_SUIT_POS/contracts/k5/sale-body-expectation.json`, not copied into this branch, it belongs to lane L5): `upload-body.test.ts` 10 of 10 pass; without the variable the file reports 3 failed of 10, as designed. The tick holds for the provisional file only: the test must be re-run against the real P13 file at merge)
- [x] 6.3a Write failing tests for `completeSale` (happy path, fault at write 1, 2 and 3, completing twice, precondition failures, queue body equals the projection, size, tenders read in the same transaction) (sale/complete.test.ts: happy path, faults at writes 1, 2 and 3, twice, 6 precondition cases, queue body, tenders in the same transaction)
- [x] 6.4 Implement `completeSale` in one `store.transaction`; make pass (sale/complete.ts. Decision: the caller passes the echoed totals (`input.echoed`) and the function runs `verifyDocumentAgainstSale` inside the transaction, so a MATCH cannot be asserted by the caller; `SALE_ALREADY_COMPLETED` is a `SaleDomainError` (the store code would be a `StoreError`); codes `COMPLETION_PRECONDITION_FAILED`, `SALE_ALREADY_COMPLETED`, `UPLOAD_BODY_KIND_INVALID`, `KEY_PART_INVALID`, `EVENT_PAYLOAD_INVALID` added to `SALE_DOMAIN_ERROR_CODES`. `grossLineTotals` exported from `document-draft.ts` so the upload `lineTotal` has the same allocation as the draft)
- [x] 6.4a Write failing tests for `recordUploadedEvent` and `recordUnknownCodeScan` (key rule, fault at either write, three kinds consecutive, payload limits, absent `symbology` omitted from the payload, deterministic `eventId` idempotence and its collision case); implement (both the store form and the `...In(tx, ...)` form, and `deterministicEventId`); make pass (idempotency/events.ts: the body `at` is the log entry `at`, so a repeat with the same `eventId` queues the same body; `deterministicEventId` is async (the `Sha256Hex` port is async))
- [x] 6.5 Write the failing 200-completions test (200 pending entries, 200 distinct keys, chain verified) and make it pass (in sale/complete.test.ts: 200 pending, 200 keys, seq 1 to 200 gapless, chain checked >= 200)
- [x] 6.6 Write failing tests for `recoverSequenceFloor` (40 to 57 gives next 58 and one event; mark 31 changes nothing; fault leaves the floor) (idempotency/recovery.test.ts (also: mark equal to the counter writes nothing, bad marks refused with `KEY_PART_INVALID`))
- [x] 6.7 Implement `recoverSequenceFloor`; make pass (idempotency/recovery.ts)

## 7. Permissions (specs/permission-evaluation)

- [x] 7.1 Write failing tests for the three decisions, union and maximum of roles, decimal boundary (`"20000"` and `"20000.01"`), the unknown and empty role cases, and `approval.grant` not approvable (permissions/permissions.test.ts (a negative amount is measured by its absolute value, a negative percent is refused))
- [x] 7.2 Implement `evaluatePermission` and the types; make pass (permissions/evaluate.ts, types.ts; `Object.prototype` role names are not roles)
- [x] 7.3 Write failing tests for `DEFAULT_POLICY_TABLE` as the fail-closed default only (values, `isPlaceholder`, manager has all 15 permissions), for a tenant table passed in from `policyTableFrom`-shaped data (default not consulted, role `CASHIER` is `DENY UNKNOWN_ROLE` against the default) and the import-restriction test (no module imports the constant except through a function parameter) (`isPlaceholder` is exported as `DEFAULT_POLICY_TABLE_LABEL = { isPlaceholder: true }` (a flag inside the table would be a role); the table is deep-frozen; the import test allows `permissions/default-table.ts`, the barrel and `checkout/context.ts` (`NO_OPERATOR_CONTEXT`))
- [x] 7.4 Implement the table and `recordApproval` (`APPROVAL_SELF`, `APPROVAL_PERMISSION_MISMATCH`); make pass (permissions/default-table.ts and `recordApproval(body, approval, exercising)` in approval.ts)

## 7b. Context contracts (specs/terminal-context-contracts)

- [x] 7b.1 Write failing tests: each abstract class has the members of design D12, each default object satisfies its class shape (compile-time and run-time), `pos-core` has no `@angular` import, `UNAVAILABLE_FISCAL_GATEWAY.sign` returns `NO_INSTANCE` without calling anything (checkout/context.test.ts)
- [x] 7b.2 Implement `checkout/context.ts` with the five classes, the types `ReadSignal`, `OperatorView`, `StartBlockReason`, `ApprovalRequest` (in `permissions`) and the five defaults; make pass (checkout/context.ts; defaults are typed `Members<Class>` (a plain-object view of the class) because the lint rule refuses an object literal where a class instance is expected; `noInstance([])` of the vendored port gives the NO_INSTANCE failure)
- [x] 7b.3 Write the failing Vitest-free test with a minimal DI container stand-in: providing a class token with a value and injecting it optional resolves the value, and without a provider the default is used by the helper `orDefault(token, provided)`; implement the helper; make pass (`orDefault(provided, fallback)`; the stand-in injector is in the test)

## 7c. Amount formatting (specs/amount-formatting, amendment A-14)

- [x] 7c.1 Write `conformance/sale/format-vectors.json` with the 24 value cases and 14 error cases of the spec, and the failing test that runs every case against `formatDecimal` and checks the counts and unique ids (do not implement yet) (conformance/sale/format-vectors.json (24 and 14), test in checkout/format.test.ts)
- [x] 7c.2 Write failing tests for the rules: half away from zero with carry, negative zero without sign, padding, 4-digit grouping in both locales, integer part above 2^53, error codes with messages that do not echo the input (format.test.ts: rounding, negative zero, padding, grouping, 2^53, 64 characters, order of checks, no echo, 2,000 generated values against an independent BigInt computation)
- [x] 7c.3 Implement `FormatDecimalError` and `formatDecimal` in `packages/pos-core/src/checkout/format.ts` with string arithmetic only; export both from `checkout/index.ts`; make 7c.1 and 7c.2 pass (checkout/format.ts)
- [x] 7c.4 Write the failing static test (no `Number(`, `parseFloat`, `toFixed`, `Intl`, `BigInt` in `format.ts`) and the barrel test (`formatDecimal` resolves from `@cc-suit/pos-core`, `src/index.ts` unchanged); make pass (static and barrel tests in format.test.ts)
- [x] 7c.5 Document in the report that P07 and P09 must run `format-vectors.json` against their own re-export (their parity tests) and that P09 does not own `payments/format.ts` (to be written in the report of the gate: P07 and P09 run `format-vectors.json` against their own re-export (`Object.is` with the barrel export) and P09 does not own `payments/format.ts`)

## 8. Golden fixtures and conformance folder

- [x] 8.1 Write the failing test that the generator output equals the committed fixtures (`sale-completed-butter.json`, `sale-completed-weighted.json`, `sale-with-discount.json`, `sale-voided-line.json`) (src/sale/fixtures.test.ts (the test lives in `src/` because the unit project matches only `src`, `tests` and `test-support`))
- [x] 8.2 Implement the generator script in `conformance/sale/` and commit the fixtures; make pass (conformance/sale/fixtures.ts (TypeScript, drives the real functions against the in-memory store with a fixed clock and seeded random); regenerate with `UPDATE_SALE_FIXTURES=1`; 4 fixtures committed)
- [x] 8.3 Add a test that `conformance/sale/**` is not reachable from any `src/index.ts` (never bundled) (two tests: no non-test module of src mentions conformance, and src/index.ts does not)
- [x] 8.4 Check the barrels: `packages/pos-core/src/index.ts` is unchanged (`git diff` shows only files inside the four areas, `checkout/format.ts` and `conformance/sale/` (including `format-vectors.json`)) (`git diff --name-only 027-wave-1-base`: only the four areas, `checkout/format*` and `conformance/sale/`; `src/index.ts` unchanged; lane ownership 72 paths, 0 outside)

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [x] 9.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test) (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 9.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 9.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)

## 10. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 Prepare: no database is used by this change; record that fact. The Docker slot script is not needed (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 10.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected) (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [ ] 10.3 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [x] 10.4 Verify the post-test state equals the baseline (no change under `vendor/**`, no leftover process); restore if not (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 10.5 Create `openspec/changes/pos-terminal-sale-domain/reports/YYYY-MM-DD-step-10-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 9.2 (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [ ] 10.6 Mark this step complete only after the tests pass and the report exists

## 11. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 11.1 Record N/A in the report: this change adds no HTTP endpoint, handler or server. The domain functions are in-process. No `curl` is run (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)

## 12. E2E Testing with Playwright MCP (N/A with reason)

- [x] 12.1 Record N/A in the report: this change has no screen. The screens that use it are written by other changes and run in P23. No lane runs Playwright before wave 6 (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)

## 13. Update Technical Documentation (MANDATORY)

- [x] 13.1 Write `packages/pos-core/conformance/sale/README.md` (inside the owned path; the package `README.md` belongs to lane 0A): public functions of the four areas, error codes, the placeholder policy table, how to run the 1,000-basket test and regenerate the fixtures, and `formatDecimal` with its vector file (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 13.2 Add the list of `SaleDomainError` codes to the report (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)
- [x] 13.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report (par-ver 2026-12-22: reports/2026-12-22-step-10-unit-test-and-state-verification.md)

## 14. Lane gate

- [ ] 14.1 `node scripts/check-lane-ownership.mjs L1 --base <wave base>` exits 0; paste its output in the report
- [ ] 14.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendment, and findings for other changes", updated with what the build found)
