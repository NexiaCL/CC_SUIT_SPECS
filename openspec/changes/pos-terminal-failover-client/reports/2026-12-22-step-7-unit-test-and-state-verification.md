# Step 7 Report - Unit Tests and State Verification

- Date: 2026-12-22
- Change: pos-terminal-failover-client
- Agent: cc-pos-agent (lane p25 of parallel run 2; sections 0 to 4, 6 and 7; section 5 and the terminal UI parts left open)

## Database

This change uses no database and no container (task 7.1). No Docker slot was used and no container was started.

## Commands Executed
- `npm run verify:fast` before any change (log `.factory-worktrees/par/p25/logs/p25-baseline.log`)
- `npx jest <file> --selectProjects unit` for every file written, from the package folder `packages/fiscal-client`
- `npm run test:unit --workspace @cc-suit/fiscal-client`
- `npm run terminal:test`
- `npx tsc --noEmit -p tsconfig.json` and `npx eslint src` in `packages/fiscal-client`
- `node scripts/check-lane-ownership.mjs L15 --base 6c923bb`
- `npm run verify:fast` after the last commit (log `.factory-worktrees/par/p25/logs/p25-final-verify.log`)

## Unit Test Results
- `packages/fiscal-client` (`npm run test:unit --workspace @cc-suit/fiscal-client`): 28 suites, 290 tests passed (285 before the review fix `43c738f`, which added 5 registration tests), 0 failed, 0 skipped, 107 s (the seeded property run is 100 s of it).
- Terminal (`npm run terminal:test`, Vitest): 53 files, 508 tests passed, 0 failed, 0 skipped, 33 s. This lane changed no file of `apps/terminal`.
- Type check and lint of `packages/fiscal-client`: `tsc --noEmit` exit 0, `eslint src` exit 0.
- Property run (task 4.4): 500 scripts x 20 sales = 10,000 sales over P10 `requestDocument`, seed 20261204, 5 properties, 0 violations; 1,051 sales ended with a pair of documents (1,052 in one other run, see the note); 100 to 104 s of wall time. The mutant gateway that resends without consulting fails the run (`documents after S3`). Two runs in one process give identical digests.
- Mutation spot checks by hand (task 6.3), each restored with `git checkout -- <file>`:

| Mutation | Suite result |
|---|---|
| `inDoubtOf` ignores the in-memory suspect | the new test "keeps the flag in memory through the suspect when the journal could not mark the entry" fails (the first run survived: the test was added) |
| `inDoubtOf` ignores the journal state `IN_DOUBT` | 3 tests fail |
| sticky clears at `>` instead of `>=` the stability time | 2 tests fail |
| the cloud's `UNAUTHENTICATED` is fallbackable | 1 test fails |
| `SIGN_UNCHECKED` written for a non-doubtful request | 1 test fails |
| the first instance of a consult gets one attempt instead of three | 3 tests fail |
| `RENEW_AFTER_SECONDS` 483,839 instead of 483,840 | 1 test fails |
| `RENEW_RETRY_MS` 0 | 2 tests fail |
| `markInDoubt` reason `OTHER` instead of `UNKNOWN_OUTCOME` | 1 test fails |
| `REGISTRY_UNREACHABLE` continues to the next candidate | 2 tests fail |
| a gateway that resends without consulting first (matrix mutant) | the property run fails |

- Full gate `npm run verify:fast`: see "Gate" below.

## Scenario map (task 6.2)

Files are in `packages/fiscal-client/src/tests/` (`matrix/` for the fault matrix). `FS` = `failover.sign.test.ts`, `FI` = `failover.indoubt.test.ts`, `RG` = `registration.test.ts`, `CS` = `matrix/cases.test.ts`, `CR` = `matrix/cases-registry.test.ts`, `PR` = `matrix/property.test.ts`, `SH` = `matrix/registry-shim.test.ts`, `OR` = `order.test.ts`, `CT` = `counters.test.ts`.

