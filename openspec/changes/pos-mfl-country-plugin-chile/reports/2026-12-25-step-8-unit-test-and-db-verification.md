# M02 step 8 report: unit tests and state verification (lane l3, MFL run 1)

Worktree `.factory-worktrees/mfl1/l3/CC_SUIT_MFL`, branch `mfl1/l3` (not `factory/027-L3`). Bridge sibling at `5d9d57c`, clean before and after; every command ran with `BRIDGE_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE`.

## Database and containers (8.1, 8.5)

None used, none started. `package-lock.json` is changed in the worktree by the M01 `npm install` (uncommitted) and was restored to the baseline hash `13899ca6...45465` before the handoff.

## Results

| Command | Result |
|---|---|
| `npx jest --maxWorkers=2` in `packages/country-cl` | 11 suites, 91 tests, 91 passed, 0 failed, 0 skipped, 32 s |
| `npx jest --maxWorkers=2` in `packages/signing-cl` (M01 plus `verify.ts`) | 16 suites, 125 tests, 125 passed, 98 s |
| `npx tsc --noEmit -p tsconfig.json` in both packages | clean |
| `eslint --config eslint.boundaries.config.mjs` over both packages and the two scripts, ignoring the 18 byte-identical copies | clean |
| `npm run check:secrets`, `check:no-key-deps`, `check:bridge-parity` | ok; `signing-cl parity: 18 identical, 1 adapted` |
| Plug-in conformance (`tests/plugin-conformance.test.ts`) | unwrapped `createChilePlugin(deps)`: 11 of 13 (FP-P08 and FP-P09 sign with environment `test`, which D4 refuses; FP-P09 also hits `<CAF`). With the `test` to `certification` mapping at the test boundary: 12 of 13 (FP-P09, finding F-M02-2). The three mutants make FP-P06, FP-P11 and FP-P12 fail |
| `npm run verify:fast`, `npm run verify` (8.3) | not run to the end: root `typecheck` and `lint` are red on the M01 copies (requests R1, R2 of the M01 report); `verify` needs containers (lane l4 only) |

Whole-repository run before M02 (see the M01 report): 4 failed suites outside the lane (stub test of the parity script, boundaries lint, shared-files siblings, docker slot timing).

## Why 11 of 13 unwrapped and 12 of 13 wrapped

Two conflicts with the frozen suite: (1) FP-P08 and FP-P09 sign with environment `test`, the Chile profile refuses it (D4); (2) FP-P09 below.

FP-P09 scans the signed bytes for `<CAF` among the key markers. The SII stamp (`TED/DD/CAF`) embeds the public CAF element by design, so no document the bridge profile signs can pass it. The private block (`RSASK`) is absent and proven so by the same test with the three private markers. The case lives in the frozen `packages/fiscal-port/conformance/plugin-cases.ts` (forbidden for lanes): request to the orchestrator to replace `<CAF` by the private-block marker. FP-P13 initially failed too (`duplicate_for_sale` has 18 characters, the port allows 16): fixed in the artifacts, the code is `duplicate_sale`.

## Manual run (9.2)

One-shot script (not committed, esbuild bundle in the scratchpad): receipt draft, 0 violations, signed document 4,394 bytes, hash prefix `710ebb4641fa`, verification `{"valid":true,"failures":[]}`. No key text printed.

## Mutation spot check (7.3)

| Mutation | Failed |
|---|---|
| receipt `typeCode` 39 to 40 in `kinds.json` | `builder.test.ts`, `profile-data.test.ts` (4 tests) |
| expiry boundary `>=` to `>` | `numbering.test.ts` (1) |
| `in_doubt` no longer returns no options | `correction.test.ts` (1) |
| status answer made decisive | `submitter.test.ts` (1) |
| clock check disabled | `offline.test.ts` (1) |
| environment `test` no longer refused | `signer.test.ts` (1) |
| signer import added to `submission.ts` | `submission.test.ts` closure (1) |

Restored with `git checkout`, tree clean.

## Scenario to test map (7.1)

| Spec | Scenarios | Test file |
|---|---|---|
| chile-document-builder | Kinds, No rate in code | `builder.test.ts`, `profile-data.test.ts` |
| | Fractional pesos, Weighed quantity, Missing receiver, Exempt only, Determinism | `builder.test.ts` |
| | Deterministic bytes, Receipt totals, Anonymous receiver, No key or issuer in bytes, Credit note reference | `builder.test.ts` |
| chile-numbering-and-offline | Property test, Mutation case, Expiry boundary, Last number, Low balance | `numbering.test.ts` |
| | Order of checks, No lease, Issue with constraint, No deferral and no N2 | `offline.test.ts` |
| chile-signer-and-submitter | Byte parity (V01, V05, V08), Environment test refused, Foreign handle, Missing issuer field | `signer.test.ts` |
| | Issuer fields, Issuer data cached, Reader unavailable, Missing member | `issuer.test.ts` |
| | Representation, No key in result or logs, Tamper, Wrong number | `signer.test.ts` |
| | Stability and uniqueness, Plan, Notification accepted, Duplicate number, Unknown body, Status never decisive, Backoff, Attempts exhausted | `submitter.test.ts` |
| | Closure, Same behaviour | `submission.test.ts` |
| chile-correction-policy | the four option scenarios, Reference complete, Five standard codes, Mapping is data, Unknown reason | `correction.test.ts`, `builder.test.ts` (mapping change) |
| | Conformance green (12 of 13), Mutants fail | `plugin-conformance.test.ts` |

## Deviations and findings

Findings F-M02-1 to F-M02-9 are written in `design.md` ("Findings of the build"). Task notes: 1.1 says seven JSON files, there are eight; 5.2 uses inline fixtures shaped like the `api-spec.yml` schemas (no schema excerpt validation); 4.2a has no `getLegalEntityIssuer.success` example in the repository, the fixture follows the `IssuerData` schema; 6.3 is 12 of 13; 6.6 and 8.3 are blocked by root typecheck and lint (R1, R2) and containers.

## Requests for the orchestrator

1. Fiscal port (frozen): FP-P09 marker `<CAF` (F-M02-2); FP-P08 and FP-P09 sign with environment `test` while a real profile refuses it (F-M02-3); `Receiver` lacks `giro` and `comuna` the bridge requires for DTE (F-M02-1). Until then every document 33 or 61 signed in certification or production carries the placeholders "Sin giro informado" and "Sin comuna informada" as the buyer data: nothing may be deployed before the amendment.
2. `exactOptionalPropertyTypes` in `tsconfig.base.json` (F-M02-8, R2 of the M01 report: an `exclude` does not work); the ignores for the copies in `eslint.boundaries.config.mjs`, not the shared `eslint.config.mjs` (R1).
3. Lockfile: `packages/country-cl/package.json` now depends on `@cc-suit/fiscal-port 1.0.0` and `@cc-suit/mfl-signing-cl 0.1.0` (workspace links already exist); plus the M01 pins.
4. Root `tests/scripts/check-bridge-parity.test.ts` still asserts the retired stub (R3 of the M01 report).
5. M05: pass the `KeyHandle` of `createKeyHandle` as `SignerContext.keys` unchanged (OQ-M02-7).

## Not applicable (9.1, 10.1)

No HTTP endpoint (curl N/A, replaced by the one-shot script above) and no user interface (Playwright N/A, M13 and wave 6).

## Subpath

`@cc-suit/country-cl/submission` resolves through the root file `packages/country-cl/submission.ts` (a re-export of `src/submission.ts`), because the repository resolves modules with Node10 rules, which ignore the `exports` map; `tests/submission.test.ts` imports it by package name.
