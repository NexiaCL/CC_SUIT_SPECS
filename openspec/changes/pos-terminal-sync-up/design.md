# Design: POS terminal sync up (P14)

Sources: `docs/pos-platform/02-technical-architecture.md` 6.2, 6.3, 6.5, 6.8, 6.9, 6.10; `architecture.md` D-5, R-3, R-4, R-9; `parallel-plan.md` sections 3.1, 6; `s1-review.md` amendments A-1, A-2, A-7, A-8, A-12; the frozen inputs listed in `proposal.md`. Tax and SII statements: none are made in this change.

## Context

Section 6.5 fixes what goes up (sale, till events, signing journal records, audit events), the order (sequence order, a transient failure stops the head, a permanent rejection quarantines one record and the queue continues), the two ack levels, backoff with jitter and a cap, and retention until cloud acknowledgement. E5 fixed the wire (routes 1 to 4, answers, reject codes, limits, retry classes, backoff constants). E4 fixed the queue (`UploadQueueRepository`, level 1 resting as `PENDING`). P01 enqueues (`completeSale`, `recordUploadedEvent`). Nothing yet reads the queue and talks to a receiver. This change is that client plus the screen that shows its state.

## Goals / Non-goals

Goals: a client whose only effects are E4 queue calls, E4 event-log appends, one P01 recovery call and HTTP requests through ports; deterministic tests with a fake clock, fake timers, fake random and the E5 in-memory receiver behind the E5 chaos faults; a status the cashier understands without reading a log; a supervisor view that never edits or deletes a record.
Non-goals: see `proposal.md`. Also not here: a new route, a new wire member, a new queue method, a new permission, a LAN proof, a heartbeat.

## D1. Ports (all in `packages/sync-core/src/client/ports.ts`)

| Port | Shape | Implemented by |
|---|---|---|
| `store` | `LocalStore` of `@cc-suit/store-ports` (`transaction`, `repositories.{uploadQueue, sale, eventLog}`) | P02 adapter in the app, `createInMemoryStore` in tests |
| `fetchBranch` | `HttpPort['fetch']` that already adds the LAN proof and repeats once after `recoverLanAuth()` | P04 `createLanFetch({deviceAuth, baseFetch})`, built in the provider |
| `fetchCloud` | `HttpPort['fetch']` that adds `Authorization: Bearer <token>` | `createCloudFetch({deviceAuth, baseFetch})` (D2, owned here: adds the header per request, never retries) |
| `endpoints` | `() => { branchBaseUrl: string \| null; cloudBaseUrl: string \| null }`, read at the start of every cycle | provider: `branchBaseUrl` is `TerminalConfig.branchServerBaseUrl` and `cloudBaseUrl` is `TerminalConfig.cloudSyncBaseUrl` of P04 (A-27, D3) |
| `identity` | `() => { terminalId: Uuid; storeId: Uuid; tenantId: Uuid; generation: number } \| null`, read at the start of every cycle | provider, from `DeviceCredentialRepository.get()` |
| `clock` | `ClockPort` (`nowIso`, `monotonicMs`) | device-ports |
| `random` | `SecureRandomPort` (`bytes`) for jitter, `uuid` for event ids | device-ports |
| `sha256` | `Sha256Hex` of `@cc-suit/store-ports` | store-ports default |
| `timers` | `{ setTimeout(fn, ms): TimerHandle; clearTimeout(handle): void }` | browser timers, fake in tests |
| `abort` | `() => { signal: HttpRequestInit['signal']; abort(): void }` | global `AbortController` in the provider, fake in tests |
| `sequenceRecovery` | `{ recover(terminalId, highWaterMark): Promise<{ raised: boolean; from: number; to: number }> }` | the provider binds P01 `recoverSequenceFloor` (sync-core never imports `pos-core`) |
| `config` | optional overrides of the constants of D10 (all have defaults) | tests, provider |
| `logger` | optional `{ event(code: string, fields?: Record<string, string \| number>): void }` | codes and numbers only (D11) |

Dependency direction: `packages/sync-core/src/client` imports `@cc-suit/store-ports` (types and `canonicalJson`), `@cc-suit/device-ports` (types) and its own `../contract`. It imports no `node:*`, no Ajv, no `pos-core`, no Angular, and uses no `eval` or `new Function` (Ajv compiles with `new Function`, which the terminal CSP forbids; lesson F-6 of P18). A lint test and a bundle grep enforce this.

## D2. Files and entry points

```
packages/sync-core/src/client/
  ports.ts            D1
  index.ts            barrel: startSyncUp, createCloudFetch, types, QueueStatus, QuarantineReader, exportEntryText
  sync-up.ts          startSyncUp, cycle scheduler, single flight, stop
  drain.ts            claim, chunking, per-key answers (D4, D5)
  items.ts            queue entry -> UploadItem, local checks, utf8ByteLength
  transport.ts        request building, headers, timeout, outcome classification (D6)
  validators.ts       parseUploadResponse, parseStatusResponse, parseHighWaterMarkResponse, parseErrorBody (hand-written, closed)
  backoff.ts          nextDelayMs(attempt, retryAfterMs), randomUnit(random); imports fullJitterDelayMs and RETRY_POLICY from ../contract (E5, A-25), defines neither
  level-one.ts        status polling (D7)
  counter.ts          high-water mark, recovery, gap confirmation (D8)
  status.ts           computeStatus, QueueStatus (D9)
  quarantine.ts       QuarantineReader, exportEntryText (D12)
  events.ts           event-log entry builders (D11)
  cloud-fetch.ts      createCloudFetch
  __tests__/          unit, chaos and kill tests, the receiver adapter of D13 (excluded from the browser profile)
```

```ts
function startSyncUp(deps: SyncUpDeps): Promise<SyncUpHandle>
interface SyncUpHandle {
  drainOnce(options?: { manual?: boolean }): Promise<DrainResult>   // one cycle, single flight (D3)
  kick(): void                                                     // run a cycle now, no wait
  stop(): Promise<void>                                            // idempotent
  status(): SyncStatus                                             // last computed, never throws
  subscribe(listener: (status: SyncStatus) => void): () => void
  queueStatus: QueueStatus                                         // port for P18
  quarantine: QuarantineReader                                     // port for the view
}
interface DrainResult { outcome: 'IDLE' | 'PROGRESS' | 'BACKOFF' | 'HOLD' | 'BLOCKED' | 'STOPPED'; uploaded: number; acknowledgedLevel2: number; quarantined: number; polled: number; nextWakeMs: number | null }
```

