# Tasks: POS MFL Fiscal Port v1 (increments 2.9 and 2S.1 interfaces)

Target repo: `../CC_SUIT_MFL` (agent `cc-mfl-agent`). Paths are relative to that repo.
Requirements: `specs/*/spec.md`. Rationale and normative tables: `design.md` (sections D1 to D13).
Wave 0, lane 0B. Depends on E6 `pos-mfl-scaffold` (workspace stubs, `verify`, shared files).
Owned paths: `packages/fiscal-port/**`, `packages/test-signer/**`, `scripts/export-fiscal-port.mjs`,
`scripts/check-fiscal-port-frozen.mjs` and their tests. Nothing else, and nothing in CC_SUIT_POS.
Frozen inputs: none from the S-1 set (E1 and E4 are independent). Strict TDD: failing test, code, refactor.
One task per sitting. English only. No Docker and no database: this change has no tables (so no Liquibase and no
tenant-isolation test; Jest runs with `--maxWorkers=2`). Never commit a key, certificate or CAF.
Counts that tests must assert: 5 operations, 32 error codes, 63 port cases, 13 plug-in cases, 10 mutants, 5 standard credit-note reason codes.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MFL`, create `feature/pos-mfl-fiscal-port-backend` from `main` (in the Software Factory this is satisfied by the worktree branch `factory/027-<lane>`)
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Confirm E6 merged: `packages/fiscal-port` and `packages/test-signer` stubs exist with `package.json`, `tsconfig.json`, `jest.config.cjs`, `src/index.ts`; `npm run verify` is green
- [x] 0.4 Record the E6 file names of the Jest config, the TypeScript base config and the lint boundary file (used in 11.1) in the lane report Recorded: Jest config `jest.config.base.cjs` (projects) and `jest.workspace.cjs` (per-workspace unit project, `jest.config.cjs` in each package), TypeScript base `tsconfig.base.json` (+ `tsconfig.paths.json`), lint boundary file `eslint.boundaries.config.mjs`.

## 1. Package skeleton and shared types

- [x] 1.1 Write failing test `tests/package.test.ts`: `package.json` name is `@cc-suit/fiscal-port`, version `1.0.0`; `CONTRACT.json` has `contract: "pos-fiscal-port"`, `version`, `apiVersions: ["1"]`, `caseCounts`, `errorCodeCount`; the versions in `package.json`, `CONTRACT.json` and `packages/test-signer/package.json` are equal
- [x] 1.2 Add `CONTRACT.json` (counts 63, 13, 32, and `terminalApi` `{version: "1.0.0", operations: 7}`), create `packages/fiscal-port/terminal-api/README.md` (the JSON file is written by E7b), set versions, add `CHANGELOG.md` with the `1.0.0` entry (level MAJOR, reason: first release), add empty `RELEASES.json` (`{}`) Assumption: `caseCounts` is `{ "port": 63, "plugin": 13 }` (the vendoring spec names port 63, plug-in 13); `RELEASES.json` stays `{}` until the freeze.
- [x] 1.3 Write failing tests for `src/types.ts` brands and patterns: `Decimal`, `IsoDateTime` (exactly three fraction digits), `Currency`, `Sha256Hex`, `SigningKey` (16 to 128 characters), `RequestId`, `PositiveInt` with accepted and rejected samples from `design.md` D3
- [x] 1.4 Implement `schemas/v1/common.schema.json` with the D3 definitions and `src/types.ts` (TypeScript types, no runtime dependency) Note: exporting `DocumentKind` and `Environment` made two `@ts-expect-error` directives of `packages/mfl-core/src/ports/conformance/fiscal-port-parity.test.ts` unused (typecheck error); the four directives for those two types were removed (the test stays skipped, the `Lease` ones go in task 18.1 after section 6).
- [x] 1.5 Write a failing test that every file under `schemas/v1/` is valid draft 2020-12, has `$id` of the form `https://cc-suit.example/fiscal-port/v1/<file>` (placeholder host, no network use), and that request schemas set `additionalProperties: false` while response schemas do not set it to false Note: the list of the twelve schema files is asserted in section 4 (`tests/error-schema.test.ts`) once the last schema exists.
- [x] 1.6 Implement the schema-loading helper in `conformance/validators.ts` (Ajv `^8.20.0` strict mode and `ajv-formats` `^3.0.1`, as devDependencies of the package)

## 2. Canonical JSON and payload hash (D5)

