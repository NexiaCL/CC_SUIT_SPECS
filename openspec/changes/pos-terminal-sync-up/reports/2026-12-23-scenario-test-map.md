# Scenario to test map of P14 (task 11.2), lane par4-c14

Date 2026-12-23. Tests live in `packages/sync-core/src/client/__tests__/` of the worktree `par/c14` (base `824b20e`). The map was generated from the headings of `specs/*/spec.md`, the test name was then looked up in the test file by script (a name that does not exist in its file fails the generation). `OPEN` means the scenario belongs to the terminal screens or to the build of the bundle (section 10), which wait for the design rework of the terminal; the specs `sync-status-display` (26 scenarios) and the screen scenarios of `sync-quarantine-view` are listed as OPEN as a whole.

## sync-ack-level-polling

| Scenario | File | Test |
|---|---|---|
| Cloud confirms | level-one.test.ts | `cloud confirms: 10 entries reach level 2` |
| Cloud not yet reached | level-one.test.ts | `cloud not yet reached: stays at level 1` |
| Not due yet | level-one.test.ts | `sends no status request 10 s later` |
| Two polls per minute | level-one.test.ts | `two to five in 120 s` |
| Keys per request | level-one.test.ts | `asks 500, 500 and 200 keys` |
| Cloud target needs no polling | level-one.test.ts | `never polls when the target is the cloud` |
| Status query fails | level-one.test.ts | `a failing status request leaves the entries unchanged` |
| Cloud refused after the branch accepted | level-one.test.ts | `quarantines that entry with the origin of the status answer` |
| Never purged | level-one.test.ts | `is never purged` |
| Branch lost the entries | level-one.test.ts | `reports 3 entries unknown in 10 polls once` |
| Branch recovers the entries | level-one.test.ts | `recovers when the branch knows the entries again` |
| Entries share a millisecond | level-one.test.ts | `reads 7 entries that share one timestamp exactly once` |
| More entries than the page budget | level-one.test.ts | `reads 3,000 entries over two cycles with a rotating cursor` |
| One page with equal timestamps longer than the limit | level-one.test.ts | `moves past a page of identical timestamps` |
| Old acknowledged entries are removed | level-one.test.ts | `removes entries acknowledged 31 days ago and keeps 29 days` |
| Not more than once an hour | level-one.test.ts | `runs once in 10 cycles within 10 minutes` |
| Retention is configurable | level-one.test.ts | `uses the configured retention` |
| A purge failure does not stop the drain | level-one.test.ts | `a purge failure does not stop the drain` |

## sync-backoff-and-failure-handling

| Scenario | File | Test |
|---|---|---|
| No copy of the helper | backoff.test.ts | `imports fullJitterDelayMs from the contract and defines or exports no jitter function` |
| Ceilings | backoff.test.ts | `gives the 12 ceilings with FF FF FF FF` |
| Zero | backoff.test.ts | `gives zero for 00 00 00 00` |
| Uniform in range | backoff.test.ts | `stays an integer in [0, 8000]` |
| Retry-After larger than the jitter | backoff.test.ts | `takes Retry-After when it is larger` |
| Retry-After smaller | backoff.test.ts | `takes Retry-After when it is larger` |
| Invalid Retry-After | backoff.test.ts | `ignores the invalid Retry-After` |
| Reset after success | failures.test.ts | `uses ceiling 32,000 for the sixth failure and 1,000 after a success` |
| Cap | backoff.test.ts | `never exceeds the cap over 30 consecutive failures` |
| 503 | failures.test.ts | `503 on the first attempt: attempts 1` |
| Timeout | failures.test.ts | `a request that does not answer within 30,000 ms is aborted` |
| Partial progress before the failure | failures.test.ts | `keeps the first 100 acknowledged and retries only the other 50 after a 502` |
| Recovery | failures.test.ts | `recovers after 5 consecutive 503 answers` |
| Cloud token expired | failures.test.ts | `cloud: a 401 is repeated once with fresh headers` |
| Branch 401 | failures.test.ts | `branch: a 401 is not repeated in the same cycle` |
| Three in a row | failures.test.ts | `three 401 in a row block with reason AUTH` |
| Headers unavailable | failures.test.ts | `sends nothing when the headers cannot be obtained` |
| No proof code here | failures.test.ts | `has no proof code in the source of the client` |
| 400 blocks | failures.test.ts | `a 400 blocks with reason DEFECT` |
| Manual retry | failures.test.ts | `a manual retry clears the block` |
| Re-enrolment clears the block | failures.test.ts | `a changed identity generation clears the block` |
| 403 store mismatch | failures.test.ts | `a 403 STORE_MISMATCH is a defect that counts toward AUTH` |
| Message text never echoed | failures.test.ts, transport.test.ts | `a 400 blocks with reason DEFECT` |
| Swapped answers | failures.test.ts | `swapped answers change no entry and the resend is safe` |
| Unknown reject code | failures.test.ts | `an unknown reject code quarantines nothing` |
| Unknown status value | failures.test.ts | `an unknown status value refuses the whole response` |
| Not JSON | failures.test.ts | `a body that is not JSON is a contract error` |
| Third in a row | failures.test.ts | `three in a row block with reason CONTRACT` |
| 426 on upload | failures.test.ts | `a 426 on upload holds` |
| Selling continues | failures.test.ts | `selling continues: more entries queue` |
| Probe only | failures.test.ts | `while held, the only traffic is a probe to route 3` |
| Receiver upgraded | failures.test.ts | `resumes after the receiver is upgraded` |
| 426 that excludes version 1 | failures.test.ts | `a 426 that excludes version 1 keeps the state` |
| Newer receiver that still speaks 1 | failures.test.ts | `ignores X-Sync-Max-Api-Version above 1` |
| Header on every request | counter.test.ts, transport.test.ts | `puts the version header and the api version on every route of a run` |

