# Tasks: MFL signing library extraction (M01)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L3, wave 1 (first of M01, M02). Owned paths: `packages/signing-cl/**`, `scripts/check-bridge-parity.sh`, `scripts/generate-bridge-vectors.mjs` (see `proposal.md`).
Reports go to `openspec/changes/pos-mfl-signing-library-extraction/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker: none is needed by this change. Jest runs with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. No lockfile commit from the lane: the lane runs `npm install` in its own worktree (`worktreeDeps: install`), commits only `packages/signing-cl/package.json` and tells the orchestrator which dependencies it added.
Key hygiene: no certificate, private key, CAF or `.env` is committed. Vectors hold outputs only; keys come from seeds at run time. Write text markers split in source (for example `'-----' + 'BEGIN '`).
Frozen inputs are read only: the sibling `../DTE-SII-BRIDGE`, and (by name) changes `pos-mfl-scaffold` and `pos-mfl-fiscal-port`. Tax and SII statements stay UNCONFIRMED.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the feature branch the factory worktree provides (`factory/027-L3`); outside the factory create `feature/pos-mfl-signing-library-extraction` from the wave base. Do not create a second branch (branch `mfl1/l3`)
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm `../DTE-SII-BRIDGE` is present and on `main`; record `git -C ../DTE-SII-BRIDGE rev-parse HEAD` (expected `5d9d57c...` at spec time) and `git -C ../DTE-SII-BRIDGE status --porcelain` (must be empty)
- [x] 0.4 Confirm E6 is merged: `packages/signing-cl` stub exists, `scripts/check-bridge-parity.sh` prints `PENDING: M01`, `npm run check:bridge-parity` exists

## 1. Package manifest and dependency pins

- [x] 1.1 Write failing test `packages/signing-cl/tests/package.test.ts`: the six pinned dependencies of the spec, no other runtime dependency, versions equal to the bridge `package.json` when the sibling is present
- [x] 1.2 Edit `packages/signing-cl/package.json` (name `@cc-suit/mfl-signing-cl`, exact pins, `esbuild` as devDependency for the generator); run `npm install` in the worktree; make 1.1 pass
- [x] 1.3 Write failing test: `tsconfig.build.json` excludes `src/test-support/**` and `vectors/**` from the build output

## 2. Copy the files and the manifest

- [x] 2.0 Correct the proposal sentence "21 files copied unchanged" to "17 files (2,491 lines)" in this change's `proposal.md` if still present (artifact first, AGENTS.md section 7) (proposal now says 18 files, 2,604 lines: finding F-2)
- [x] 2.1 Write failing test `tests/manifest.test.ts`: the manifest lists 19 files (18 `identical`, 1 `adapted`); every listed file exists and hashes to `sha256OfCopy`; the files under `src/` outside the own-file list equal the manifest set
- [x] 2.2 Write failing test `tests/not-copied.test.ts`: the excluded bridge files named in D1 are absent; no import of `@aws-sdk/*`, `node:http`, `node:https`, `https`
- [x] 2.3 Copy the 18 files with `cp -p` from `../DTE-SII-BRIDGE/src/<path>` to `packages/signing-cl/src/<path>`; never retype them
- [x] 2.4 Write failing test `tests/config.test.ts` for the adapted `utils/config.ts` (two exports, default 3 MiB, cap 4 MiB, env override); write the file; make 2.1 to 2.4 pass
- [x] 2.5 Generate `PARITY_MANIFEST.json` with a throwaway script (do not commit the script): bridge commit, 19 entries with SHA-256 values
- [x] 2.6 Write failing test `tests/one-module.test.ts` (SHA-1 only in `signature-profile.ts`; `process.env` reads only the two allowed names); make pass
- [x] 2.7 Refactor: `src/index.ts` barrel exports `signDocument`, the request and result types, `parseCaf`, `verifyTedBytes`, the error classes and `createKeyHandle`, `useSigningMaterial`; no internal helper

## 3. Seeded test material

- [x] 3.1 Write failing test `tests/seeded-keys.test.ts`: same seed same modulus, other seed other modulus, 1,024 bits, generation under 15 s per key (measured 3 to 7 s with pure-JavaScript primes; the D3 estimate of 5 s was too tight)
- [x] 3.2 Write `src/test-support/seeded-keys.ts` (`prng` in SHA-256 counter mode); make pass. If `node-forge` ignores `prng`, stop, record the finding and switch to the D3.1 fallback: the vectors lose the signature bytes and gain the dual-run test (update `design.md` and the vector spec first)
- [x] 3.3 Write failing tests for `seededTestCertificate` and `seededTestCaf` (self-signed, RUT in subject serial, CAF with `RSASK` block, range from the arguments, layouts `indented`, `compact`, `crlf`); write them after the pattern of `../DTE-SII-BRIDGE/tests/helpers/{certificates,caf}.ts`; make pass

## 4. Vector generator

- [x] 4.1 Write failing test `tests/generator.test.ts` (runs the script into a temporary output directory): 14 files, reproducible between two runs, under `TZ=UTC` and `TZ=Asia/Tokyo`; bridge `git status --porcelain` empty before and after; refuses a bridge `HEAD` other than the manifest commit
- [x] 4.2 Write `scripts/generate-bridge-vectors.mjs`: esbuild bundle of the bridge `sign-document.service.ts` into `os.tmpdir()`, `nodePaths` set to the MFL `node_modules`, seeded material, pinned clock, writes the vector files; make 4.1 pass
- [x] 4.3 Write the 14 vector definitions of `design.md` D5 (inputs only) in `packages/signing-cl/vectors/inputs.ts`
- [x] 4.4 Run the generator; commit `vectors/V01.json` to `V14.json`; run the secret scan and the vector marker scan (no key text)

## 5. Vector tests

- [x] 5.1 Write failing test `tests/vectors.test.ts`: V01 to V13 signed with the copy equal the committed bytes; V14 throws the recorded error; labels `claim` and `schemaMode` present
- [x] 5.2 Write failing tests for the three checks and the tamper cases (39 + 39 assertions)
- [x] 5.3 Make 5.1 and 5.2 pass (they should pass at once if the copy is faithful; if not, the failure is the finding: report it, do not edit a copied file)
- [x] 5.4 Write the dual-run test (runs only with the sibling present): same random key pair through the bridge bundle and the copy for V01, V05 and V08, equal bytes

## 6. Key-use seam

- [x] 6.1 Write failing tests `tests/key-use.test.ts` for each scenario of `specs/signing-key-use-seam/spec.md` (scoped use, foreign handle, material cannot be returned, serialisation, log scan)
- [x] 6.2 Write `src/key-use.ts` (`WeakMap`, no enumerable property, result scan with split markers); make pass
- [x] 6.3 Write failing test for the boundary: an ESLint fixture importing the package from `packages/mfl-core` fails the E6 rule; run `npm run lint` (fixture test done; `npm run lint` of the repository is red for R1)

## 7. Parity script

- [x] 7.1 Write failing tests `tests/parity-script.test.ts` using temporary copies of the repository subtree and of a bridge subtree: clean, copy edited, bridge edited, unlisted file, missing sibling (0), required sibling (2); each prints the codes of the spec
- [x] 7.2 Replace the body of `scripts/check-bridge-parity.sh` (bash, `shasum -a 256`); make 7.1 pass
- [x] 7.3 Write the parity procedure section of `packages/signing-cl/README.md` (`docs/**` belongs to lane 0B, so the README is the lane place); the script message names that file
- [x] 7.4 Run `npm run check:bridge-parity` and `PARITY_REQUIRE_SIBLING=1 npm run check:bridge-parity` with the sibling present: exit 0 and the line `signing-cl parity: 18 identical, 1 adapted`

## 8. Refactor and ownership

- [x] 8.1 Refactor tests: one helper to build the seeded material, no duplicated seed strings
- [ ] 8.2 Run `npm run typecheck`, `npm run lint`, `npm run test:unit -w @cc-suit/mfl-signing-cl`, `npm run check:no-key-deps`, `npm run check:secrets` (blocked: `npm run typecheck` (root) and `npm run lint` are red only on the byte-identical copies; requests R1 and R2 in the step-10 report)
- [x] 8.3 Run `scripts/check-lane-ownership.mjs L3`; it must pass

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [x] 9.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [x] 9.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 9.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 10. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 Prepare: no database is used by this change; record that in the report and capture `git status` and the lockfile hash as the baseline
- [x] 10.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`) and record passed, failed and skipped
- [ ] 10.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests (not run: containers belong to lane l4 only; `verify:fast` stops at typecheck and lint (R1, R2))
- [x] 10.4 Verify the post-test state equals the baseline; restore and document any difference
- [x] 10.5 Confirm no container or volume of the project was started
- [x] 10.6 Write the report `openspec/changes/pos-mfl-signing-library-extraction/reports/YYYY-MM-DD-step-10-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 10.7 Mark this step complete only after the tests pass and the report exists

## 11. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: this change serves no HTTP endpoint (it is a library and two scripts). The curl step is N/A.

- [x] 11.1 Record N/A with this reason in the report
- [x] 11.2 Instead run the two scripts by hand and record the output: `bash scripts/check-bridge-parity.sh` and `node scripts/generate-bridge-vectors.mjs --out /tmp/signing-vectors-check` followed by `diff -r /tmp/signing-vectors-check packages/signing-cl/vectors` (no difference) and `git -C ../DTE-SII-BRIDGE status --porcelain` (empty)

## 12. E2E Testing with Playwright MCP

- [x] 12.1 Record N/A: this change has no user interface. The fiscal console is M13 and its Playwright runs are in wave 6 (P23). No Playwright trace with credentials is ever stored

## 13. Update Technical Documentation (MANDATORY)

- [x] 13.1 Update `packages/signing-cl/README.md` (copied set, parity procedure, seam) with commands copy-pasted from a green run
- [x] 13.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 13.3 Run `openspec validate pos-mfl-signing-library-extraction --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