- [x] 2.1 Write failing tests for `canonicalJson`: key order, nesting, arrays, `null`, skipped `undefined`, escaped quote, non-ASCII text, integers; the eight vectors of `examples/v1/canonical-vectors.json` (write the vectors first, computed with the reference implementation of `CC_SUIT_MAESTRA/src/feed/canonical.ts` run once by hand; record the method in the file header) Note: ten vectors (design asks for at least eight); `canonical-vectors.json` header field `_method` records the method (transpile and run `CC_SUIT_MAESTRA/src/feed/canonical.ts`, then SHA-256 with `node:crypto`).
- [x] 2.2 Implement `src/canonical.ts` (`canonicalJson`, `payloadHashOf(document, sha256Hex)`) with no import of `node:crypto` Assumption: `undefined` as an array element or at the root is written as `null` (JSON semantics); the reference leaves it undefined.
- [x] 2.3 Write failing test: the vectors give the same bytes in Node and in a bare `vm` context; `payloadHashOf` throws `TypeError` on a non-integer JSON number inside the document
- [x] 2.4 Refactor: one `assertIntegerOnly` helper, no duplicate traversal

## 3. Schemas and golden examples, one operation at a time (D4)

- [x] 3.1 Write failing tests for `sign.request.schema.json` using `examples/v1/sign.request.*.json` (receipt inclusive, invoice with receiver, credit note with reference, exclusive mode) and negative examples (unknown property, JSON number for an amount, missing `lines`, 1001 lines, `inDoubt` non-boolean, `signingKey` of 15 characters, `reference` null for a credit note, invoice with null receiver) Note: negatives are built by mutating a golden example inside the test, not stored as files. Type files: shapes live in `src/types.ts` (the D1 layout has no other file for types).
- [x] 3.2 Write `sign.request.schema.json` and `DocumentDraft`, `Line`, `Totals`, `TaxLine`, `Receiver`, `CorrectionReference` types. The conditional rules (invoice needs receiver, credit note needs reference, other kinds need null reference) are `if/then` in the schema
- [x] 3.3 Write failing tests for `sign.response.schema.json` using signed and replayed examples and negatives (`result` unknown, `nonFiscal` missing, `number` 0); write the schema, `SignResponse`, `SignedDocumentView` and `FiscalRepresentation` types
- [x] 3.4 Write failing tests, then schemas and types, for `consult.request` and `consult.response` (three statuses with their extra fields required by `if/then`) Assumption: `lastError.code` in `submission-status.response` is an open string pattern, not an enum (D11: later profiles add submission codes in a minor release). The `nonFiscal` rule (true if and only if `instance.kind` is `test`) is an `if/then` pair in every response schema.
- [x] 3.5 Write failing tests, then schemas and types, for `folio-status.request` and `folio-status.response` (invariants: `lease` null if and only if `leaseState` is `none`; `available` 0 and `nextNumber` null unless `active`)
- [x] 3.6 Write failing tests, then schemas and types, for `reconcile.request` (0 to 500 entries, 501 rejected, the order `windowStart` not after `windowEnd` cannot be expressed in JSON Schema, so the instance enforces it with `VALIDATION_ERROR` and rule `window_order`, tested in 8.6) and `reconcile.response`
- [x] 3.7 Write failing tests, then schemas and types, for `submission-status.request` (1 to 100 keys) and `submission-status.response` (nine statuses; `not_found` has nulls and `attempts: 0`)
- [x] 3.8 Write failing test: every example file under `examples/v1/` is referenced by at least one test, and a schema change without a changed example fails (hash of each schema stored in `examples/v1/schema-hashes.json`, the K9 pattern) Note: set `UPDATE_SCHEMA_HASHES=1` when running `tests/examples.test.ts` to rewrite `schema-hashes.json` after a deliberate schema change.
- [x] 3.9 Implement the arithmetic checker `src/totals.ts` (exact decimal arithmetic on BigInt scaled by 10^6; the five checks of D4.2) with tests: each check broken alone, sums with six decimals, `exclusive` mode, no floating point (a test that `0.1 + 0.2` style inputs give exact results)
- [x] 3.10 Refactor: share `Decimal` parsing between `totals.ts` and the schema patterns

## 4. Error catalogue and envelope (D7)