| Capability | Scenario | Test file | Test name (start) |
|---|---|---|---|
| ordering | Order | FS, OR | lists local, standby, cloud for targets configured as cloud, local, standby; orders the targets local, standby, cloud |
| ordering | Duplicate kind | FS, OR | refuses two standby targets with TARGET_KIND_DUPLICATE |
| ordering | Primary down by a fresh probe | FS | goes to the standby first and keeps the local last |
| ordering | Stale probe | FS | still tries the local first when its not-ready probe is 40 s old |
| ordering | No local instance | FS | makes the cloud the primary at level N0 |
| ordering | Lease exhausted | FS | continues to the standby after LEASE_EXHAUSTED with the same inDoubt |
| ordering | Validation error | FS | returns VALIDATION_ERROR and asks no other instance |
| ordering | Not registered on the local | FS, CR | flags the local as not registered on UNAUTHENTICATED; S11 |
| ordering | Cloud unauthenticated | FS | returns UNAUTHENTICATED from the cloud |
| ordering | Unknown outcome | FS | stops at an unknown outcome |
| ordering | All fail definitely | FS | returns NO_INSTANCE with the tried kinds and codes |
| ordering | Stays on the fallback / Returns after 120 s | FS, OR | stays on the fallback at 119 s of local readiness and returns at 120 s |
| ordering | Probe resets the count | FS, OR | keeps the sticky state when a not-ready probe interrupts the count |
| ordering | Anti-flapping | FS, CR | moves to the fallback once and never returns while the primary flaps; S12 |
| ordering | Restart | FS | starts from the primary after a restart of the terminal |
| ordering | Truth table | FS | reads N0, N1 and BLOCKED with warnSupervisor false, true and true |
| ordering | Status slot | (open) | the Vitest rendering of the slot waits for the design rework of `apps/terminal` (task 1.5 stays open) |
| ordering | No N2 | FS, `static.test.ts` | has no level N2 in the values; never writes the text N2 |
| ordering | Repeat passes / Payloads | CT, FS | counts each event type once per signing key; keeps document bodies and receivers out of every event payload |
| in-doubt | After an unknown outcome | FI | marks the entry IN_DOUBT with UNKNOWN_OUTCOME at an unknown outcome and carries the flag |
| in-doubt | After a restart | FI | carries the flag after a restart when the entry is stored as IN_DOUBT |
| in-doubt | Old but not marked / Fresh request | FI | does not set the flag for a REQUESTED entry that is 60000 / 2000 ms old |
| in-doubt | Unknown outcome marks the entry | FI | leaves the mark unchanged by a second unknown outcome |
| in-doubt | First reason wins | FI | keeps WAIT_EXPIRED when P24 marked first; keeps UNKNOWN_OUTCOME when this change marked first |
| in-doubt | Definite error does not make it in doubt | FS | does not make the request in doubt after a definite error |
| in-doubt | Timing | FI | takes at most 17,000 ms when every instance times out |
| in-doubt | Signed on the primary | FI | returns the local document found on the second attempt |
| in-doubt | Not found everywhere / where reachable | FI | clears the suspect when every instance says not found; keeps the suspect and answers not found |
| in-doubt | Payload hash differs | FI | returns a document whose payload hash differs |
| in-doubt | Two instances signed | FI | fetches the central document when two instances signed; returns the first in order |
| in-doubt | Consult the named instance / Central fetch / Pair open | FI | consults the named local instance; fetches the central document; writes SIGN_PAIR_SUSPECTED when ... pair_open |
| in-doubt | Cannot resolve / Hash check | FI | returns the original error when the named instance is down ...; refuses a fetched document whose payload hash differs |
| in-doubt | Fail closed / Availability default / Not in doubt, unchecked | FI, CR | fail closed; availability default; writes no SIGN_UNCHECKED for a request that was not in doubt; S8, S9 |
| in-doubt | All stopped / Restored | FI, CR | blocks with no document while every instance is stopped; S10 |
| registration | Success | RG | registers, stores the summary under fiscal:registration:<kind> and clears the flag |
| registration | Code normalisation | RG | normalises "abcd-1234 efgh" to ABCD-1234-EFGH; refuses 11 and 13 characters and a symbol |
| registration | Body is closed | RG | sends a closed body ...; proof headers from the injected fetch |
| registration | Refusals | RG | maps the answer ... and stores nothing (8 cases, Retry-After 30) |
| registration | Public key source / Alias from the credential record | RG | reads the public key once through getPublicKey of the credential alias |
| registration | No branch-server key recovery | RG | creates every fetch with recoverOn401 false, never calls recoverLanAuth |
| registration | Code never logged | RG | never writes the code to a log, a result or a flag |
| registration | Due / Not yet due / Lease numbers | RG | sends no request at 483,839 s and one at 483,840 s; states 7 days as 604,800 s |
| registration | Failing renewal | RG | sends at most 3 requests in 10 minutes |
| registration | Expired / Revoked / Re-register | RG, CR | is EXPIRED once the lease has passed; is REVOKED ...; a new code makes it active again |
| registration | Keyboard only, Cashier, List, Strings | (open) | the screen `supervisor/register` and its strings wait for the design rework (task 3.3 stays open) |
| matrix | S1 to S7 | CS | one `describe` per case |
| matrix | S8 to S12 | CR | one `describe` per case |
| matrix | Properties hold / The matrix can fail / Same seed same result | PR | holds the five properties over 500 scripts; can fail: a gateway that resends without consulting; gives the same result for the same seed (3 scripts in one process; the 500-script digests of three further runs were compared by hand, one earlier run differed by 1 pair and was not reproduced: see Gate) |
| matrix | Shim behaviours | SH | the five behaviours, one test each |
| matrix | Report text | this report | see "The shim" below |

