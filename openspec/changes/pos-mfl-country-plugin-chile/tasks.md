# Tasks: MFL Chile country plug-in (M02)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L3, wave 1 (second of M01, M02). Owned paths: `packages/country-cl/**` (see `proposal.md`).
Reports go to `openspec/changes/pos-mfl-country-plugin-chile/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker: none. Jest `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. No lockfile commit from the lane (workspace dependency on `@cc-suit/fiscal-port` and `@cc-suit/mfl-signing-cl` only; the orchestrator regenerates the lockfile).
Key hygiene: no key, certificate, CAF or `.env` committed; tests use the seeded material of M01 (`@cc-suit/mfl-signing-cl/test-support`). Split text markers in source. Tax and SII statements UNCONFIRMED; the tables of `design.md` D1 carry the label in their file header.
Frozen inputs read only: changes `pos-mfl-fiscal-port`, `pos-mfl-scaffold`, `pos-mfl-signing-library-extraction`, `pos-mfl-admin-api-contracts`; sibling `../DTE-SII-BRIDGE`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory worktree branch (`factory/027-L3`) or create `feature/pos-mfl-country-plugin-chile` from the wave base (branch `mfl1/l3`)
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm M01 is merged on this branch (`npm run check:bridge-parity` prints the 18 identical line; the artifacts said 17 before finding F-2) and E7 is released (`packages/fiscal-port` exports `CountryPlugin` and `runPluginConformance`)

## 1. Package skeleton and data tables

- [x] 1.1 Write failing test `packages/country-cl/tests/profile-data.test.ts`: the seven JSON files of `design.md` D1 (`corrections.json` with the eight reason codes) exist, parse, carry the header field `"status": "UNCONFIRMED"` and have the values of the table (kinds, retry 60/200/3600/20, hold 3600, deadline 30) (eight files, not seven: D1 lists eight)
- [x] 1.2 Write the seven files in `src/profile/` and the typed loader `chileProfileData`; make 1.1 pass
- [x] 1.3 Write failing test: no literal 19 or 0.19 in `src/**` (non-test), no `process.env` read, no import of `node:http`, `https` or `@aws-sdk/*`; and the E6 boundary lint accepts imports of `@cc-suit/mfl-signing-cl` from this package only
- [x] 1.4 Write `createChilePlugin(deps)` skeleton returning the eight members with `NotImplemented` components; failing type test: the object is assignable to `CountryPlugin`

## 2. Builder

- [x] 2.1 Write failing tests for `kinds` (scenario Kinds) and for each violation of `validate` (fractional pesos, receiver, reference, tax code, exempt only, the five port checks with one broken draft per check)
- [x] 2.2 Implement `validate` (pure); make 2.1 pass
- [x] 2.3 Write failing tests for `build`: determinism, receipt totals (inputs 1190, 2380, 595 affected and 500 exempt; the test computes the expected 4665, 500 and 4165 from the draft), invoice totals, anonymous receiver, credit note reference, no issuer or key in bytes
- [x] 2.4 Implement `build` and the canonical JSON writer (copy the rule of `packages/fiscal-port` `canonicalJson`; do not import crypto); make 2.3 pass
- [x] 2.5 Refactor: one money helper (`wholePesos(decimalString)`), no duplicated parsing

## 3. Numbering and offline policies

- [x] 3.1 Write failing property test: 1,000 seeded sets of non-overlapping leases (seeds 1 to 1,000; 2 to 6 leases, 1 to 50 numbers each); plus the mutation case (one widened lease must fail)
- [x] 3.2 Write failing example tests: expiry boundary, last number, low balance 90/89 against threshold 10
- [x] 3.3 Implement `numberingPolicy`; make 3.1 and 3.2 pass
- [x] 3.4 Write failing tests for `decide` (order of checks, no lease, constraint value from data, `INSTANCE_UNAVAILABLE` only when `maxOfflineSeconds` set, 10,000 random situations never produce another mode; the test builds any forbidden literal from two parts so the repository guard of M11 stays green)
- [x] 3.5 Implement `offlinePolicy`; make 3.4 pass

## 4. Signer

- [x] 4.1 Write failing test `signer.parity.test.ts`: payload of M01 vector V01 through `createChilePlugin({ issuerDirectory: fake }).documentSigner.sign` with a handle from `createKeyHandle` over the seeded material equals the committed bytes; repeat for V05 and V08
- [x] 4.2 Write failing tests: environment `test` refused with no material request (the loader spy is not called), foreign fake handle rejected, no key text in result and logs, representation fields
- [x] 4.2a Write failing tests for the real `IssuerDirectory` adapter (S-1 amendment A-18) over the E7b `IssuerData` example `getLegalEntityIssuer.success` (A-24) copied as a fixture and a fake `IssuerReader` (port `read(legalEntityId): Promise<{ data: IssuerData, etag: string }>`, declared in `src/issuer/`, implemented by the hosting instance M05, M06 or M07, never by this package): the six fields map to `giro`, `acteco` (numbers), `comuna`, `codigoSucursalSii`, `numeroResolucion`, `fechaResolucion`; one test per missing member (`giro`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, empty `acteco`) expects `VALIDATION_ERROR` with `details.field` equal to the E7b member name and the loader spy not called; then the cache tests: TTL 300 s default through an injected clock, one reader call per TTL, `etag` unchanged keeps and changed replaces, reader failure serves the previous answer and with no previous answer rejects with the reader's error, a rejected answer is not cached (no getLegalEntityIssuer.success example exists; fixture written from the IssuerData schema: F-M02-7)
- [x] 4.2b Implement the adapter and the `IssuerReader` port in `src/issuer/`; make 4.2a pass
- [x] 4.3 Implement `sign` (issuer join, `useSigningMaterial`, `signDocument` with `fixedClock(context.now)`, mapping); make 4.1 and 4.2 pass
- [x] 4.4 Write failing tests for `verify` (valid, three tamper cases, wrong number); implement `verify` with the library functions `extractTed`, `verifyTedBytes` (stamp key taken from the TED CAF block, a small `ParsedCaf` builder is written in this package if the library type requires it) and the XML signature check against the embedded certificate; make pass (the library function `verifySignedDocument` replaces the in-package ParsedCaf builder: F-M02-9)