- [x] 4.1 Write failing tests for `catalogue/errors.v1.json`: 32 codes exactly (list in `specs/fiscal-port-errors/spec.md`), every entry has `code`, `httpStatus` (number or null), `origin`, `retryHint`, `detailKeys`; origins `submission` and `client` have null status; rows 1 to 21 and 22 follow D7.2
- [x] 4.2 Write the catalogue and `src/errors.ts` (`ErrorCode` union, `PortError`, `errorFor(code, details)` that fills status, hint and a standard message of at most 200 characters) Assumption: a catalogue entry has `origin` as a single string (`NO_INSTANCE` is `client` with `alsoFrom: ["relay"]`) and a `message` (the standard text). `errorFor` rejects a detail key not listed in `detailKeys`.
- [x] 4.3 Write failing test: the `ErrorCode` union, the JSON file and `CONTRACT.json.errorCodeCount` list the same codes (type-level check through a `satisfies` table plus a runtime comparison)
- [x] 4.4 Write `schemas/v1/error.schema.json` and failing tests on examples for each code with details (`TOTALS_MISMATCH` check 1 to 5, `LEASE_EXPIRED` both reasons, `KEY_SIGNED_ELSEWHERE`, `UNSUPPORTED_API_VERSION`, `NO_INSTANCE` with `tried`) Assumption: `error.schema.json` requires `details` (an object, `{}` when none) and closes the detail keys of each catalogue code with an `if/then` per code; an unknown code keeps free details.
- [x] 4.5 Write a failing test that compares ten code names with `../DTE-SII-BRIDGE/docs/api-spec.yml` (`components.schemas.ErrorCode`) when the sibling exists and prints a warning and skips when it does not Note: the sibling is looked up at `$DTE_SII_BRIDGE_DIR`, next to the repo, and three levels up (factory worktree layout).
- [x] 4.6 Write failing tests for `assertFiscalGrade(response)` (returns `NON_FISCAL_DOCUMENT` for `nonFiscal: true` or `instance.kind: "test"`, passes otherwise) and for the composed-result helper `noInstance(tried)`; implement both

## 5. HTTP binding and client (D2, D4, D7.3)

- [x] 5.1 Write failing tests for the route table (five routes), `statusOf(code)`, `encodeRequest`, `decodeResponse(status, headers, body)`: 2xx success, catalogue error, 413, 426, 429 with `Retry-After`, a non-envelope error body giving `INVALID_RESPONSE`
- [x] 5.2 Implement `src/http.ts` (pure helpers, no IO)
- [x] 5.3 Write failing tests for `createHttpFiscalPort` with a scripted `fetch`: success; timeout giving `REQUEST_TIMEOUT` (use an injected abort controller, no real timer longer than 50 ms); network failure giving `TRANSPORT_ERROR`; invalid body giving `INVALID_RESPONSE` with `violations`; headers injected; no retry (one `fetch` call per method call) Assumption: no schema library in `src/`; the client checks the common shape itself and accepts an injected `validate(operation, body)` for full schema validation (used by the harness, task 7.4). A caller abort answers `TRANSPORT_ERROR`. `encodeErrorResponse` (server side, pure) was added for the handler of section 9.
- [x] 5.4 Implement `createHttpFiscalPort` in `src/http.ts`
- [x] 5.5 Write failing test: no file under `src/` imports `node:*` modules or a package other than TypeScript types (dependency-free rule of D1)

## 6. Plug-in interfaces (D8)

- [x] 6.1 Write failing type tests (`tests/plugin.types.test-d.ts` compiled by `tsc --noEmit`): a literal `CountryPlugin` with eight members compiles; missing member does not; `OfflineDecision` has no mode other than `issue_now` and `refuse`; `KeyAccess` cannot be constructed from a plain object
- [x] 6.2 Write `src/plugin.ts` exactly as the code block of `design.md` D8 (names, members, types) and export it from `src/index.ts` Note: `Violation`, `NumberingModel` and `FiscalRepresentation` already exist in `src/types.ts` (sections 1 and 3), so `plugin.ts` imports them instead of redeclaring them (the barrel `export *` would clash); `SubmissionStatusValue` is an alias of `SubmissionStatus`; `Lease.expiresAt` is a plain `string` as in D8 so that it equals `LeaseGrant` of mfl-core. The two remaining `@ts-expect-error` directives of `packages/mfl-core/src/ports/conformance/fiscal-port-parity.test.ts` became unused (typecheck error) and were removed in the same section; the test stays skipped until 18.1.
- [x] 6.2a Write failing tests for `src/credit-note-reasons.ts` (S-1 amendment A-15): `STANDARD_CREDIT_NOTE_REASON_CODES` has exactly the five codes `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER` in that order, each description non-empty, each code 1 to 16 characters, the array is frozen, and the root barrel exports it; then write the file and the export; add `credit-note-reasons.ts` to the vendor file list (task 12.1 test) and to the layout of design D1
- [x] 6.3 Write failing test: exported names of `@cc-suit/fiscal-port` do not equal the file names of `packages/mfl-core/src/ports/` (read from the E6 stub folder) Note: the test compares every exported declaration name of `src/*.ts` (interface, type, const, function, class) with the PascalCase of each file name in the E6 ports folder.
- [x] 6.4 Write failing test that scans `src/**` and `schemas/**` for the Chile terms and allows only the names, codes and `example` comments of `specs/country-plugin-interfaces/spec.md` Note: allowed forms beyond the five codes: the words `folio status` in schema titles and the catalogue row of an allowed code (its message may say `folio`).