## sync-counter-and-gap-recovery

| Scenario | File | Test |
|---|---|---|
| First cycle asks first | counter.test.ts | `asks first with the local last sequence` |
| Mark query fails | counter.test.ts | `sends no upload while the mark query fails` |
| Reconnection | counter.test.ts | `asks the mark again after a failed cycle` |
| Steady state | counter.test.ts | `asks the mark once over 10 consecutive successful cycles` |
| No bypass | counter.test.ts | `has no option that disables the check` |
| Mismatched terminal in the answer | counter.test.ts | `treats another terminal id in the answer as a contract error` |
| Restored terminal | counter.test.ts, verify-restore.test.ts | `the restored terminal: P01 raises the floor once` |
| Receiver alert | verify-restore.test.ts | `raises one COUNTER_ROLLBACK and no UUID_MISMATCH` |
| Mark equal or lower | counter.test.ts | `equal or lower (drafts were cancelled)` |
| Fresh terminal | counter.test.ts | `a fresh terminal` |
| Recovery fails | counter.test.ts | `sends nothing when the recovery fails` |
| Old entries of the restored terminal | counter.test.ts | `acknowledges the restored entries the receiver already holds` |
| Residual risk is documented | counter.test.ts | `quarantines the residual case` |
| Cancelled draft leaves a gap | counter.test.ts | `a cancelled draft between uploaded sales is confirmed once` |
| Each resolution | counter.test.ts | `maps every local fact: cancelled, draft, suspended, quarantined, queued and no row` |
| Lost sequence alert | lost-sequence.test.ts (new, commit `f3dad33`); receiver side also `conformance/blocks/gaps.ts` case `Lost number` | `is confirmed LOST by the client, recorded by the receiver with a LOST_SEQUENCE alert, and closes the gap` (client sends `{3, LOST}`, the real E5 receiver raises `LOST_SEQUENCE` for 3, the gap closes) |
| Large jump | counter.test.ts | `confirms 500 numbers of a large range per cycle` |
| Already resolved | counter.test.ts | `continues without error when the receiver answers ALREADY_RESOLVED` |
| Gaps never block | counter.test.ts | `never blocks the upload: 3 open gaps and 10 due entries` |
| Counts only in the event | counter.test.ts | `a cancelled draft between uploaded sales is confirmed once and the event holds the counts` |
| Confirmation request fails | counter.test.ts | `asks the gaps again after the backoff when the confirmation request fails` |

## sync-exactly-once-verification

