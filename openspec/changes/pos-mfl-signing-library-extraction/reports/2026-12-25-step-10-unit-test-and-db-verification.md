# M01 step 10 report: unit tests and state verification (lane l3, MFL run 1)

Worktree `.factory-worktrees/mfl1/l3/CC_SUIT_MFL`, branch `mfl1/l3`, base `a0a1653`. Bridge `../DTE-SII-BRIDGE` at `5d9d57c53bdaedad82c37cc9811f61adb741ff18`, branch `main`, clean before and after (`git status --porcelain` empty). The worktree has no sibling bridge, so every command ran with `BRIDGE_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE`.

## Database and containers (10.1, 10.5)

No database is used. No container or volume was started. Baseline lockfile hash `13899ca6...45465`; `npm install` changed `package-lock.json` in the worktree (uncommitted, restored before the handoff).

## Results

| Command | Result |
|---|---|
| `npx jest --maxWorkers=2` in `packages/signing-cl` (16 suites, BRIDGE_DIR set, final run after M02) | 125 passed, 0 failed, 0 skipped, 98 s (includes `verify.test.ts`, finding F-4) |
| `npm run check:bridge-parity` (with and without `PARITY_REQUIRE_SIBLING=1`) | `signing-cl parity: 18 identical, 1 adapted`, exit 0 |
| Without the sibling | `WARN: ../DTE-SII-BRIDGE not found ...`, exit 0 (copies still checked) |
| `npm run check:secrets` | ok |
| `npm run check:no-key-deps` | `2 roots, runtime closure 2 packages, 0 markers, web/ checked` |
| `npm run check:ownership` | `10 lanes checked: schema valid, no same-wave overlap, orchestrator self-run clean` |
| `npm run typecheck -w @cc-suit/mfl-signing-cl -w @cc-suit/country-cl` | clean (each package got a `typecheck` script; its `tsconfig.json` sets `exactOptionalPropertyTypes: false`, as the bridge) |
| `npm run typecheck` (root) | RED: 3 errors in copies (`caf.service.ts`, `document-validation.ts`, `xml-bytes.ts`) with `exactOptionalPropertyTypes: true`; root `tsconfig.json` is not a lane file |
| `npm run lint` | RED: 30 errors, all in 5 byte-identical copies (strict-type-checked rules); with `--ignore-pattern` for the 18 copied paths the rest of the package and the two scripts lint clean |
| `npm run test:unit` (whole repository) | 1110 passed, 5 failed, 1 skipped; 72 suites passed, 4 failed (see below) |
| `npm run verify:fast` | not run to the end: steps 2 (typecheck) and 3 (lint) are red for the reasons above |
| `npm run verify` (10.3) | not run: it starts containers and run rules give containers to lane l4 only |

Whole-repository failures (none is in a lane file): `tests/scripts/check-bridge-parity.test.ts` (2 tests, asserts the retired `PENDING: M01` stub, root test of lane 0B); `tests/lint/boundaries.test.ts` "lints clean" (the 30 copy findings); `tests/scaffold/shared-files.test.ts` (sibling repositories absent in the worktree); `tests/docker/with-docker-slot.test.ts` (timing under load, unrelated).

## Manual runs (11.2)

`node scripts/generate-bridge-vectors.mjs --out <scratch>` printed `14 vectors written`, `diff -r` against `packages/signing-cl/vectors` showed no difference, bridge `git status --porcelain` empty. `TZ=Asia/Tokyo` and `TZ=UTC` outputs equal (test `generator.test.ts`). Vector marker scan (`BEGIN`, `RSASK`, `privateKey`) over `vectors/`: no hit.

## Mutation spot check (9.3)

| Mutation | Test that failed |
|---|---|
| one byte appended to a copied file (`ted.service.ts`) | `manifest.test.ts` (1 failed) |
| one digit of `documentSha256` changed in `V01.json` | `vectors.test.ts` V01 (1 failed) |
| leak check in `useSigningMaterial` disabled | `key-use.test.ts` "returns the material" (1 failed) |
| unknown-handle check disabled | `key-use.test.ts` "E6 fake custody" (1 failed) |
| copy check of the parity script disabled | `parity-script.test.ts` COPY_CHANGED (1 failed) |

All restored (`git checkout`), tree clean.

## Scenario to test map (9.1)