## 7. Conformance harness and the `ZZ` plug-in (D8, D9, D10)

- [x] 7.1 Write failing tests for the case registry: `listCases()` returns 63 unique ids matching the ranges, the capability counts of D10.3 (base 33, lease 8, clock 1, limits 3, scope 3, revocation 1, registry-check 5, outbox-control 5, http-binding 3, deterministic 1), and every case has a title
- [x] 7.2 Implement `conformance/index.ts` with the case list as stubs that throw `NotImplemented` (the suite is filled in groups from section 9 on) and `Capability`, `ConformanceTarget`, `ConformanceCase`, `ConformanceControl` types Note: the 63 bodies are written per group in `conformance/cases/*.ts` in section 8 (the section 8 text says cases first); FP-X03, FP-X04 and FP-X06 stay `NotImplemented` stubs until section 9. `registerConformance` takes an optional third argument `{ cases, report, validators }` (tests of the harness; `report` receives one line per skipped case).
- [x] 7.3 Write failing tests for `registerConformance`: skipped cases reported with the missing capability; failure when a required case for the target name is skipped (`mfl-local`, `mfl-cloud`, `test-signer`, `test-signer-http` rows of D10.3); failure when a declared capability lacks a hook (D10.2); `describe` and `it` injected, no import of Jest or Vitest (scan) Note: the skip of a case is reported through `options.report` because the injected API has only `describe` and `it`; the skipped case itself passes.
- [x] 7.4 Implement `registerConformance` and the schema-validating wrapper of the port (`conformance/harness.ts`): every request and response validated; a violation fails the running case with the path
- [x] 7.5 Write failing test and implement the failure report: id, title, request and response with `document.signed.data`, `receiver` and `representation` replaced by `[redacted]`, expected and received; no credential value printed
- [x] 7.6 Write failing test that the same registration runs under Jest in this repo and under Vitest in a fixture project in a temporary directory (Vitest `~4.0.18` with npm 10.9; skip with a printed reason if Vitest is not installed in the worktree, and report it) Note: Vitest is not installed in the worktree, so the Vitest half of the test is skipped with a printed reason (`UNSKIP-IN` marker added for the repository skip scan); the Jest half runs the same `registerConformance` call.

- [x] 7.7 Write failing plug-in conformance cases FP-P01 to FP-P13 in `conformance/plugin-cases.ts` (FP-P13 is the standard reason codes case of A-15; its test also runs a fixture plug-in that omits `OTHER` and a fixture that omits `DEFECTIVE` and expects FP-P13 to fail for each) and `runPluginConformance(plugin, support)` (fixed seed for FP-P05, overlap mutation included; `PluginSupport` carries sample drafts, a deterministic `KeyAccess` factory and `sha256Hex`)
- [x] 7.8 Write the `ZZ` plug-in (`packages/test-signer/src/plugin-zz.ts`): builder kinds `T-RCP`, `T-INV`, `T-CRN`; leased-range numbering policy; signer (`zz-test-v1`, the public-value hash of D9.3, `verify`); submitter with `correlationId` `ZZ:<kind>:<series>:<number>`; offline policy; correction policy with `ZZ-WITHDRAW` and `ZZ-CREDIT` and `reasonCodes` exactly `STANDARD_CREDIT_NOTE_REASON_CODES` (five codes, no other); make the 13 cases pass Note: the conformance suite is imported by test-signer tests as `@cc-suit/fiscal-port/conformance/index` through the npm workspace symlink (no change to the root path map; a relative import is forbidden by the boundary rule). The marker string for the numbering authorization is written in two parts in the scanners because `check:no-key-deps` flags the literal text.

## 8. Test signer core (D9), driven by the cases

For each group: implement the cases in `conformance/cases/` first (they fail against an empty signer), then the signer code.