| Scenario | File | Test |
|---|---|---|
| Route table | receiver-http.test.ts | `has the 9 rows of routes.json` |
| Reordered batch answered in request order | receiver-http.test.ts | `returns the answers of a reordered batch in the order of the request` |
| Faults surface as failures | receiver-http.test.ts | `rejects when the chaos plan drops the response` |
| Not bundled | receiver-http.test.ts | `is not part of the package barrel or the production sources` |
| Offline then online | verify-offline.test.ts | `waits through 40 failed cycles` |
| Replay by hand | verify-offline.test.ts | `waits through 40 failed cycles ...` (the last block of the test replays the two requests under new batch ids and counts 200 `ALREADY_KNOWN`) |
| Failures while offline do not touch entries | verify-offline.test.ts | `waits through 40 failed cycles` |
| Cloud receiver, 20 seeds | verify-chaos.test.ts | `ends with 200 items, mark 200, no alert` |
| Branch receiver, 20 seeds | verify-chaos.test.ts | `ends with 200 items at the branch and at the cloud` |
| Each fault happened | verify-chaos.test.ts | `ends with 200 items, mark 200, no alert and every entry acknowledged` (seed 1 asserts that `DROP_REQUEST`, `DROP_RESPONSE`, `DUPLICATE_REQUEST` and `REORDER_ITEMS` were all recorded) |
| Same seed, same run | verify-chaos.test.ts | `repeats the same run for the same seed` |
| Two parallel clients are not needed | verify-chaos.test.ts | `two clients over the same store by mistake` |
| Sweep | verify-kill.test.ts | `finishes with exactly one record per sale after a kill at every port call` |
| Sweep against the branch | verify-kill.test.ts | `finishes with exactly one record per sale after a kill at every port call` |
| Sweep size is reported | verify-kill.test.ts | `finishes with exactly one record per sale after a kill at every port call` (writes `kill sweep CLOUD: 69 port calls ...` and asserts at least 40) |
| Kill inside the answer transaction | verify-kill.test.ts | `finishes with exactly one record per sale after a kill at every port call` (asserts `killsInsideAnswers` above 0) |
| Restore after sale 25 | verify-restore.test.ts | `recovers the counter from the mark` |
| Three more cycles | verify-level-one-privacy.test.ts | `are polled three more times 34 s apart` |
| Valid examples | validators.test.ts | `accepts every valid example` |
| Generated invalid variants | validators.test.ts | `refuses at least 20 invalid variants and agrees with Ajv` |
| Unknown members are ignored | validators.test.ts | `ignores unknown members of the answer` |
| Forbidden imports | browser-rules.test.ts | `no file uses *` |
| Canary | verify-level-one-privacy.test.ts | `keeps the body and the token out of logs` (partly OPEN: logger output, event payloads, error JSON and export text are covered; the rendered DOM text belongs to the screens, section 10) |
| Error objects carry codes | error-codes.test.ts | `every class that extends Error in src/client declares a code` |
| No tender access | verify-level-one-privacy.test.ts | `never reads a tender` |
| Compiles | `tsconfig.browser.json` | `tsc -p packages/sync-core/tsconfig.browser.json --noEmit` exits 0 (task 9.8, rerun 2026-12-23) and `src/contract/browser-boundary` |
| No any | browser-rules.test.ts | `no file uses *` |
| Terminal build | OPEN | `npm run terminal:build` and `check:terminal-build`, task 10.8 |

## sync-quarantine-view

| Scenario | File | Test |
|---|---|---|
| Rows | quarantine.test.ts | `lists rows with origin and code` |
| No body | quarantine.test.ts | `never returns the body` |
| More than 200 | quarantine.test.ts | `returns the oldest 200 of 230` |
| Unknown reason format | quarantine.test.ts | `gives LOCAL and UNKNOWN for the reason` |
| Read only | quarantine.test.ts | `is read only` |
| Supervisor | OPEN | screen scenario of the terminal feature (section 10) |
| Cashier | OPEN | screen scenario of the terminal feature (section 10) |
| No operator context | OPEN | screen scenario of the terminal feature (section 10) |
| Operator changes while open | OPEN | screen scenario of the terminal feature (section 10) |
| Every code has a text | OPEN | screen scenario of the terminal feature (section 10) |
| Restored terminal wording | OPEN | screen scenario of the terminal feature (section 10) |
| No action controls | OPEN | screen scenario of the terminal feature (section 10) |
| The sentence | OPEN | screen scenario of the terminal feature (section 10) |
| No write calls | OPEN | screen scenario of the terminal feature (section 10) |
| Entry stays quarantined | quarantine.test.ts | `leaves the entry quarantined after a cycle` |
| Golden text | quarantine.test.ts | `is the golden text of 10 lines` |
| No body in the export | quarantine.test.ts | `has no trailing line break and contains no body` |
| Copy | OPEN | screen scenario of the terminal feature (section 10) |
| Copy fails | OPEN | screen scenario of the terminal feature (section 10) |
| Keyboard walk | OPEN | screen scenario of the terminal feature (section 10) |
| Loading | OPEN | screen scenario of the terminal feature (section 10) |
| Load error | OPEN | screen scenario of the terminal feature (section 10) |
| Empty | OPEN | screen scenario of the terminal feature (section 10) |
| Accessibility | OPEN | screen scenario of the terminal feature (section 10) |