| Scenario | Test file |
|---|---|
| Manifest matches the tree; Identical to the original; Adapted file is minimal | `manifest.test.ts`, `config.test.ts` |
| Absent files; Import scan | `not-copied.test.ts` |
| Pins equal the bridge; Never shipped to POS | `package.test.ts`; `check:no-key-deps` |
| One module; No switch | `one-module.test.ts` |
| Generator leaves the bridge untouched; Reproducible; Wrong bridge commit | `generator.test.ts` |
| No key material in the vectors | `check:secrets` and the marker scan above |
| Byte equality; Error vector; Seeded keys are deterministic | `vectors.test.ts`, `seeded-keys.test.ts`; `dual-run.test.ts` (V01, V05, V08 with a random key pair) |
| Three checks pass; Tamper detection | `vectors.test.ts` (39 + 39 assertions) |
| Label present | `vectors.test.ts` |
| Scoped use; Foreign handle; Material cannot be returned; Serialisation | `key-use.test.ts` |
| Log scan | `log-hygiene.test.ts` (14 vectors) |
| Import boundary | `boundary.test.ts` |
| Clean; Copy edited; Bridge edited; Unlisted file; Warning; Required | `parity-script.test.ts` |
| Script name resolves | `npm run check:bridge-parity` above |

Not tested: the "heap-snapshot string search" of the handle scenario (the test process itself holds the material, so a search proves nothing); JSON, `util.inspect` and `Object.prototype.toString` views are tested instead.

## Order independence (9.2)

No test depends on order, a port, the branch name or a `GIT_*` variable (`tests/helpers/run.ts` drops every `GIT_*` variable). Tests that need the sibling run through `itWithBridge` and skip with a warning when it is absent.

## Spec bugs fixed in the artifacts (CLAUDE.md section 7)

- F-2: `document-validation.ts` imports `utils/validate.ts`, listed as not copied. It is copied: 18 identical + 1 adapted = 19 files, 2,604 identical lines; proposal, design D1, tasks and specs updated (17 to 18, 18 to 19, 2,491 to 2,604, parity line `18 identical, 1 adapted`).
- `schema-validation.service.ts` reads `SCHEMA_VALIDATION_MODE`; `logger.ts` reads no variable: the "No switch" scenario names the first.
- The one-module scenario now greps code references (comments in `caf.service.ts` and `ted.service.ts` name `SHA1withRSA` and the copies cannot be edited).
- F-3: seeded 1,024-bit generation measured 3 to 7 s (spec said 5 s): bound 15 s.
- D2 own-file list now includes `test-support/**`.
- Branch is `mfl1/l3`, not `factory/027-L3` (0.1).

- F-4: own file `src/verify.ts` (`verifySignedDocument`) and the test-only entry `packages/signing-cl/test-support.ts`, needed by M02; the parity script, D2 and the README list `verify.ts` as an own file.
- The vector emisor lost `telefono`, `email` and `sucursal` (inputs only, vectors regenerated, byte tests green): the E7b `IssuerData` does not carry them and the Chile plug-in must reproduce the committed bytes.

## Requests for the orchestrator (outside the lane)

1. R1 `eslint.boundaries.config.mjs` (the MFL-only config `npm run lint` uses; `eslint.config.mjs` is shared by four repositories, do not edit it): add to `ignores` the 18 manifest paths with class `identical` (not the adapted `utils/config.ts`, which lints clean); they cannot be edited and fail the strict rules.
2. R2 `exactOptionalPropertyTypes`: an `exclude` entry does not help (checked with a throwaway tsconfig: the same 3 errors return because tsc follows imports from `signing-cl/tests`, `test-support.ts` and `country-cl`). Either set `exactOptionalPropertyTypes: false` in `tsconfig.base.json` (every future importer, M05 to M07, needs it) or exclude every importing package from the root program and rely on the per-workspace `typecheck`.
3. R3 root `tests/scripts/check-bridge-parity.test.ts`: it asserts the old stub; replace it with the real behaviour (the package test `parity-script.test.ts` covers it).
4. R4 lockfile: add the six pins and the two dev dependencies of `packages/signing-cl/package.json` (`esbuild 0.25.12`, `@types/node-forge 1.3.11`); the lane did not commit the lockfile.

## Not applicable (11.1, 12.1)

This change serves no HTTP endpoint (curl step N/A; the two scripts were run by hand above) and has no user interface (Playwright N/A; the fiscal console is M13).