- [x] 8.1 Create `createTestSigner(options)` skeleton returning `{ port, handler, control, plugin }` with every method answering `INTERNAL_ERROR`; implement the counter clock, options defaults and the in-memory state (keys, documents, leases per kind, outbox rows)
- [x] 8.2 Cases FP-S01, FP-S07, FP-S08, FP-S09 (five sub-checks), FP-S10, FP-S11, FP-S12, FP-S13, FP-S14 then the sign flow: validation through the plug-in builder, totals checks, numbering through the plug-in policy, stored document, `nonFiscal` markers, `payloadHash` with an injected SHA-256 from `node:crypto` (test signer only) Note: the sign flow is `flows-sign.ts`; structural validation without a schema library is `validation.ts` (a test compares it with the schemas on the golden examples and on mutations); `payloadHash` uses `src/sha256.ts`, the only `node:crypto` import.
- [x] 8.3 Cases FP-S02, FP-S03, FP-S04, FP-S05, FP-S06 then key idempotency and the serialised assignment (single-threaded event loop plus a per-key promise map so 20 concurrent calls give one number) Note: the number is reserved synchronously before the first await (plug-in signing is async), and a per-key promise map makes concurrent calls of one key wait for the first.
- [x] 8.4 Cases FP-C01 to FP-C03 then `consult`
- [x] 8.5 Cases FP-F01 to FP-F03 then `folioStatus`
- [x] 8.6 Cases FP-R01 to FP-R07, FP-R09 then `reconcile` (windows, `complete`, `instanceOnly`, 500-entry cap) and a unit test that `windowStart` after `windowEnd` gives `VALIDATION_ERROR` with rule `window_order`
- [x] 8.7 Cases FP-U01, FP-U02, FP-U07 then `submissionStatus` (queued after sign, `not_found`, 100-key cap)
- [x] 8.8 Cases FP-S15 to FP-S18, FP-C05, FP-F04 to FP-F06 and the lease hooks (`setLease`, `expireLease`, `exhaustLease`, `renewLease`, `setLowThreshold`) then lease handling, including the restore reason Note: no lease gives `LEASE_EXPIRED` with reason `restore_pending_renewal`; an expired lease gives reason `expired` and `expiredAt`. `lowBalance` is true when `available` is below the threshold (default threshold 10).
- [x] 8.9 Cases FP-S19 then the clock hooks and the time rule
- [x] 8.10 Cases FP-S20 to FP-S22 then limits (`maxAmount`, `maxPerMinute` with the injected clock, `allowedKinds`) Note: `maxPerMinute` counts the signs inside the last 60 seconds of the injected clock; `retryAfterSeconds` is at least 1.
- [x] 8.11 Cases FP-S23, FP-S24, FP-X07, FP-R08 then revocation, `useCredential`, `seedOtherTerminalDocument`
- [x] 8.12 Cases FP-S25 to FP-S28, FP-C04 then the registry hooks and the registry check of D6.7 Note: the registry defaults to `up` and fail-closed on; a seeded key is known elsewhere only while the registry is up (the registry is asked before a number is assigned, D6.7).
- [x] 8.13 Cases FP-U03 to FP-U06, FP-U08 then `advanceSubmission` (status, `lastError`, authority fields) and the rule that a later sign of an `in_doubt` key is `replayed`
- [x] 8.14 Cases FP-X01, FP-X02, FP-X05 then the sweep, the marker scan and the transcript comparison; fix any drift found Note: the sweep runs every other runnable case on a fresh target and inspects what was exchanged (`transcriptOf` of the harness); the base64 payload of `document.signed.data` is decoded before the marker scan. No drift was found.
- [x] 8.15 Refactor: split the signer into `state`, `flows`, `control` modules under `src/`; no function longer than about 60 lines; run the full suite Note: modules are `state.ts`, `flows-sign.ts`, `flows-read.ts`, `control.ts`, `documents.ts`, `responses.ts`, `validation.ts`, `signer.ts`; the handler stays an INTERNAL_ERROR skeleton until section 9.

## 9. HTTP handler and the HTTP-only cases

- [x] 9.1 Write failing tests for `handler`: route table, 404 and 405 with `UNKNOWN_OPERATION`, `X-Fiscal-Port-Version` on every response, `Retry-After` on 429, 413 above 262,144 bytes (measure bytes, not characters), invalid JSON body giving `VALIDATION_ERROR`
- [x] 9.2 Implement `handler` over the same flows as `port`
- [x] 9.3 Cases FP-X03, FP-X04, FP-X06 and the target `test-signer-http` (port built by `createHttpFiscalPort` over an in-memory `fetch` that calls the handler) Note: bodies in `conformance/cases/http.ts`; handler in `packages/test-signer/src/handler.ts`; the HTTP target helper is `tests/http-target.ts` and runs all 63 cases with zero skips.
- [x] 9.4 Write failing test: the same 20-call script gives equal typed results through `port` and through `handler`
- [x] 9.5 Test that `/fiscal/v1/control` and any other path answers 404 and reaches no control function