## sync-status-and-queue-port

| Scenario | File | Test |
|---|---|---|
| Idle and empty | status.test.ts | `an empty queue with no failure is OK` |
| Behind by age | status.test.ts | `is OK at 119 s and BEHIND with OLDEST_PENDING at 120 s` |
| Behind by failures | status.test.ts | `is OK at 2 failures and BEHIND with TRANSIENT_FAILURES at 3` |
| Level 1 is tolerated longer | status.test.ts | `tolerates level 1 longer` |
| Quarantine | status.test.ts | `one quarantined entry on an otherwise empty queue` |
| Precedence | status.test.ts | `UPDATE_REQUIRED wins over the others` |
| Recovery | status.test.ts | `recovers: the block is cleared` |
| Store failure while computing | status.test.ts | `a store failure while computing keeps the previous value` |
| Figures of the heartbeat example | queue-status.test.ts | `gives the heartbeat example` |
| Empty | queue-status.test.ts | `is {depth: 0, oldestAgeSeconds: 0} when only level 2` |
| Fresh within one idle period | queue-status.test.ts, sync-up.test.ts | `includes a sale enqueued just before kick()` |
| No store access | queue-status.test.ts | `does not read the store: 1,000 calls make 0 store calls` |
| Schema fit | queue-status.test.ts | `gives the heartbeat example` and the other snapshot tests (each snapshot is validated by Ajv against the K9 `queue` sub-schema, `validQueue`) |
| State change is written once | events.test.ts | `writes OK to BEHIND once and BEHIND to OK once` |
| Quarantine is never silent | events.test.ts | `rolls the quarantine back when its event cannot be written` |
| Not uploaded | events.test.ts | `are never enqueued for upload` |
| Exact type list | events.test.ts | `are exactly these 6 types` |
| Payload privacy | events.test.ts | `carry no body, token, authorization, pan or name member` |
| Key string in the quarantine payload | events.test.ts | `puts the key string of the entry` |
| Idle cadence | scheduling.test.ts | `arms exactly one timer after each cycle` |
| Progress runs again at once | scheduling.test.ts | `sends the three batches of 250 due entries` |
| Kick | scheduling.test.ts | `kick() 1 s after a cycle runs a cycle at once` |
| Defect block observes changes | scheduling.test.ts | `waits the idle period while BLOCKED` |
| No global timers | browser-rules.test.ts | `no file uses *` |

## sync-status-display

| Scenario | File | Test |
|---|---|---|
| Four states | OPEN | screen scenario of the terminal feature (section 10) |
| Depth and age | OPEN | screen scenario of the terminal feature (section 10) |
| Age hidden when young | OPEN | screen scenario of the terminal feature (section 10) |
| Announcement on change only | OPEN | screen scenario of the terminal feature (section 10) |
| Quarantine item | OPEN | screen scenario of the terminal feature (section 10) |
| Keyboard | OPEN | screen scenario of the terminal feature (section 10) |
| Accessibility audit | OPEN | screen scenario of the terminal feature (section 10) |
| Isolated failure | OPEN | screen scenario of the terminal feature (section 10) |
| Blocked page | OPEN | screen scenario of the terminal feature (section 10) |
| Button disabled while working | OPEN | screen scenario of the terminal feature (section 10) |
| Failed retry shows an error | OPEN | screen scenario of the terminal feature (section 10) |
| Update required has no button | OPEN | screen scenario of the terminal feature (section 10) |
| Never succeeded | OPEN | screen scenario of the terminal feature (section 10) |
| Cashier can read it | OPEN | screen scenario of the terminal feature (section 10) |
| Started once | OPEN | screen scenario of the terminal feature (section 10) |
| Stopped on destroy | OPEN | screen scenario of the terminal feature (section 10) |
| Waiting for enrolment | OPEN | screen scenario of the terminal feature (section 10) |
| Config read from TerminalConfig | OPEN | screen scenario of the terminal feature (section 10) |
| Config refused | OPEN | screen scenario of the terminal feature (section 10) |
| Slot registration | OPEN | screen scenario of the terminal feature (section 10) |
| No second configuration key | OPEN | screen scenario of the terminal feature (section 10) |
| Same key sets | OPEN | screen scenario of the terminal feature (section 10) |
| Every key used exists | OPEN | screen scenario of the terminal feature (section 10) |
| Missing key fails the check | OPEN | screen scenario of the terminal feature (section 10) |
| Lane key ownership | OPEN | screen scenario of the terminal feature (section 10) |
| Language switch | OPEN | screen scenario of the terminal feature (section 10) |