## The shim (task 4.5)

The registry shim simulates the contract of E7 D6.7 (the registry check before a number is assigned, `KEY_SIGNED_ELSEWHERE` with its details, `known_elsewhere` on a consult, `registryCheck: "unchecked"` or `REGISTRY_UNREACHABLE` when the registry cannot be reached) and the registry rule of M10 (the surviving document is the first published, a second one makes the state `pair_open`). It does not replace the registry of the MFL. The real registry is exercised by P23 and by `services/outbox/tests/fault-matrix` of the MFL repository.

## State Verification
- `git status` clean at the end; no file under `vendor/**` changed (`git diff 6c923bb --stat -- vendor` empty); no untracked `.js` next to a source; no background process left (the burners and the terminal test run of the session were stopped).
- State restored: Yes. Restoration actions: the ten hand mutations were reverted with `git checkout -- <file>` and the working tree was checked clean.

## Gate

`npm run verify:fast` after the last commit (`730dcc8`): `check-node-major`, `typecheck`, `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership` and `check:i18n` pass. The root `test:unit` step (153 s): 55 suites, 53 passed, 2 failed, 3 skipped tests, 638 tests passed. The two failures are the same two as at the base `6c923bb` (log `p25-baseline.log`) and are not caused by this lane: `tests/scaffold/workspaces.test.ts` reads `.nvmrc` of `CC_SUIT_MAESTRA` and `tests/shared/shared-files.test.ts` looks for the sibling repositories; neither exists beside a factory worktree. Because the root step fails, the chain stops there, so the workspace tests and the terminal tests were run on their own (numbers above). The 3 skipped tests are root tests of other changes; the lane's own packages have 0 skipped.

Ownership: `node scripts/check-lane-ownership.mjs L15 --base 6c923bb` prints `25 paths checked, 0 outside`.

Note on the property run (scenario "Same seed same result"): one run inside `npm run test:unit --workspace` gave 1,052 pair sales where every other run gave 1,051. To localise it the per-sale digest (10,000 lines: fault, target, publish mode, outcome, documents, events) was written to a file in three further runs: (a) the 500-script test alone, (b) the same again in a fresh process, (c) inside the workspace command with the other suites of the package. The three files are byte-identical (`cmp`), and so are two 500-script runs in one process and two 120-script runs under six busy processes. The 1,052 was seen once and not reproduced, so its cause is unknown; the properties held with 0 violations in every run. The scenario is mapped to the 3-script in-process comparison and to these runs, with that one unexplained deviation stated.

## Outcome
- Step 7 status: PASS for the lane range (sections 0 to 4, 6, 7), with the open items named in the handoff.
- Blocking issues: none for the range. `verify:fast` is red at the base and here for two worktree-only reasons (see Gate).

## Correction of 2026-12-23 (lane par4-c24)
The count of 290 tests and the "5 registration tests" added by `43c738f` above are a miscount. At the base `824b20e` the package gives 28 suites and 289 tests (0 failed, 0 skipped); that commit added 2 test declarations and removed 1. See `2026-12-23-steps-5-8-11-mutations-playwright-docs-and-lane-gate.md`. The text above is left as the dated record.