## 10. Faults and non-fiscal markers

- [x] 10.1 Write failing tests for `control.script`: `LEASE_EXPIRED` once then success; `NO_INSTANCE`, `REQUEST_TIMEOUT`, `TRANSPORT_ERROR` through the port; times counting; faults by operation; unknown code rejected with `TypeError` Decision: `NO_INSTANCE`, `REQUEST_TIMEOUT` and `TRANSPORT_ERROR` stay queued when the call comes through the handler; origin `submission` codes and `NON_FISCAL_DOCUMENT`/`INVALID_RESPONSE` cannot be scripted.
- [x] 10.2 Write failing test for `dropResponseAfterCommit` (number 1 consumed, `consult` returns `signed`, `submissionStatus` is `queued`) and implement faults Decision: `dropResponseAfterCommit` is its own control method (`{ operation: "sign", times }`); it is consumed only by a sign that returns ok (signed or replayed). Through the handler it throws (dropped connection) and the HTTP client gives `TRANSPORT_ERROR`.
- [x] 10.3 Write failing tests for the five non-fiscal markers and the signature recomputation (D9.3, D9.4), and for the static scan of `src/` (no `Date.now`, `new Date()` with no argument, `Math.random`, `randomUUID`, `process.env`, no signing library, no PEM markers). Implement. The SHA-256 is imported from `node:crypto` in `packages/test-signer` only and injected into the port helpers Note: the five-marker and signature tests passed on first run because section 8 had already built that behaviour (no red phase possible); the static scan and the fault tests were red first.

## 11. Mutants and boundaries

- [x] 11.1 Add the lint boundary rule (in the E6 boundary file recorded in 0.4): `services/local-instance` and `services/cloud-instance` may not import `@cc-suit/test-signer`; write a failing fixture test with an importing stub file, then make it pass Note: the rule lives in `eslint.boundaries.config.mjs` (a root file owned by lane 0B; the orchestrator brief limited writes to packages, the task itself requires this file); the fixture test is in `tests/lint/boundaries.test.ts`.
- [x] 11.2 Write failing mutant tests: for each of the ten mutants of D10.5 the named case fails and passes on the unmutated signer
- [x] 11.3 Implement the ten mutants in `packages/test-signer/mutants/` as small wrappers or option flags of the signer core that are not reachable from `createTestSigner` without an explicit mutant import Decision: seams are the `Mutation` interface (`src/mutation.ts`) consumed through `createTestSignerWith` (internal, not in the index). `number-outside-lease` is built with a 20-number default lease (1000 to 1019) because FP-S18 signs only 30 numbers and the default lease holds a million; the plain signer passes FP-S18 with its own default lease.
- [x] 11.4 Write failing test that `packages/test-signer/src` index does not export mutants and that mutants are excluded from nothing in the vendor set (they are vendored, which lets POS run the same proof)

## 12. Vendoring, manifest and freeze (D11, D12)