## sync-upload-drain

| Scenario | File | Test |
|---|---|---|
| Crash recovery at start | sync-up.test.ts | `releases the claim of a killed process once` |
| Single flight | sync-up.test.ts | `makes one cycle, one request and one claim for 50 simultaneous` |
| Stop during a request | sync-up.test.ts | `stop() during a request aborts it` |
| Stop twice | sync-up.test.ts | `stop() twice resolves both` |
| No identity | sync-up.test.ts | `with no identity sends nothing` |
| A new sale is picked up by the idle poll | sync-up.test.ts | `is picked up by the idle poll within 5.5 s` |
| Branch server set | sync-up.test.ts | `uses the branch server when both are set` |
| Store without a branch server | sync-up.test.ts | `uses fetchCloud against the cloud sync service` |
| Nothing configured | sync-up.test.ts | `sends nothing and is BLOCKED with CONFIG` |
| Branch down does not fail over | sync-up.test.ts | `does not fail over` |
| Items in sequence order | drain.test.ts | `sends the items in sequence order` |
| Failed head stops the queue | drain.test.ts | `stops the whole queue behind a failed head` |
| Batch limit | drain.test.ts | `sends 250 due entries as 100, 100 and 50` |
| Advertised limit lowers the batch | drain.test.ts | `lowers the batch after an advertised limit` |
| Request size limit | drain.test.ts | `keeps every request under 1,048,576 bytes` |
| Payload too large answered by the receiver | drain.test.ts | `splits a chunk in half after a 413` |
| Golden item | build-item.test.ts | `builds the golden item for key 42` |
| Key string vectors | build-item.test.ts | `parses the key vector` |
| Resend uses a new batch id and the same keys | drain.test.ts | `sends the same keys under a new batch id after a lost response` |
| Level 1 entries never go through route 1 | drain.test.ts | `never sends level 1 entries through route 1` |
| Kind disagrees with the key | build-item.test.ts | `quarantines an entry whose kind disagrees with its key` |
| Body of 262,144 bytes | build-item.test.ts | `sends a body of exactly 262,144 bytes and refuses 262,145` |
| Body of 262,145 bytes | build-item.test.ts | `sends a body of exactly 262,144 bytes and refuses 262,145` |
| Multi-byte characters count as bytes | build-item.test.ts | `counts multi-byte characters as bytes` |
| Not an object | build-item.test.ts | `refuses a body that is * as BODY_INVALID` |
| Quarantine reason is valid | build-item.test.ts | `only produces reasons that the E5 regex accepts` |
| Accepted at the cloud | drain.test.ts | `acknowledges at level 1 at a branch and at level 2 at the cloud` |
| Accepted at the branch | drain.test.ts | `acknowledges at level 1 at a branch and at level 2 at the cloud` |
| Already known at a higher level | drain.test.ts | `takes the level of an already-known answer even when it is higher` |
| Rejected is quarantined with the receiver as origin | drain.test.ts | `quarantines one rejected item with the receiver as origin` |
| Each reject code | drain.test.ts | `quarantines one item for each of the 9 reject codes` |
| Atomic application | drain.test.ts | `applies nothing when the store fails at the 40th write` |
| Kill between the response and the write | drain.test.ts, verify-kill.test.ts | `resends the same keys after a failure of the commit that follows the response` |
| Answer for another key | drain.test.ts | `refuses an answer with another key` |
| Missing answer | drain.test.ts | `acknowledges nothing when a response has 4 answers for 5 items` |
| Transient failure never quarantines | drain.test.ts | `never quarantines nor deletes over 20 consecutive 503 answers` |
| Nothing deleted by the client | drain.test.ts | `keeps every entry in the queue after a full run until purgeAcknowledged runs` |

Totals: 213 scenarios, 170 mapped to a test, 43 OPEN (screens and bundle build); one mapped row (Canary) is partly OPEN for the rendered DOM text. Missing test added in this session: `lost-sequence.test.ts` (the first map pointed `Lost sequence alert` at a test that only checks what the client sends; the new test runs the gap phase against the real E5 receiver and asserts the alert). Every other non-screen scenario already had a test.