`startSyncUp` (1) calls `releaseInFlight()` once (crash recovery, E4: attempts unchanged), (2) computes the first status, (3) runs the first cycle and (4) arms the timer. It does not throw for a store or network error: they become status and events. `drainOnce` runs exactly one cycle (D3) and shares the promise with a cycle already running (50 concurrent calls make one cycle). `stop()` sets the stopping flag, aborts the request in flight through `abort`, clears the timer, waits for the running cycle to reach its next safe point (between two store calls) and resolves; after it resolves no store, http or timer call is made. A stopped handle's `drainOnce` resolves `STOPPED`.

## D3. The cycle

```
runCycle():
 1. identity = identity(); null            -> status reason AUTH, return IDLE (no request, no store write)
 2. target  = endpoints(): branchBaseUrl set -> BRANCH (fetchBranch); else cloudBaseUrl set -> CLOUD (fetchCloud); neither -> BLOCKED CONFIG
    A change of identity.generation or of the target clears a DEFECT block (D6).
 3. if a DEFECT block is active and not manual -> return BLOCKED (no request)
 4. if updateRequired -> probe (D6); still 426 -> return HOLD; 200 -> clear and continue
 5. if not session.counterChecked -> counterCheck() (D8); failure -> classify (D6) and return
 6. upload phase (D4): while the head of level 0 is due and not stopping: claim, send, apply answers
 7. level-1 phase (D7)
 8. gap phase (D8)
 9. purge phase (D7), at most once per 3,600,000 ms of monotonic time
10. compute status (D9), emit to subscribers, write SYNC_UPLOAD_STATE_CHANGED when the state changed
```

Scheduling after a cycle: `PROGRESS` (a batch was processed and more may be due) runs again at once; `IDLE` waits `IDLE_POLL_MS` (5,000) with +-10 percent jitter; `BACKOFF` waits the delay of D6; `HOLD` waits the probe delay; `BLOCKED` by a defect waits `IDLE_POLL_MS` only to observe identity and target changes (it sends nothing). `kick()` and `drainOnce` run a cycle at once (a pending timer is cleared). There is no signal from a completed sale to the client (E4 has none, finding F-7), so the 5 s idle poll is what moves a new sale: worst case 5.5 s plus the request, before the first upload. The poll reads one row (`list` head) and `counts()` and costs no network.

## D4. Upload phase, items and per-key answers

**Head rule.** Before each claim the client reads `list('PENDING', {limit: 1, ackLevel: 0})` (order `enqueuedAt` then `entryId`, A-7). If there is no entry the phase ends. If the head has `nextRetryAt` after now the phase ends with `BACKOFF` and `nextWakeMs` = the head's time: a failed head stops the whole queue (6.5 rule 2) even though `claimBatch` would skip it and return later entries. After a restart the in-memory rule is gone and `claimBatch` alone applies (the retry times persist, the stop does not): later entries may go first once, which the receiver accepts (E5 D8 gap rules, order is not required). Order inside a request is always ascending.

**Claim.** `claimBatch({now, limit: batchItems})` with `batchItems = min(100, X-Sync-Max-Batch-Items last seen)`. The claimed entries are `IN_FLIGHT`. The client then builds chunks in order.

**Item** (`items.ts`) from an entry: `parseKeyString(entry.idempotencyKey)` gives `kind` and `key {terminalId, sequence, uuid}`; the entry's `kind` must equal it; `body` must be a JSON object. `createdAt` is `entry.enqueuedAt` (OQ-P14-8: E5 calls it informational; the queue holds no other creation time). `bodySha256 = sha256(canonicalJson(entry.body))` and the UTF-8 length of `canonicalJson(body)` is the size. The body is sent as it is stored, never altered; the receiver recomputes the hash. A local failure never leaves the terminal and is final: size above 262,144 gives quarantine reason `LOCAL:ITEM_TOO_LARGE`; a body that cannot be canonicalised, is not an object, or an entry whose key or kind does not parse or agree gives `LOCAL:BODY_INVALID` (the second local value is the nearest of the two the E5 regex admits; the regex is the authority). The quarantine and its event are written in one transaction.

**Chunks.** Items are added to a request until `min(100, advertised items)` items or `min(1,048,576, advertised bytes)` request bytes (the exact JSON length counts, via `utf8ByteLength`). A `413` splits the chunk in half and resends at once (E5 D10); a single item that still answers 413 is a defect (D6). Chunks of one claim are sent one after the other.

**Request**: `POST {base}/sync/v1/uploads`, headers `Content-Type: application/json`, `X-Sync-Api-Version: 1` and the auth of the fetch, body `{apiVersion: "1", batchId: <uuid from SecureRandomPort>, storeId, items}`. A replay uses a new `batchId` and the same keys (E5 D4).

**Answer handling.** A 200 body is parsed by `parseUploadResponse` (closed, hand-written; unknown members of a response are ignored, E5 D1). Before anything is written the whole answer is checked: `apiVersion` is `"1"`, `batchId` equals the request's, `answers` has the same length as `items`, `answers[i].kind` and `answers[i].key` equal `items[i]`, every `status` and `ackLevel` is in its enum, a `REJECTED` answer carries a code of `REJECT_CODES`, a non-rejected answer carries a level above `NOT_ACKNOWLEDGED`. Any failure is a contract error: **nothing from that response is applied**, the claim is released and the error follows D6 (the resend is safe because keys are idempotent). When the check passes, one `store.transaction` applies every answer:

| Answer | Queue and log calls (E4 names) |
|---|---|
| `ACCEPTED`, `ALREADY_KNOWN` | `markAcknowledged(entryId, ackLevelFromWire(ackLevel), at)`; the answer's level may be 2 (a replay after a lost answer, or a cloud receiver) |
| `ACCEPTED_WITH_GAP` | the same, then `gapsDirty = true` (D8) |
| `REJECTED` | `quarantine(entryId, "<receiver>:<code>", at)` and `eventLog.append(SYNC_ENTRY_QUARANTINED)` in the same transaction; `<receiver>` is the `receiver` member of the response (`BRANCH` or `CLOUD`) and the string is checked with `parseQuarantineReason` before the call |