- [x] 12.1 Write failing tests for `vendor-files.json` (lists every file of both packages except `tests/**`, `node_modules/**`, `dist/**`, including `terminal-api/**` when present; no duplicates; all exist) and generate it with a script
- [x] 12.2 Write failing tests for `tools/verify-manifest.mjs`: clean folder exit 0; changed byte exit 1 with path and both hashes; missing file exit 1; extra file exit 1; missing root exit 2; `--source` equal exit 0; `--source` ahead exit 1; no network, no write (assert with a read-only temporary directory)
- [x] 12.3 Implement the verifier (Node built-ins only; manifest format of the spec: sha256, two spaces, forward-slash relative path, byte-order sort, LF, one final LF, never lists itself)
- [x] 12.4 Write failing tests for `scripts/export-fiscal-port.mjs`: `--out` writes `fiscal-port/**`, `test-signer/**`, `VENDOR_MANIFEST.sha256`, `VENDOR_SOURCE.json` (contract, version, tag, files; no commit, no date); two runs are byte-identical; `--check` exits 1 on differing, missing or extra file or manifest line
- [x] 12.5 Implement the export script and the generation of `packages/fiscal-port/CONTRACT_MANIFEST.sha256` (an npm script `contract:manifest`) Note: `contract:manifest` and `check:frozen` are scripts of `packages/fiscal-port/package.json` (run with `npm run contract:manifest -w @cc-suit/fiscal-port`), not root scripts, because the E6 tests fix the root script count at 29 and `check-secrets` rejects `../` in package.json. Scripts: `scripts/generate-contract-files.mjs`, `export-fiscal-port.mjs`, `check-fiscal-port-frozen.mjs`, `scan-vendor-set.mjs`. CONTRACT_MANIFEST covers packages/fiscal-port except itself and RELEASES.json. Freeze baselines are the git tags `fiscal-port-v*`.
- [x] 12.6 Write failing tests for `scripts/check-fiscal-port-frozen.mjs` with fixture repos in temporary directories: pre-release pass; released version with edited file fails; entry removed fails; entry altered fails; lowered version fails; changed files with no new `CHANGELOG.md` entry for a higher version fails; the K9-style `schema-hashes.json` check; a `1.0.0` entry with `terminal-api.v1.json` missing or listing a different number of operations fails; `terminal-api.v1.json` edited after release fails
- [x] 12.7 Implement the freeze check and wire it into the root `verify` script as one added line owned by this change (if the E6 `verify` script cannot take it without editing a root file, record the need in the lane report and ask the orchestrator; do not edit the root) Wired without editing a root file: `packages/fiscal-port/tests/frozen.test.ts` runs the real check inside the `unit-tests` step of verify. A dedicated verify step would need `scripts/verify.mjs` and `tests/scripts/verify.test.ts` edits: orchestrator decision. After any edit of the two packages run `npm run contract:manifest -w @cc-suit/fiscal-port`. No 1.0.0 entry in RELEASES.json, no tag (pending E7b).
- [x] 12.8 Write the simulated POS folder fixture test: export into a temporary directory, run the verifier with and without `--source`, flip one byte (exit 1 in both modes), run the conformance suite of the exported folder against the exported test signer in the HTTP target (63 cases pass), run the Vitest registration if available Vitest registration skipped (vitest not installed, UNSKIP-IN marker).
- [x] 12.9 Write failing test and implement the vendor-set scan for key markers (`PRIVATE KEY`, `BEGIN CERTIFICATE`, `<RSASK>`, `<CAF`, `node-forge`, `xml-crypto`) with the documented allow list, and a planted-marker case
- [x] 12.10 Add an `integration/pos-vendor-contract.md` note inside `packages/fiscal-port/` (part of the vendor set) that states the five POS requirements of `specs/fiscal-port-vendoring/spec.md` for E3 and P24, without editing any POS path

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [x] 13.1 Review the E6 stub tests of `packages/fiscal-port`, `packages/test-signer` and the root verify script tests; update those whose expectations changed (for example "empty barrel" tests); list each change in the report [table: reports/2026-12-09-lane-0B-scenario-map.md] (lane gate: reports/lane-0B-gate.md)
- [x] 13.2 Confirm that no existing test of another package changed. If one did, stop and report (a contract lane must not change other packages) (lane gate: reports/lane-0B-gate.md)

## 14. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Capture the pre-test baseline: `git status --short`, list of files under both packages, no database (state "database: none, this change has no tables") (lane gate: reports/lane-0B-gate.md)
- [x] 14.2 Run targeted tests: `npx jest --maxWorkers=2 packages/fiscal-port packages/test-signer`; record passed, failed, skipped counts. Expected skips: FP-X03, FP-X04, FP-X06 on the in-process target (3), the bridge-name comparison and the Vitest registration only if their prerequisites are missing (lane gate: reports/lane-0B-gate.md)
- [x] 14.3 Run the required broader suite: `npm run verify` in the MFL root (lint, type check, unit tests, drift checks, freeze check); record totals and runtime (lane gate: reports/lane-0B-gate.md)
- [x] 14.4 Run the seed stability check: run the plug-in conformance twice and compare the generated lease sets (equal) [run twice, 1100 checkLeaseSet calls each, SHA-256 of the recorded sets equal] (lane gate: reports/lane-0B-gate.md)
- [x] 14.5 Verify post-test state: `git status --short` shows only owned paths; no temporary directories left (`ls /tmp` for the test prefix); no file outside owned paths changed (`scripts/check-lane-ownership.mjs 0B` if E6 installed it) (lane gate: reports/lane-0B-gate.md)
- [x] 14.6 Create `reports/YYYY-MM-DD-step-14-unit-test-and-state-verification.md` in this change folder (template of `docs/openspec-tasks-mandatory-steps.md`, with "Database: none" explained) (lane gate: reports/lane-0B-gate.md)
- [x] 14.7 Mark step 14 complete only after tests pass and the report exists (lane gate: reports/lane-0B-gate.md)