## 5. Submitter

- [x] 5.1 Write failing tests for `correlationId`, `holdWindowSeconds`, `plan` (7 items give 7 batches)
- [ ] 5.2 Write failing tests for `interpret` using fixtures built from `../DTE-SII-BRIDGE/docs/api-spec.yml` schemas (`DispatchResultNotification`, `ErrorEnvelope`, `GetEnvelopeStatusResponse`); the fixture builder validates each against the schema excerpt copied into `tests/fixtures/` (the YAML file is read when the sibling exists) (inline fixtures shaped like the api-spec schemas; the fixtures are not validated against a schema excerpt: open)
- [x] 5.3 Write failing tests for `retry` (the table: 60 to 3,600, attempt 20, terminal outcomes) and the sum of the delays of attempts 1 to 19 (50,580 s) computed by the test from the table
- [x] 5.4 Implement `documentSubmitter`; make 5.1 to 5.3 pass

## 5b. Submission subpath

- [x] 5b.1 Write failing test: the import closure of `src/submission.ts` reaches none of `@cc-suit/mfl-signing-cl`, `node-forge`, `xml-crypto`, `@xmldom/xmldom`; and the same-behaviour test (1,000 references, 20 interpretation fixtures)
- [x] 5b.2 Write `src/submission.ts` and the `exports` map; make pass

## 6. Correction policy and conformance

- [x] 6.1 Write failing tests for `options` (four scenarios), `reasonCodes` (A-15: the five standard codes of `STANDARD_CREDIT_NOTE_REASON_CODES` plus the three Chile codes, eight entries, no duplicate), the `corrections.json` mapping scenario (each of the eight codes maps to 1, 2 or 3; the five standard codes carry the UNCONFIRMED header), `buildReference` (complete, each standard code accepted, unknown reason `unknown_reason`)
- [x] 6.2 Implement `correctionPolicy`; make pass
- [ ] 6.3 Write `tests/plugin-conformance.test.ts`: `runPluginConformance(createChilePlugin(deps), support)` with samples for the three kinds and the seeded `KeyAccess` factory; 13 cases pass (FP-P13 included), none skipped (12 of 13 cases pass: FP-P09 rejects the public CAF element every SII stamp embeds, a frozen-port finding (F-M02-2); not ticked)
- [x] 6.4 Write the three mutants and the test that FP-P06, FP-P11 and FP-P12 fail for them
- [x] 6.5 Write failing boundary test: the plug-in object has no member that returns key material (member names scan as in E6 spec), and `@cc-suit/country-cl` is absent from `scripts/shippable-allowlist.json`
- [ ] 6.6 Refactor; run `npm run typecheck`, `npm run lint`, `npm run test:unit -w @cc-suit/country-cl`, `npm run check:no-key-deps`, `npm run check:secrets`, `scripts/check-lane-ownership.mjs L3` (package typecheck, lint of the lane files and the secret and key guards are green; root `npm run typecheck` and `npm run lint` are red on the M01 copies (requests R1, R2); not ticked)

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [x] 7.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 7.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: no database is used by this change; record that in the report and capture `git status` and the lockfile hash as the baseline
- [x] 8.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`) and record passed, failed and skipped
- [ ] 8.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests (not run: containers belong to lane l4 only; `verify:fast` stops at the root typecheck and lint)
- [x] 8.4 Verify the post-test state equals the baseline; restore and document any difference
- [x] 8.5 Confirm no container or volume of the project was started
- [x] 8.6 Write the report `openspec/changes/pos-mfl-country-plugin-chile/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists (blocked with 8.3 and 6.3)

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: this change serves no HTTP endpoint (a pure library). The curl step is N/A.

- [x] 9.1 Record N/A with this reason in the report
- [x] 9.2 Instead run a one-shot node script (not committed) that builds a receipt draft, signs it with the seeded material, prints the document size and the three verification results, and confirm they are `true`; record the output (no key text)

## 10. E2E Testing with Playwright MCP

- [x] 10.1 Record N/A: no user interface. Console Playwright runs belong to M13 and wave 6 (P23)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Update `packages/country-cl/README.md` (tables, seams, findings) with commands copy-pasted from a green run
- [x] 11.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 11.3 Run `openspec validate pos-mfl-country-plugin-chile --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