`markAcknowledged` returns an `IN_FLIGHT` entry to `PENDING` (E4): at level 1 it rests there (D7), at level 2 it waits for purge. An answer whose level is below the stored one cannot occur for a claimed level-0 entry; `ACK_LEVEL_DECREASE` from the store is a defect and aborts the transaction (nothing applied, D6 contract path). One transaction per response means a kill leaves either all answers applied or none; none means the next start releases the claim and resends, and the receiver answers `ALREADY_KNOWN`.

After the transaction `consecutiveFailures` is 0 (any 200 resets, `RETRY_POLICY.resetOn` is `PROCESSED`), `lastSuccessAt` is now, and `X-Sync-Max-Batch-Items` and `X-Sync-Max-Batch-Bytes` of the response are remembered (the smaller of the known limits applies, never above the E5 defaults).

**The client never**: creates or changes a key; edits a body; deletes an entry (only `purgeAcknowledged` does, D7); marks an entry acknowledged without an answer for its key; quarantines for a whole-request failure; or sends an entry at level 1 or 2 through route 1.

## D5. Answers and the exactly-once chain

The client's share of the layers of 6.10 is: never mint a second key for a sale (it reads the key from the entry), resend the same key after any ambiguity, apply answers atomically, and release in-flight entries at start. Layers L1 to L3 are upstream (P07, P01, M05); L4 and L5 are the receivers'. The proof that the three together give one record per sale at each hop is the chaos run of D13 (R-3).

## D6. Whole-request failures, retry classes, 426

`transport.ts` classifies with `classifyHttpOutcome` of `src/contract` (E5): a rejection of the fetch (network failure, timeout) counts as status 0. The classes and the client action:

| Class | Statuses | Entries | Client action |
|---|---|---|---|
| `TRANSIENT` | 0, 429, 500, 502, 503, 504 | every claimed entry not yet answered gets `scheduleRetry(entryId, {attempts: entry.attempts + 1, nextRetryAt})`, then one `releaseInFlight()` returns them to `PENDING` (E4, amendment A-26: `scheduleRetry` on an `IN_FLIGHT` entry returns it to `PENDING` at level 0 with the new `attempts` and `nextRetryAt`; the `releaseInFlight()` that follows only clears entries that were claimed and never answered and keeps `nextRetryAt` and `attempts`; `claimBatch` skips entries whose `nextRetryAt` is after now) | `consecutiveFailures += 1`; delay = `max(jitter, Retry-After)` (D10); status `BEHIND` after 3 consecutive failures |
| `REFRESH` | 401 | as `TRANSIENT` | Cloud: ask `cloudHeaders()` again once and resend at once; a second 401 counts as a failure. Branch: `fetchBranch` already ran `recoverLanAuth()` and repeated once (P04), so the client does not repeat, it backs off. After 3 consecutive 401 or 403 the status is `BLOCKED` reason `AUTH`; the backoff continues (DeviceAuth decides when a credential is dead; selling is not affected) |
| `HOLD` | 426 | `releaseInFlight()` only: attempts and retry times unchanged, nothing quarantined | state `UPDATE_REQUIRED`, event `SYNC_UPDATE_REQUIRED` with `supportedMajorVersions`; uploading stops (no claim); the probe below resumes it |
| `DEFECT` 413 | 413 | split (D4); single item: as defect | none until split fails |
| `DEFECT` | 400, 403, 404, a single-item 413 | `releaseInFlight()` | no automatic retry (E5: do not retry the same request); state `BLOCKED` reason `DEFECT`, event `SYNC_UPLOAD_DEFECT {status, code}` (the `code` member of the error body, or none); the block clears on `drainOnce({manual: true})` (the "try again now" button), on a changed `identity.generation` or target, or on restart. Nothing is quarantined |
| processed | 200 | D4 | |
| contract error | 200 with an invalid body, answers that disagree, an unknown code or status | `releaseInFlight()`, nothing applied | counts as a failure with the backoff of `TRANSIENT`; after 3 consecutive the status is `BLOCKED` reason `CONTRACT` and the backoff continues (a bad answer is not a reason to stop; no data is changed) |

If `cloudHeaders()` or `lanHeaders` fails (no token, `DeviceAuth` failure class), no request is sent; it counts as a `REFRESH` failure.

**When the counters reset (build finding, P14 session S1).** `consecutiveFailures` and the `AUTH` and `CONTRACT` counts go back to 0 after a processed upload answer and at the end of a cycle in which no request failed. A mark check (route 3) that works does not reset them by itself: the cycle after a failure always asks the mark first, and if that reset the count an upload that keeps failing would stay at the 1,000 ms ceiling instead of growing. The mark check does lift a 426 hold at once (it is the probe).

**426 and the version probe (R-4).** E5 D1 says the client holds, keeps queueing, shows "update required" and retries on the normal schedule; the job brief says stop uploading. Both hold: no entry is claimed while `updateRequired`, and the only traffic is a probe `GET {base}/sync/v1/terminals/{terminalId}/high-water-mark?localLastSequence=<n>` (read-only, no queue effect) on the backoff schedule of D10 (OQ-P14-10). A 200 clears `updateRequired`, the cycle continues, and `SYNC_UPLOAD_STATE_CHANGED` is written. The client always sends `X-Sync-Api-Version: 1`; it ignores `X-Sync-Max-Api-Version` greater than 1 and unknown members of responses (additive changes); a 426 whose `supportedMajorVersions` does not contain 1 keeps the state until the app is updated (the probe goes on at the cap rate, 300,000 ms).

**Retry-After**: whole seconds from the header or `retryAfterSeconds` of the error body; an invalid value is ignored.

## D7. Level 1 to level 2, purge

An entry acknowledged at level 1 rests as `PENDING` and is never claimed (E4). The level-1 phase runs when the target is `BRANCH` (a cloud receiver answers level 2 directly, so the phase finds nothing) and at most once per cycle:

1. Read due entries: pages of `list('PENDING', {ackLevel: 1, limit: 500, afterEnqueuedAt?})`, keeping entries whose `nextRetryAt` is null or not after now. Paging uses `pageByEnqueuedAt` over the E4 tie-break cursor `{afterEnqueuedAt, afterEntryId}` of `UploadListOptions` (build finding of P14 S1: the first draft of this text assumed E4 had no tie-break and used the last `enqueuedAt` minus 1 ms with a seen-set; the real cursor loses and repeats nothing). A rotating in-memory cursor continues where the last cycle stopped and wraps, with at most 5 pages (2,500 entries) read per cycle, so a very long cloud outage does not starve the later entries.
2. One request per up to 500 keys: `POST {base}/sync/v1/uploads/status` `{apiVersion: "1", keys}`.
3. Per answer: `KNOWN` with `CLOUD_ACKNOWLEDGED` gives `markAcknowledged(entryId, 2, at)`; `KNOWN` with `BRANCH_ACKNOWLEDGED` gives `scheduleRetry(entryId, {attempts: attempts + 1, nextRetryAt: now + STATUS_POLL_MS with +-10 percent jitter})`; `REJECTED` gives `quarantine(entryId, "<rejectedBy>:<code>", at)` and the event (a branch telling that the cloud refused is `CLOUD:<code>`); `UNKNOWN` gives the same `scheduleRetry` and increments an in-memory unknown count for the entry.
4. The same whole-answer check as D4 applies (lengths, keys, enums) before any write; failures follow D6.

`STATUS_POLL_MS` is 30,000 (E5 D6). An entry unknown at the branch for 10 consecutive polls (about 5 minutes) writes `SYNC_LEVEL1_UNKNOWN {count, oldestEnqueuedAt}` once per entry-set change; the status reason `AWAITING_CLOUD` comes from the age rule of D9 (600 s), not from a flag. Nothing else can be done: E4 never lowers a level and `claimBatch` never returns level 1, so an entry the branch lost (a rebuilt branch database) cannot be re-uploaded from here (OQ-P14-6, finding F-5). The terminal keeps polling.

**Purge.** After the cycle, at most once an hour, `purgeAcknowledged({olderThan: now - ACK_RETENTION_MS})`. `ACK_RETENTION_MS` defaults to 30 days (OQ-P14-2: section 6.5 rule 7 says "configurable" and gives no number, UNCONFIRMED; fallback 30 days, equal to `RELAY_RETENTION_DAYS` of P15). E4 purges only level 2 and never a quarantined entry.

## D8. Counter recovery and gaps