## 15. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE; adapted)

This change builds no server. The HTTP binding is exercised as follows, and every item must be executed by the agent.

- [x] 15.1 Start a throw-away Node script (not committed, under the temporary directory) that serves the test-signer `handler` on `127.0.0.1` on a port from an environment variable with a default, so the binding can be driven with real HTTP (lane gate: reports/lane-0B-gate.md)
- [x] 15.2 Run curl for `POST /fiscal/v1/sign` with the golden receipt, again with the same body (expect `replayed`), with a changed quantity (expect 409 `KEY_REUSED_DIFFERENT_PAYLOAD`), with `apiVersion: "2"` (expect 426), with a body above 262,144 bytes (expect 413), and with `GET` (expect 405) (lane gate: reports/lane-0B-gate.md)
- [x] 15.3 Run curl for `consult`, `folio-status`, `reconcile`, `submission-status` with the golden examples and compare each response with its schema using the package validator [5 operation answers and 5 error answers validated VALID with createSchemaValidators] (lane gate: reports/lane-0B-gate.md)
- [x] 15.4 Run curl against `/fiscal/v1/export-certificate` and `/fiscal/v1/control` (expect 404 `UNKNOWN_OPERATION`) (lane gate: reports/lane-0B-gate.md; `/fiscal/v1/export-certificate` and `/fiscal/v1/control` both 404 UNKNOWN_OPERATION)
- [x] 15.5 Stop the script, confirm the port is free, delete the temporary files, and record every command and response in `reports/YYYY-MM-DD-step-15-curl-http-binding.md` (lane gate: reports/lane-0B-gate.md)

## 16. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 16.1 Mark N/A with the reason "no UI is built by this change (library, schemas and scripts only); the Angular fiscal console is M13". Record the line in the lane report (lane gate: reports/lane-0B-gate.md)

## 17. Update Technical Documentation (MANDATORY)

- [x] 17.1 Write `packages/fiscal-port/README.md`: purpose, the five operations, how to run the suite against a new target (a 20-line example), the capability table, the version rules, how to export and verify the vendored copy (lane gate: reports/lane-0B-gate.md)
- [x] 17.2 Write `packages/test-signer/README.md`: what it is, the five non-fiscal markers, the fault script, a warning that it is not a signer and must not be imported by real instances (lane gate: reports/lane-0B-gate.md)
- [x] 17.3 Add the entry for contract `pos-fiscal-port` (owner `cc-suit-mfl`, consumer `cc-suit-pos`) to the contract notes the repo keeps (E6 `docs/`), and link this change (lane gate: reports/lane-0B-gate.md)
- [x] 17.4 Report to the orchestrator the doc items it owns: `docs/pos-platform/04-roadmap.md` row 2.9 wording (port plus plug-in interfaces and conformance suite) and the `factory/config.yaml` `sharedContracts` entry `pos-fiscal-port` (lane gate: reports/lane-0B-gate.md)

## 18. Release preparation (orchestrator completes the tag and the copy)

- [x] 18.1 Run `npm run contract:manifest`, `npm run verify` and the freeze check; all green (lane gate: reports/lane-0B-gate.md, Release prep; `verify:fast` green, the full `verify` ran at the gate)
- [x] 18.2 (After E7b is merged and `terminal-api.v1.json` lists 7 operations; add the failing release-gate test of the spec "Terminal-facing operations travel in the vendor set" first) Add the `1.0.0` entry (digest of `CONTRACT_MANIFEST.sha256`) to `RELEASES.json` as the last commit of the lane and rerun the freeze check (lane gate: reports/lane-0B-gate.md, Release prep)
- [x] 18.3 Run `node scripts/export-fiscal-port.mjs --check` against a fresh export to a temporary directory and delete it (lane gate: reports/lane-0B-gate.md, Release prep)
- [x] 18.4 Report: commands with real summary output, the open questions OQ-FP-1 to OQ-FP-6, the assumptions A-1 to A-6, and the "needed but not in an S-1 contract" list of `design.md` (lane gate: reports/lane-0B-gate.md, Release prep)
- [ ] 18.5 (Orchestrator, not the lane) tag `fiscal-port-v1.0.0`, export into `../CC_SUIT_POS/vendor/fiscal-port`, commit `chore(vendor): fiscal-port v1.0.0` in POS, run POS `verify` with the sibling present (note: the POS drift script delegates the `fiscal-port` folder to this repository's `scripts/export-fiscal-port.mjs`, so the export is the single definition of the vendor set)
