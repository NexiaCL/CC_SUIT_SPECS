# Steps 7 and 8 Report - Unit Tests, Scenario Map and State Verification

- Date: 2026-12-23
- Change: pos-terminal-signing-journal-client (P24)
- Agent: cc-pos-agent, lane `par4-c24` (ceremony of the lines that are not screens)
- Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c24/CC_SUIT_POS`, branch `par/c24`, base `824b20e` (POS `qa`)

## Database
This change uses no Docker and no database server (the SQLite journal runs in-process, one temporary store per test). No container was started.

## Prepare (task 8.1)
- Temporary store folders left by earlier runs (`p24-*`, `p02-*` in the temporary directory): none (`ls` printed nothing before the first run).
- `schema_migrations` of a fresh store: a store is created per test and no store file persists, so the baseline is the count after the runner on an empty file: 17 rows, pinned by `packages/store-sqlite/tests/store/sqlite-store.test.ts` (line 20, passed in the run below). The 3.4 integration lines (migration 700, `wipe.ts`, the conformance lists) are already on the base (`b414b8d`), which is why the store-sqlite unit project is green here.
- `git status` clean, `git diff 824b20e --stat -- vendor` empty.

## Commands Executed
All with Node 22.22.3, logs in the scratch folder.
- `npm run test:unit --workspace @cc-suit/fiscal-client` (8.2)
- `npm run test:conformance --workspace @cc-suit/store-sqlite` (8.3)
- `npx jest --selectProjects unit --maxWorkers=2` in `packages/store-sqlite`; `npm run test:crash --workspace @cc-suit/store-sqlite`; `npm run check:store-migrations --workspace @cc-suit/store-sqlite`
- `npm run terminal:test` (8.4)
- `npm run typecheck` and `npm run lint` of `packages/fiscal-client`
- `npm run terminal:build` then `npm run check:terminal-build`, then `npx jest src/tests/no-key.bundle.test.ts` (so the two "when one is built" tests ran against a real dist)
- `npm run verify:fast` (8.5)
- `node scripts/check-lane-ownership.mjs L15 --base 824b20e`

## Unit Test Results
| Run | Result |
|---|---|
| fiscal-client unit (8.2), before this session's new test | 28 suites, 289 tests passed, 0 failed, 0 skipped, 278 s (the machine was loaded; the seeded property run and the 50-run kill test are most of it) |
| fiscal-client unit, after the new `cadence-constants.test.ts` | 29 suites, 291 tests passed, 0 failed, 0 skipped, 307 s (see "Final run") |
| store-sqlite conformance (8.3) | 1 suite, 94 tests passed, 0 failed, 0 skipped, 9.8 s |
| store-sqlite unit project | 42 suites, 366 tests passed, 0 failed, 0 skipped |
| store-sqlite `test:crash` | 3 suites passed, 1 failed (`tests/crash/migrate-kill.test.ts`, 1 test failed, 8 passed): red at the base, not this lane's |
| `check:store-migrations` (scenario "Range") | `check-store-migrations: ok` |
| terminal (8.4) | 53 files, 508 tests passed, 0 failed, 0 skipped, 56 s of Vitest time (86 s wall). This lane changed no file of `apps/terminal` except the README |
| fiscal-client typecheck and lint | exit 0, exit 0 |
| `terminal:build` and `check:terminal-build` | exit 0; `check-terminal-build: ok (policy present, no cost markers, no conformance mutants)` |
| `no-key.bundle.test.ts` with the real dist | 9 passed (the 2 "when one is built" tests ran for real; without a dist they return at once) |

## Broader suite (task 8.5, stays open)
`npm run verify:fast` exit 1 after 917 s. Every step before the root unit run passes: `check-node-major`, `typecheck`, `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership`, `check:i18n`. The root `test:unit`: `Test Suites: 2 failed, 53 passed, 55 total; Tests: 2 failed, 3 skipped, 638 passed, 643 total`, 368 s. The two failures are the ones known at the base and not caused by this lane: `tests/scaffold/workspaces.test.ts` (reads `../CC_SUIT_MAESTRA/.nvmrc`, which does not exist beside a worktree) and `tests/shared/shared-files.test.ts` (looks for the sibling repositories; the real drift of `eslint.config.mjs` and `scripts/check-secrets.sh` is being fixed in the four repositories). The root run stops the chain, so the workspace and terminal tests were run on their own (table above). Task 8.5 stays unticked for that reason; `npm run verify` is not run (no Docker in this lane).

## Mutation spot checks by hand (task 7.3)
Different from the five of 6.1. Each applied to the source with `sed`, the targeted test files run, then `git checkout -- <file>`; the tree was clean after each.

| Mutation | Test files run | Result |
|---|---|---|
| `IN_DOUBT_AFTER_MS` 20,000 to 19,999 | `recovery`, `cadence-constants` | 2 failed |
| `isFresh` `<=` to `<` (30 s freshness boundary) | `probe.readiness` | 1 failed |
| `RECONCILE_PAGE_SIZE` 500 to 499 | `reconcile` | 1 failed |
| `RECOVERY_MAX_PER_PASS` 20 to 21 | `recovery`, `cadence-constants` | 2 failed |
| `RECOVERY_INTERVAL_MS` 60,000 to 30,000 | `cadence-constants` | 1 failed |
| `CONSULT_ATTEMPTS` 3 to 2 | `client.consult` | 3 failed |
| first-reason-wins guard dropped in `fiscal-journal.sqlite.ts` (`markInDoubt` on an `IN_DOUBT` entry) | `journal-repository`, `journal-schema` | 1 failed |

Before this session the cadence constants had no test of their own: the scenario "Cadence and cap" only checked the cap of 20, so the interval mutation would have survived. The new file `packages/fiscal-client/src/tests/cadence-constants.test.ts` (2 tests, commit `686ab40`) pins `PROBE_INTERVAL_MS` 10,000, `RECOVERY_INTERVAL_MS` 60,000, `RECOVERY_MAX_PER_PASS` 20 and `IN_DOUBT_AFTER_MS` = `WORST_CASE_UNKNOWN_MS` + 4,000; the `RECOVERY_INTERVAL_MS` mutation is what it kills.

## Scenario map (task 7.2)
Files are in `packages/fiscal-client/src/tests/`. `CS` client.sign, `CC` client.consult, `CO` client.consult-once, `CV` client.version, `PR` probe.readiness, `BS` blocked-sale, `ST` static, `RC` recovery, `RE` reconcile, `JS` journal/journal-schema, `JR` journal/journal-repository, `JC` journal/journal-conformance, `JW` journal/journal-wipe, `JK` crash/journal-kill, `ND` no-key.deps, `NS` no-key.scan, `NH` no-key.heap, `NB` no-key.bundle, `CAD` cadence-constants.

| Capability | Scenario | Test file | Test name (start) |
|---|---|---|---|
| fiscal-client-core | Normal sign | CS | signs once and hands back the port result |
| | Slow instance | CS | returns REQUEST_TIMEOUT with consult_first after 5,000 ms and sends one sign; does not time out just before 5,000 ms |
| | Dropped connection | CS | returns TRANSPORT_ERROR with origin client for a dropped connection |
| | No retry after an error | CS | returns %s and makes no second sign (LEASE_EXPIRED, INTERNAL_ERROR, NO_INSTANCE) |
| | Request id | CS | adds a UUID request id only when the caller gave none ...; keeps the caller request id and the in-doubt flag |
| | Signed found on the second attempt | CC | finds the document on the second attempt after a first timeout |
| | Three failures | CC | returns the last error after three transport failures within the maximum fake time; waits the full 3,000 ms of three slow attempts ... |
| | Not repeated for a definite error | CC | stops at once for %s |
| | Not found | CC | returns not_found with no further attempt |
| | Read only | CC | is read only: it consumes no number and sends nothing but consult |
| | Value (worst case) | CC, CAD | is 16,000 with the defaults and 7,000 with sign 2,000 and consult 1,000; keeps the expiry ... at the 16,000 ms worst case plus a 4,000 ms margin |
| | Instance speaks only version 2 | CV | sets updateRequired for a 426 that lacks version 1 |
| | Later success | CV | clears it on a later success with port version 1.0.0 |
| | Minor difference | CV | tolerates a minor difference in the header |
| | Import graph | ST | imports only the vendored port ...; contains no pos-core, node, angular or signing import |
| | Structural gateway | ST | satisfies the shape of FiscalGateway structurally (compile-time check) |
| | No N2 | ST, PR | never writes the text N2; never reports a level other than N0, N1 or null |
| | Spy | ST | keeps the document, the receiver, the token and the proof out of events and logs through sign, consult and probe |
| fiscal-readiness-and-level | Healthy | PR | is ready, N0 and the instance kind, 5 s after an ok probe ... |
| | Unavailable | PR | is NO_INSTANCE for %s (503, 500, bad body, stopped, slow) |
| | Degraded with a lease blocker / with another blocker | PR | the `it.each` of blockers (`lease_expired`, `lease_exhausted`, `no_lease` give LEASE_EXPIRED; `custody_locked`, `database_unavailable` ... give UNKNOWN); is UNKNOWN with no detail when a degraded instance cannot give its blockers |
| | Unsupported version | PR | is not ready and update required when the instance supports only version 2 |
| | Stale / Boundary | PR | is not ready before any probe: UNKNOWN with STALE; is ready at exactly 30,000 ms and stale at 30,001 ms |
| | Rate limit | PR | keeps the previous state on a 429 and does not extend the freshness (and the NO_INSTANCE variant) |
| | Cadence (fake timer, 6 probes) | CAD (constant only) | **open**: the timer is the provider's (task 2.2) |
| | Screen closed | none | **open**: task 2.2 |
| | Pay screen opens with a stale probe | none | **open**: task 2.2 |
| | Instance stopped | BS | refuses the first tender when the instance is stopped: NO_SIGNING_SERVICE NO_INSTANCE, 0 tenders, and the cart can be suspended |
| | Instance stops after the tender | BS | keeps the sale AWAITING_DOCUMENT with no SALE queue entry when the instance stops after the tender |
| | No contingency level | PR, ST | never reports a level other than N0, N1 or null; never writes the text N2 |
| | Three states / Announcement / Bad slot is isolated | none | **open**: the status slot is a screen (task 2.4) |
| fiscal-journal-sqlite | Schema | JS | creates the STRICT table, the two indexes and the three triggers, and reaches schema 700 |
| | Range | `check:store-migrations` | run in this session: `check-store-migrations: ok` (script of the package, not a Jest test) |
| | Append only | JS | refuses a delete; refuses a change of %s (request_body, requested_at, sale_id, idempotency_key) |
| | Response once | JS | refuses a changed response with RESPONSE_ALREADY_RECORDED ... |
| | In-doubt mark | JS | refuses IN_DOUBT with no in_doubt_at; refuses an in_doubt_reason that is %s; refuses to change a stored in_doubt_at or in_doubt_reason |
| | State and response agree | JS | refuses ANSWERED with no response, a response on an unanswered row and an unknown state |
| | Conformance | JC + `test:conformance` | registered the block; 94 passed |
| | Same key, same body | JR | same key and same canonical body gives EXISTING with one row; another body throws KEY_REUSED_DIFFERENT_PAYLOAD |
| | Unanswered order | JR | lists the unanswered entries of both states in requested_at order, ties by key |
| | First reason wins / markInDoubt rules | JR | keeps the first reason: a second call with another reason writes nothing; moves REQUESTED to IN_DOUBT, repeats as a no-op, refuses ANSWERED and an unknown key |
| | Survives a kill | JK | keeps the invariants after 50 kills with seed ..., and at least 10 land inside a transaction (48 of 50 landed inside in the P24 run) |
| | Large response | JR | stores a response of 60 KB and reads it back equal as canonical JSON |
| journal-recovery-and-reconcile | Crash after commit | RC | crash after the instance committed: consult answers signed, complete runs once ... |
| | Crash before the instance saw it | RC | crash before the instance saw it: consult answers not_found, complete signs the frozen body |
| | Young entry skipped | RC | skips a REQUESTED entry younger than 20,000 ms; treats 19,999 ms as young and 20,000 ms as expired |
| | Bounded wait expired marks explicitly | RC | marks an expired wait IN_DOUBT with reason WAIT_EXPIRED ...; keeps the WAIT_EXPIRED mark after the store is closed and opened again |
| | Already in doubt is not skipped | RC | does not skip an IN_DOUBT entry for age and never changes its mark |
| | Answer recorded from IN_DOUBT | JR, RC | answers from REQUESTED and from IN_DOUBT (the mark stays), once; never records a response itself ... |
| | Instance unreachable | RC | ... keeps it when the instance is unreachable |
| | Hash differs | RC | on a payload hash that differs: leaves the entry, writes SIGN_RECONCILE_DIFFERENCE |
| | Another instance has it | RC | on known_elsewhere: stays IN_DOUBT with the elsewhere details ... |
| | Cadence and cap | RC, CAD | handles at most 20 entries a pass, oldest first, and the rest on the next pass; the 60,000 ms interval is pinned by the new constants test |
| | Ten passes / Resolved / Payload | RC | writes SIGN_IN_DOUBT once ... over 10 passes; writes SIGN_RESOLVED once with via CONSULT ...; keeps document bodies, receivers and signed data out of every payload |
| | All match | RE | matches 20 answered entries against the test signer |
| | Signed on instance / Missing on instance | RE | reports signed_on_instance for an in-doubt entry the instance signed, and missing_on_instance for one it never saw |
| | Mismatch | RE | writes SIGN_RECONCILE_DIFFERENCE for a payload mismatch and leaves the journal unchanged |
| | Terminal lost rows | RE | writes SIGN_INSTANCE_ONLY for a document of this terminal that the journal lacks (the supervisor page that lists it is task 4.4, open) |
| | 1,200 rows | RE | sends 1,200 rows in pages of 500, 500 and 200 with complete false, false and true |
| | List and action / Denied / Empty / Strings | none | **open**: the signing page (task 4.4) |
| no-key-on-terminal | Banned list / Package manifest | ND | lists the 7 banned names; reaches none of them from %s; keeps the manifest ... free of a banned dependency |
| | Script runs | ND | passes check:no-key-deps (exit 0) for its three roots |
| | Files and logs | NS | finds no marker and no canary in the store file, its WAL, the journal, the events, the logs and the responses |
| | Heap | NH | holds no marker and no canary outside the instance |
| | The scan can fail | NS, NH, ND | can fail: a planted private key block ...; can fail for the canary too; can fail: a canary held by a client-side object ...; finds a banned name when one is reachable |
| | Responses carry no key | NS | has public bytes in signed.data and no member that holds key material |
| | Bundle | NB | reaches no test-signer, testing or test-support module from %s; names no test-signer export in the built terminal bundle (9 passed with the dist built in this session) |
| | Policy default / Test document refused | NB | returns NON_FISCAL_REFUSED for the test signer under requireFiscalGrade ...; is the assertion of the port that refuses it |
| | Host allow-list / Static check | NB | requests only the configured host over 100 signings ...; names no bridge operation or base URL |

Tests added by this ceremony: `cadence-constants.test.ts` (2 tests). No other scenario of a non-screen capability lacks a test. Open: the 3 scenarios of the provider timer (2.2), the 3 of the status slot (2.4) and the 4 of the signing page (4.4).

## State Verification (tasks 8.6 and 8.8)
- Temporary store folders after the runs: none left (`ls` of the temporary directory printed no `p24-*` or `p02-*`; one `p02-*` seen while `migrate-kill` ran was gone afterwards).
- Processes: none left (`ps` showed no jest, vitest or ng process after the runs).
- `git diff 824b20e --stat -- vendor` empty; `git status` clean after the three commits (`apps/terminal/dist` is git-ignored output of the build).
- State restored: Yes. The mutations were reverted with `git checkout -- <file>`.
- 8.8: ticked for the targeted tests (8.2 to 8.4) and this report; 8.5 stays open for the reason above.

## Final run
`npm run test:unit --workspace @cc-suit/fiscal-client` after the three commits of this lane (HEAD `a2955d1`): 29 suites, 291 tests passed, 0 failed, 0 skipped, 307 s. 291 = 289 + the 2 tests of `cadence-constants.test.ts`.