`counterCheck()` runs before the first upload of a session (so a restored terminal does not upload with a stale counter) and again after every cycle that follows a failed one (a reconnection). `GET {base}/sync/v1/terminals/{terminalId}/high-water-mark?localLastSequence=<n>` with `n = sale.getSequenceState(terminalId).lastSequence` (a never-used terminal has 0). The answer is validated (`terminalId` equals ours, integers, `openGaps` at most 20 ranges). If `highWaterMark > n` the client calls `sequenceRecovery.recover(terminalId, highWaterMark)`, which the provider binds to P01 `recoverSequenceFloor`: one transaction with `raiseSequenceFloor` and the event `sale.sequence.recovered {from, to}` (E4 text: the caller writes the record in the same transaction). The next sale then takes a sequence above the mark. The client uses the single mark of its target (the branch answers the larger of its own and the cloud's, P15; a terminal with a branch server never talks to the cloud for the mark). The receiver raises `COUNTER_ROLLBACK` itself. If the call fails, the cycle ends as a failure and no upload happens in this session until it succeeds. There is no option that skips the check (a test asserts the deps type has none).

Limit that stays: a restored terminal can complete a draft with an old number before it ever connects. The receiver rejects it as `UUID_MISMATCH` (HIGH alert) and the entry is quarantined. Blocking the start of a sale until the first check would break offline-first and is not done (R-9 residual risk, listed for P23).

**Gap confirmation (route 4).** The client runs it when `gapsDirty` (an `ACCEPTED_WITH_GAP` answer arrived) or when the last route 3 answer had `openGapCount > 0`. It reads route 3 again (one request) when `gapsDirty`, expands `openGaps` ascending to at most `GAP_NUMBERS_PER_CYCLE` numbers (500, OQ-P14-12) and sends up to 100 per request: `POST {base}/sync/v1/terminals/{terminalId}/gap-confirmations` `{apiVersion: "1", confirmations: [{sequence, resolution}]}`. Resolution from local facts (E5 D8 table):

| Local fact | `resolution` |
|---|---|
| `sale.findByKey(terminalId, n)` is `null` | `LOST` |
| status `CANCELLED` | `CANCELLED` |
| status `DRAFT` or `SUSPENDED` | `NOT_COMPLETED` |
| status `COMPLETED` and its key string is in the quarantine set (`list('QUARANTINED')`, up to 200, read once per phase) | `QUARANTINED` |
| status `COMPLETED` otherwise | `QUEUED` |

A confirmation request writes one `SYNC_GAP_CONFIRMED {counts by resolution}` event (counts only). `NOT_A_GAP` and `ALREADY_RESOLVED` answers are fine. Gaps do not block anything (E5 D8).

## D9. Status and the `QueueStatus` port

```ts
interface SyncStatus {
  state: 'OK' | 'BEHIND' | 'BLOCKED' | 'UPDATE_REQUIRED'
  reasons: ('QUARANTINED' | 'TRANSIENT_FAILURES' | 'OLDEST_PENDING' | 'AWAITING_CLOUD' | 'AUTH' | 'DEFECT' | 'CONTRACT' | 'CONFIG')[]
  target: 'BRANCH' | 'CLOUD' | 'NONE'
  counts: { pending: number; inFlight: number; awaitingCloud: number; quarantined: number; acknowledged: number }
  depth: number                        // pending + inFlight + awaitingCloud (quarantined not counted)
  oldestAgeSeconds: number             // see below, 0 when depth is 0
  oldestPendingAt: IsoTimestamp | null
  lastSuccessAt: IsoTimestamp | null   // last 200 of any route in this session
  consecutiveFailures: number
  nextAttemptAt: IsoTimestamp | null
  updatedAt: IsoTimestamp
}
interface QueueStatus { snapshot(): { depth: number; oldestAgeSeconds: number } }
```

`oldestAgeSeconds` is the age of the earliest `enqueuedAt` among the heads of `PENDING` level 0 (`oldestPendingAt()`), `list('PENDING', {limit: 1, ackLevel: 1})` and `list('IN_FLIGHT', {limit: 1})` (P18 OQ-P18-4 default, extended to in-flight so a claimed entry is not forgotten), floored to whole seconds, never negative. `depth` is the figure P18's heartbeat spec fixes (quarantined excluded). `queueStatus.snapshot()` is synchronous and returns the figures of the last cycle (at most about 5.5 s old while idle, refreshed after every cycle and by `kick()`); it never reads the store itself, so a heartbeat never waits on SQLite.

**State rules** (precedence `UPDATE_REQUIRED`, `BLOCKED`, `BEHIND`, `OK`):

| State | Condition |
|---|---|
| `UPDATE_REQUIRED` | a 426 was seen and not yet cleared by a 200 |
| `BLOCKED` | reason `DEFECT`, `CONFIG`, `AUTH` (3 consecutive 401 or 403, or no identity) or `CONTRACT` (3 consecutive): uploading cannot go on without a person or a release |
| `BEHIND` | any of: `consecutiveFailures >= 3` (`TRANSIENT_FAILURES`), oldest level-0 entry at least 120 s old (`OLDEST_PENDING`), oldest level-1 entry at least 600 s old (`AWAITING_CLOUD`), `quarantined >= 1` (`QUARANTINED`) |
| `OK` | none of the above (an empty queue is `OK`) |

The numbers 3, 120 and 600 are placeholders (OQ-P14-1, constants in `config`); they exist so that the cashier is told something before the store is hours behind, not because a rule gives them. The level-1 entries are the normal state of a store with a branch server while the cloud is slow, so 600 s is deliberately loose.

## D10. Constants

| Constant | Value | Source |
|---|---|---|
| `RETRY_POLICY` | base 1,000 ms, factor 2, cap 300,000 ms, full jitter, reset on `PROCESSED` | E5 |
| jitter | `floor(u32 / 2^32 * (ceiling + 1))` where `u32` is 4 bytes of `SecureRandomPort.bytes(4)` read big-endian and `ceiling = retryCeilingMs(attempt)`: an integer in `[0, ceiling]`, no modulo bias | E5 D10 |
| delay after a failure | `max(jitter(attempt), retryAfterMs)` where `attempt = consecutiveFailures` | E5 D10 |
| request timeout | 30,000 ms (`abort` after it counts as status 0) | placeholder, same as the P18 fetch |
| `IDLE_POLL_MS` | 5,000, +-10 percent | placeholder (finding F-7) |
| `STATUS_POLL_MS` | 30,000, +-10 percent | E5 D6 |
| `GAP_NUMBERS_PER_CYCLE` | 500 | placeholder |
| `ACK_RETENTION_MS` | 30 days | UNCONFIRMED, OQ-P14-2 |
| purge interval | 3,600,000 ms monotonic | placeholder |
| limits | 100 items, 1,048,576 bytes, 262,144 per item, 500 keys per status request, 100 confirmations per request | E5 D10 |

Ceilings by attempt, recomputed: 1,000; 2,000; 4,000; 8,000; 16,000; 32,000; 64,000; 128,000; 256,000; 300,000 from the tenth. The sum of the ceilings of attempts 1 to 9 is 511,000 ms, so a link that is down for about 8.5 minutes in the worst jitter case has made 9 attempts and then probes every 300 s at most.

`fullJitterDelayMs(attempt, random)` and `RETRY_POLICY` belong to E5 (`src/contract`, amendment A-25) and are imported from `../contract`; this change defines no copy and exports no jitter function (P04 and P18 import the same one from `@cc-suit/sync-core`). `backoff.ts` keeps only `randomUnit(random: SecureRandomPort): () => number` (4 big-endian bytes of `bytes(4)` divided by 2^32, a number in [0, 1)) and `nextDelayMs(attempt, retryAfterMs) = max(fullJitterDelayMs(attempt, randomUnit(random)), retryAfterMs)`. With the bytes `FF FF FF FF` the product is below 1, so the ceilings above come out exactly.

## D11. Event-log entries written by the client

All are `chained: false` and are **not** uploaded (they are local diagnostics read by P19 and by support; a `recordUploadedEvent` call would put them on the wire as `AUDIT_EVENT`, which no rule asks for). A write that fails is logged by code and ignored, so a full disk cannot stop the drain loop. Payloads hold codes, counts, key strings and timestamps only: no body, no token, no tender, no name.

| `type` | When | Payload |
|---|---|---|
| `SYNC_UPLOAD_STATE_CHANGED` | the state of D9 changed | `{ from, to, reasons }` |
| `SYNC_ENTRY_QUARANTINED` | an entry was quarantined (in the same transaction) | `{ entryId, kind, key, reason }` |
| `SYNC_UPDATE_REQUIRED` | the first 426 of a hold | `{ supportedMajorVersions }` |
| `SYNC_UPLOAD_DEFECT` | a whole-request defect | `{ status, code }` |
| `SYNC_GAP_CONFIRMED` | a gap request was sent | `{ cancelled, notCompleted, queued, quarantined, lost }` |
| `SYNC_LEVEL1_UNKNOWN` | level-1 entries unknown at the branch for 10 polls | `{ count, oldestEnqueuedAt }` |

Other writers: P18 `CONNECTIVITY_CHANGED {from, to}`, P01 `sale.sequence.recovered {from, to}`. The `eventId` of each entry comes from `SecureRandomPort.uuid()`; the exact input shape of `EventLogRepository.append` is confirmed in step 0.3 (finding F-9). The names are the list P19 reads for "sync-side entries".

## D12. Terminal feature `sync-status`

Folder `apps/terminal/src/app/features/sync-status/`:

```
sync-status.providers.ts        builds deps, starts the client, STATUS_SLOT registration, stops on destroy
sync-status.routes.ts           '' -> SyncStatusPageComponent ; 'quarantine' -> QuarantineViewComponent
sync-status.service.ts          signal of SyncStatus, actions (try again now, reload)
sync-status-slot.component.ts   the status bar chip
sync-status-page.component.ts   summary: counts, state, reasons, last success, "try again now"
quarantine-view.component.ts    the supervisor list (capability sync-quarantine-view)
age-text.ts                     pure: seconds -> {unit, n}
e2e/sync-status.spec.ts         Playwright, runs in wave 6
README.md
```

Providers: tokens `LOCAL_STORE`, `CLOCK_PORT`, `SECURE_RANDOM_PORT` (E4, `core/ports.tokens.ts`); `DEVICE_AUTH` and `HTTP_FETCH` from P04's `features/enrolment/device-auth.token.ts` (a read-only import of a lane merged before L9; the path is confirmed in step 0.3); `OperatorContext` (P01, optional, fail-closed default). `fetchBranch = createLanFetch({deviceAuth, baseFetch: HTTP_FETCH})`, `fetchCloud = createCloudFetch(...)`. `endpoints` reads `loadTerminalConfig(storage)` of P04 on every cycle (amendment A-27: `TerminalConfig`, key `cc-suit.terminal-config`, is the only configuration object): `branchBaseUrl` is `branchServerBaseUrl` (or null) and `cloudBaseUrl` is `cloudSyncBaseUrl`. The URL rules (`https` except loopback, no credentials, not relative) are those of P04 `loadTerminalConfig`, which throws `CONFIG_URL_INVALID`, `CONFIG_MEMBER_MISSING` or `CONFIG_MEMBER_UNKNOWN`; the provider turns any of them (or a production build with no config) into the status reason `CONFIG` with no request. This change keeps no key of its own in the WebView storage. `identity` reads `DeviceCredentialRepository.get()`. `sequenceRecovery` calls P01 `recoverSequenceFloor(store, {clock, random, sha256}, terminalId, mark)`. The client is started once at app start; with no credential the cycles are idle until enrolment finishes (no enrolment signal is needed). It is stopped when the injector is destroyed.

Status bar slot: registered as `{ provide: STATUS_SLOT, multi: true, useValue: <the slot entry> }`; the member names of `StatusSlot` are those of the E3 stub (OQ-P14-11: UNCONFIRMED here because the E3 spec text names the token and not the interface; fallback: adapt to the stub type in step 0.3, the component does not change).

**The chip** shows an icon and a text for the four states (never colour alone), the queue depth, and when the oldest entry is at least 60 s old its age; a quarantined count appears as a second item when it is above 0. `role="status"` with `aria-live="polite"`: the live text changes only when the state changes (not on every depth change), so a screen reader does not repeat. The chip is a link to `/sync-status` (keyboard reachable, visible focus ring, Enter opens). Colours meet 4.5:1 against the bar. **The summary page** lists: state and reasons in words, depth, oldest age, awaiting-cloud count, quarantined count (link to `/sync-status/quarantine`), last success time (or "no upload yet in this session"), target (branch server or cloud), and a "try again now" button shown only for `BLOCKED` and `BEHIND` (it calls `drainOnce({manual: true})`, disables itself while the call runs and shows a loading label, shows the error text when the cycle ends in a failure). Text is es-CL and en. Age text: under 60 s seconds, under 3,600 s minutes, under 86,400 s hours, else days, rounded down.

**The quarantine view** (`/sync-status/quarantine`, keyboard first: arrow keys move the row, Enter opens the entry detail with the export text, Escape closes it and returns focus to the row, `R` reloads) is allowed when `evaluatePermission(policy, roles, {permission: 'report.sync', ...})` answers `ALLOW`; with no operator or any other answer it shows `sync.quarantine.denied` and reads nothing (OQ-P14-9; the default policy gives `report.sync` to supervisor and manager). It reads `quarantine.list()`: the oldest 200 quarantined entries (ascending `enqueuedAt`, no paging, `counts().quarantined` shown when it is larger) with `kind`, the key string, origin and code, reason text, `enqueuedAt`, `attempts`, `ackLevel` and `bodySha256`; never the body. The reason text has one key per code: `UUID_MISMATCH` "This sale number was already received with a different sale id. This can mean a restored or copied terminal."; `UUID_REUSED_DIFFERENT_KEY` "This sale id was already received under another number."; `KEY_REUSED_DIFFERENT_PAYLOAD` "This sale number was already received with different content."; `BODY_HASH_MISMATCH` "The record was changed in transit."; `VALIDATION_FAILED` "The server refused the content of the record."; `BODY_KIND_INVALID` "The record type is not valid."; `TERMINAL_NOT_IN_SCOPE` "The server does not accept this terminal for this store."; `TERMINAL_STORE_MISMATCH` "This terminal was first seen in another store."; `ITEM_TOO_LARGE` "The record is too large to send."; `BODY_INVALID` "The record cannot be read."; plus origin text (branch server, cloud, this terminal) and a fallback `UNKNOWN` for a code this build does not know.

**What the view offers (stated exactly from E4 and E5).** E5 D5 makes every `REJECTED` answer permanent and gives no route that re-opens a key; E4 has no operation that moves an entry out of `QUARANTINED` (`purgeAcknowledged` never deletes it, `wipe` refuses). Therefore: **no edit, no delete, no "resolve" and no "retry" of an entry**, and the view says so in one fixed sentence (`sync.quarantine.noEdit`). It offers "export entry": a read-only text block that support can read:

```
CC Suit sync quarantine export v1
key: <key string>
kind: <kind>
reason: <origin>:<code>
enqueuedAt: <iso>
attempts: <n>
ackLevel: <0|1|2>
bodySha256: <64 hex>
entryId: <uuid>
exportedAt: <iso>
```

with a "copy" button (clipboard through the platform; on failure the text stays selectable and `sync.quarantine.copyFailed` appears). It adds nothing else: no body, no tender, no operator. A quarantined entry therefore stays quarantined, the till close it belongs to stays `ATTENTION` (P09) and the case goes to support with the exported text (finding F-6). If a later change adds a re-queue operation to E4 and E5, a retry button is added by a spec update to this change (AGENTS.md section 7).

**i18n** top-level key `sync` in `es-CL.json` and `en.json`, the same 71 leaf keys in both (a test compares the sets, `npm run check:i18n` compares the whole files):

```
sync.status.label
sync.status.state.OK            sync.status.state.BEHIND        sync.status.state.BLOCKED       sync.status.state.UPDATE_REQUIRED
sync.status.target.BRANCH       sync.status.target.CLOUD        sync.status.target.NONE
sync.status.depth               sync.status.oldestAge           sync.status.awaitingCloud       sync.status.quarantined
sync.status.lastSuccess         sync.status.neverSucceeded      sync.status.updatedAt
sync.status.reason.QUARANTINED  sync.status.reason.TRANSIENT_FAILURES   sync.status.reason.OLDEST_PENDING
sync.status.reason.AWAITING_CLOUD   sync.status.reason.AUTH     sync.status.reason.DEFECT
sync.status.reason.CONTRACT     sync.status.reason.CONFIG
sync.status.tryNow              sync.status.working             sync.status.loadError           sync.status.openQuarantine
sync.status.updateRequiredHelp  sync.status.blockedHelp
sync.age.seconds                sync.age.minutes                sync.age.hours                  sync.age.days
sync.quarantine.title           sync.quarantine.empty           sync.quarantine.noEdit          sync.quarantine.denied
sync.quarantine.loading         sync.quarantine.loadError       sync.quarantine.reload          sync.quarantine.showing
sync.quarantine.column.kind     sync.quarantine.column.key      sync.quarantine.column.reason   sync.quarantine.column.since
sync.quarantine.column.attempts sync.quarantine.column.level
sync.quarantine.kind.SALE       sync.quarantine.kind.TILL_EVENT sync.quarantine.kind.SIGNING_JOURNAL  sync.quarantine.kind.AUDIT_EVENT
sync.quarantine.origin.BRANCH   sync.quarantine.origin.CLOUD    sync.quarantine.origin.LOCAL
sync.quarantine.reason.UUID_MISMATCH    sync.quarantine.reason.UUID_REUSED_DIFFERENT_KEY    sync.quarantine.reason.KEY_REUSED_DIFFERENT_PAYLOAD
sync.quarantine.reason.BODY_HASH_MISMATCH   sync.quarantine.reason.VALIDATION_FAILED         sync.quarantine.reason.BODY_KIND_INVALID
sync.quarantine.reason.TERMINAL_NOT_IN_SCOPE    sync.quarantine.reason.TERMINAL_STORE_MISMATCH  sync.quarantine.reason.ITEM_TOO_LARGE
sync.quarantine.reason.BODY_INVALID     sync.quarantine.reason.UNKNOWN
sync.quarantine.export          sync.quarantine.exportTitle     sync.quarantine.copy            sync.quarantine.copied
sync.quarantine.copyFailed      sync.quarantine.close
```

**Build differences of the screen lane (2026-12-24, lane `scr`, no frozen contract touched).** (1) `sync-status.service.ts` has no token for the client: it exposes `attach(handle)` and `detach()`, the signals `status`, `working` and `failed`, `tryNow()`, `quarantine()` and the `QueueStatus` that P18 reads; the providers attach the client once `startSyncUp` resolves and never wait for it in the app initializer. (2) `SYNC_UP_START` (the starter, default `startSyncUp`) and `SYNC_IDENTITY_POLL_MS` are tokens so the specs count starts and drive time. (3) `identity()` of the client is synchronous and the credential read is not: a cache refreshed by a timer (every 1 s while not enrolled, every 10 s after); the first credential read calls `handle.kick()`, so the first cycle after the enrolment runs within the poll interval (1 s), inside the 5.5 s of the scenario. (4) `age-text.ts` exports `ageParts(seconds)` giving `{unit, n}` and `ageText(strings, seconds)`; the keys `sync.age.*` take `{n}`. (5) The chip is an `<a>` whose live region is an inner `<span role="status">` holding only the state text (`role="status"` on an anchor is an axe violation); the icon is `aria-hidden` and the adjacent text names the state. Depth and age sit outside the live region, so only a state change is announced. (6) In the quarantine view the buttons are reload, one "export" button per row (opens the detail panel with the export text), copy and close; the keys `sync.quarantine.export` and `exportTitle` label them. (7) `SyncStrings` (reads `sync.*` and `fleet.*`) also serves `fleet-heartbeat`; `sync-state-view.ts` holds the state icons. (8) Not done, by dependency: the Playwright spec of task 10.7 (no Playwright dependency or configuration exists in the repository and `tsconfig.spec.json` includes `src/**/*.spec.ts`, so a Playwright file under `src` would be compiled and run by Vitest; the fix is a configuration change outside lane L9) and the axe scenarios (no axe package is installed and installing is not allowed). (9) The static test that `cc-suit.sync-config` appears nowhere is a by-hand grep (0 matches, recorded in the report); the spec asserts that the providers do not provide `LOCAL_STORE` or `DEVICE_AUTH` and never call `setItem`.

## D13. Verification design (R-3, R-4, criterion 2)

- **Receiver adapter (test-only).** The E5 in-memory server is typed methods, not HTTP, and its chaos transport wraps those methods. `__tests__/support/receiver-http.ts` is an `HttpPort['fetch']` over a `SyncServerUnderTest.receiver` (optionally wrapped by `createChaosTransport`): it maps method and path through `contracts/sync-v1/routes.json`, supplies a `CallerContext` (`nodeType` `terminal`, ids of the test identity), turns a `SyncReply` into an `HttpResponse` and turns a chaos network failure into a rejection (finding F-2). A reordered batch (`REORDER_ITEMS`) changes what the receiver sees, not the exchange: the adapter returns the answers of an upload in the order of the request the client wrote (a permutation of the same keys is put back in order; anything else is passed through untouched), because a real link never reorders the items inside one request body and the client refuses answers in another order, found by the first chaos run (reports/2026-12-22-p14-build-findings.md). It is covered by its own test against the 9 rows of `routes.json`. The E5 guard `conformance/mutants/outside-src.test.ts` forbids any file under `src` that is not a `.test.ts` from importing `conformance/` and any file under `src` from naming `createInMemorySyncServer`: the files of `__tests__/support/` therefore import nothing from `conformance/` (the receiver is typed by the shape of its 9 methods, `routes.json` is read with `fs`, the receiver, its cloud peer and the chaos wrapper are built by the `.test.ts` file with `createInMemoryUnderTest` and `createChaosTransport` and handed to `createWorld`).
- **Chaos.** The real client (not the E5 reference driver, which is test-only and not exported) runs against that adapter with a fake clock and fake timers (no real sleep: a helper advances the clock to the next timer until the queue is empty or a step budget of 5,000 timer steps is exhausted, which fails the test). Faults: `DROP_REQUEST`, `DROP_RESPONSE`, `DUPLICATE_REQUEST`, `REORDER_ITEMS` from the E5 chaos transport with seeds 1 to 20. `KILL_AFTER_SEND` is replaced by the **kill sweep**: a counting proxy over the store and the fetch fails the n-th port call with `KILLED`; a dry run counts the calls; the run is repeated for every n; after each kill a new client starts over `store.reopen()` and the same receiver.
- **Criterion 2, unit level.** 200 sales completed with `completeSale` of P01 against `createInMemoryStore` while the fetch rejects every call (offline); the link returns; the client uploads; the receiver holds exactly 200 `SALE` items, the mark is 200, `counts()` is `{pending: 0, inFlight: 0, awaitingCloud: 0, quarantined: 0, acknowledged: 200}`, no alert. Then the two requests of the run are replayed by hand through the adapter: 200 `ALREADY_KNOWN`, the receiver still holds 200. The 200-sale run through real SQLite, Docker and the full stack is P23's.
- **Skew (R-4).** Scenarios in `sync-backoff-and-failure-handling` (426, additive response members, a higher `X-Sync-Max-Api-Version`).
- **Contract fidelity.** The hand-written validators are proved against `contracts/sync-v1/schemas/*.schema.json` and `examples/*.json` with Ajv in test code only: every valid example is accepted, and for each response schema 20 generated invalid variants (a missing member, a wrong type, an out-of-range number, an enum outside its set) are refused by both.
- **Privacy.** A canary string inside a queue body must not appear in any event-log payload, logger call, thrown error JSON, export text or rendered DOM text.
- **Browser profile.** `tsc -p packages/sync-core/tsconfig.browser.json` compiles `src/client` with `lib ES2022` and `types []`; a grep test finds no `node:`, `ajv`, `eval(` or `new Function` in `src/client` outside `__tests__`.

## D14. Risks

| Risk | Effect | Mitigation |
|---|---|---|
| The client double-sends and a receiver bug stores twice (R-3) | Revenue counted twice | Same key on every resend, `ALREADY_KNOWN` handling, the chaos run and the kill sweep against the matrix of E5 |
| A kill between the answer and the ack write | Entry stays `IN_FLIGHT` | One transaction per response, `releaseInFlight()` at start, resend gives `ALREADY_KNOWN` |
| A restored terminal uploads before the first mark check | `UUID_MISMATCH` quarantines | Mark check precedes the first upload of a session; the residual case is listed (D8) |
| A head failure with later entries still claimable | Out-of-order upload after a restart | The in-process head rule; the receiver tolerates order (E5 D8); documented |
| Skew with a newer receiver (R-4) | Upload stops | 426 hold, probe, status text; sales continue; no quarantine |
| The status chip alarms for a normal level-1 wait | Cashiers ignore it | 600 s threshold for level 1, `OK` for an empty queue, announcements on state change only |
| An answer for the wrong key is applied | A sale marked acknowledged without being stored | Whole-answer check before any write, equal length, equal order, equal keys |
| Memory use of level-1 scans | Slow terminal after a long cloud outage | Pages of 500, at most 5 pages per cycle, rotating cursor |
| Quarantine view leaks a customer's data | Privacy | No body in rows, events or export; canary test |

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P14-1 | Thresholds of `BEHIND` | 3 failures, 120 s at level 0, 600 s at level 1, any quarantine (placeholders) | Change constants in `config` |
| OQ-P14-2 | Retention of acknowledged entries (6.5 rule 7 gives no number, UNCONFIRMED) | 30 days from `acknowledgedAt` | One constant; a tenant policy would arrive through the replica configuration (not in Phase 2) |
| OQ-P14-3 | Where the cloud sync base URL lives | Resolved by amendment A-27: `TerminalConfig.cloudSyncBaseUrl` of P04, no key of this change | none |
| OQ-P14-4 | Upload to the cloud when a branch server is configured but down | No failover: the entries wait (6.5 and D-5: ack level 1 is the branch's job). Failover would also need a rule for entries already at level 1 | A target-selection rule and a conformance case for a terminal that uses both hops |
| OQ-P14-5 | Retry of a quarantined record | Not offered (E4 and E5 give no operation) | A re-queue operation in E4 and a re-open rule in E5, then a button here |
| OQ-P14-6 | A level-1 entry the branch no longer knows | Poll forever, event and status reason after 10 unknown polls | A level reset in E4 (today the level only rises) or a re-upload route |
| OQ-P14-7 | What wakes the loop when a sale is enqueued | A 5 s idle poll plus `kick()` | A change notification from E4 or `completeSale` calling `kick()` through a port |
| OQ-P14-8 | `createdAt` of an item | `entry.enqueuedAt` | A creation time in the body or in E4 |
| OQ-P14-9 | Who sees the quarantine list | Permission `report.sync` (P01), `ALLOW` only | Another permission name in one constant |
| OQ-P14-10 | Probe schedule while `UPDATE_REQUIRED` | The backoff schedule of D10 (cap 300 s) with a read-only route | A slower fixed schedule |
| OQ-P14-11 | Shape of `StatusSlot` | Read from the E3 stub in step 0.3 | Adapt the registration only |
| OQ-P14-12 | Gap numbers confirmed per cycle | 500 (5 requests of 100) | One constant |

## Findings for other changes (not edited here)

| # | Finding | Proposed handling |
|---|---|---|
| F-1 | Resolved by amendment A-26: E4 `scheduleRetry` on `IN_FLIGHT` returns the entry to `PENDING` at level 0 with the new attempts and time (on a level-1 entry it only sets the next status-query time), `releaseInFlight()` keeps `nextRetryAt` and `attempts`, `claimBatch` skips entries not yet due. | This change relies on it; task 0.4 is a plain assertion of these facts |
| F-2 | E5's in-memory server and chaos transport work on typed methods; there is no `HttpPort` over them and the reference driver is not exported. | A test-only adapter here (D13); E5 may later export one |
| F-3 | Resolved by amendment A-27: `TerminalConfig` of P04 has `cloudSyncBaseUrl` and `branchServerBaseUrl`. | Read through `loadTerminalConfig` (D3 providers, OQ-P14-3) |
| F-4 | E3 names `STATUS_SLOT` and not the `StatusSlot` interface. | OQ-P14-11 |
| F-5 | No way to re-upload a level-1 entry that the branch lost, and no way out of quarantine. | OQ-P14-5, OQ-P14-6 |
| F-6 | A quarantined entry cannot be resolved by anyone on the terminal in v1 (no re-send, no edit, D9). The close label `ATTENTION` of P09 therefore points at a support case with the exported text of this view, not at a supervisor action. | This change states the "support case" wording in D9 and in its own screen; P09's text is not edited here and is listed in the report as a pending reword for the orchestrator |
| F-7 | A completed sale does not notify the client. | OQ-P14-7 |
| F-9 | E4 does not spell the input of `EventLogRepository.append` (P01 passes `type`, `chained`, `payload`). | Confirm in step 0.3 and use the same shape as P01 |
| F-10 | P18 `QueueStatus.snapshot()` is declared without async. | Provided synchronously from a cache (D9) |
