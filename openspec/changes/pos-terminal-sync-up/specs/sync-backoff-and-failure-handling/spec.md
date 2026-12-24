# Capability: sync-backoff-and-failure-handling

Retry classes, backoff with full jitter, authentication, defect and contract errors, and the 426 hold (risk R-4). `packages/sync-core/src/client/{backoff,transport,cloud-fetch}.ts`. Design D6 and D10. Fake clock, fake random and a scripted fake fetch.

## ADDED Requirements

### Requirement: Full-jitter backoff from the E5 policy
The delay after a failed request SHALL be `max(jitter, retryAfterMs)`, where `jitter` is `fullJitterDelayMs(attempt, random)` imported from `../contract` (E5, amendment A-25; an integer in `[0, retryCeilingMs(attempt)]`) and `random` returns `u32 / 2^32` from 4 big-endian bytes of `SecureRandomPort.bytes(4)`, and `attempt` is the count of consecutive failures (1 for the first). The count SHALL reset to 0 after a processed (200) upload answer and at the end of a cycle in which no request failed; a mark check (route 3) that works while the upload fails again SHALL NOT reset it, so that the backoff keeps growing. `Retry-After` SHALL be read as whole seconds from the header or from `retryAfterSeconds` of the error body, and an invalid value SHALL be ignored.

#### Scenario: No copy of the helper
- **WHEN** a static test reads `packages/sync-core/src/client/**`
- **THEN** `fullJitterDelayMs` and `RETRY_POLICY` SHALL be imported from `../contract` and no file SHALL define a function or constant with those names or export a jitter function from the client barrel

#### Scenario: Ceilings
- **WHEN** the random source returns bytes `FF FF FF FF` for attempts 1 to 12
- **THEN** the delays SHALL be 1000, 2000, 4000, 8000, 16000, 32000, 64000, 128000, 256000, 300000, 300000, 300000

#### Scenario: Zero
- **WHEN** the random source returns `00 00 00 00` for attempt 5
- **THEN** the delay SHALL be 0

#### Scenario: Uniform in range
- **WHEN** 10,000 delays are drawn for attempt 4 from a seeded byte source
- **THEN** every delay SHALL be an integer from 0 to 8,000, the minimum SHALL be below 100, the maximum SHALL be above 7,900, and the mean SHALL be between 3,800 and 4,200

#### Scenario: Retry-After larger than the jitter
- **WHEN** the jitter is 500 ms and the answer carries `Retry-After: 30`
- **THEN** the delay SHALL be 30,000 ms

#### Scenario: Retry-After smaller
- **WHEN** the jitter is 900 ms and `Retry-After: 0`
- **THEN** the delay SHALL be 900 ms

#### Scenario: Invalid Retry-After
- **WHEN** the header is `soon`, or `-5`, or `1.5`
- **THEN** it SHALL be ignored

#### Scenario: Reset after success
- **WHEN** 6 requests fail, one answers 200, and the next fails
- **THEN** the sixth delay ceiling SHALL be 32,000 and the delay after the later failure SHALL use ceiling 1,000

#### Scenario: Cap
- **WHEN** 30 consecutive requests fail
- **THEN** no delay SHALL exceed 300,000 ms

### Requirement: Transient failures keep every entry
For a network failure, a timeout (30,000 ms), or status 429, 500, 502, 503 or 504, every claimed entry not yet answered SHALL receive `scheduleRetry(entryId, {attempts: attempts + 1, nextRetryAt})`, which returns it from `IN_FLIGHT` to `PENDING` at level 0 (E4, amendment A-26), and one `releaseInFlight()` afterwards SHALL leave `attempts` and `nextRetryAt` of those entries unchanged. The client SHALL NOT quarantine, SHALL increase `consecutiveFailures` by 1 and SHALL stop sending until the delay has passed.

#### Scenario: 503
- **WHEN** a request of 10 items answers 503 on the first attempt
- **THEN** the 10 entries SHALL be `PENDING`, `attempts` 1, `nextRetryAt` within 1,000 ms of now, nothing SHALL be quarantined, and the cycle SHALL resolve `BACKOFF`

#### Scenario: Timeout
- **WHEN** the fake fetch does not answer within 30,000 ms
- **THEN** the abort signal SHALL fire and the case SHALL be handled as status 0

#### Scenario: Partial progress before the failure
- **WHEN** a claim of 150 entries is sent as 100 then 50, the first request answers 200 and the second fails with 502
- **THEN** the first 100 SHALL be acknowledged, the other 50 SHALL be `PENDING` with `attempts` 1, and a later cycle SHALL send exactly those 50

#### Scenario: Recovery
- **WHEN** 5 consecutive 503 answers are followed by a 200
- **THEN** every entry SHALL be acknowledged once, `consecutiveFailures` SHALL be 0, and the receiver SHALL hold each key once

### Requirement: Authentication failures
A 401 SHALL be handled as `REFRESH`. In cloud mode the client SHALL call `cloudHeaders()` again once and resend at once; a second 401 SHALL count as a failure. In branch mode `fetchBranch` has already called `recoverLanAuth()` and repeated once (P04), so the client SHALL NOT repeat, it SHALL back off. If the headers cannot be obtained no request SHALL be sent and the case SHALL count as a failure. After 3 consecutive 401 or 403 answers (or header failures) the status SHALL be `BLOCKED` with reason `AUTH`; the backoff SHALL go on, and the queue and the sale flow SHALL be unaffected. The client SHALL NOT build a LAN proof, hash a body for a proof or call a key registration.

#### Scenario: Cloud token expired
- **WHEN** the first cloud request answers 401 and the second, with fresh headers, answers 200
- **THEN** the entries SHALL be acknowledged and the status SHALL be `OK`

#### Scenario: Branch 401
- **WHEN** `fetchBranch` returns a 401 after its own recovery
- **THEN** the client SHALL send no second request in the same cycle and SHALL back off

#### Scenario: Three in a row
- **WHEN** three cycles in a row answer 401
- **THEN** the status SHALL be `BLOCKED` with reason `AUTH`, the fourth attempt SHALL still happen after the backoff, and no entry SHALL be quarantined

#### Scenario: Headers unavailable
- **WHEN** `cloudHeaders()` returns a failure
- **THEN** no request SHALL be sent, `consecutiveFailures` SHALL increase by 1 and the entries SHALL be unchanged except for `attempts` and retry times

#### Scenario: No proof code here
- **WHEN** the source of `src/client` is scanned for `X-Device-Proof`, `k2-device-lan-pop`, `registerLanKey` and `crypto.subtle.sign`
- **THEN** there SHALL be 0 matches (the cloud fetch adds `Authorization` only)

### Requirement: Defects stop the automatic retry
A status 400, 403, 404 or a single-item 413 SHALL be a defect: `releaseInFlight()` (attempts unchanged), status `BLOCKED` with reason `DEFECT`, event `SYNC_UPLOAD_DEFECT {status, code}`, no automatic retry and no quarantine. The block SHALL clear on `drainOnce({manual: true})`, on a changed `identity.generation` or target, or on restart. While blocked, a cycle SHALL send nothing but SHALL still compute the status.

#### Scenario: 400 blocks
- **WHEN** a request answers 400 `INVALID_REQUEST`
- **THEN** the status SHALL be `BLOCKED` with reason `DEFECT`, the entries SHALL be `PENDING` with unchanged `attempts`, no later timer-driven cycle SHALL send a request, and one `SYNC_UPLOAD_DEFECT` event SHALL exist with status 400 and code `INVALID_REQUEST`

#### Scenario: Manual retry
- **WHEN** the block exists and `drainOnce({manual: true})` runs against a receiver that now answers 200
- **THEN** the entries SHALL be acknowledged and the status SHALL leave `BLOCKED`

#### Scenario: Re-enrolment clears the block
- **WHEN** the identity generation changes from 1 to 2
- **THEN** the next cycle SHALL send the queue

#### Scenario: 403 store mismatch
- **WHEN** a request answers 403 `STORE_MISMATCH`
- **THEN** it SHALL be handled as a defect and counted toward the `AUTH` count

#### Scenario: Message text never echoed
- **WHEN** the error body message contains `secret-probe-77`
- **THEN** no event payload, logger call or status field SHALL contain it

### Requirement: Contract errors apply nothing
A 200 response that fails the whole-answer check (invalid JSON, wrong `apiVersion`, wrong `batchId`, answers of another length, keys out of order or other, a status or level outside its enum, an unknown reject code, a rejected answer without a code) SHALL be a contract error: no answer SHALL be applied, `releaseInFlight()` SHALL return the claim, the case SHALL count as a failure with the backoff of a transient failure, and after 3 consecutive contract errors the status SHALL be `BLOCKED` with reason `CONTRACT` while the backoff goes on. An unknown reject code SHALL NOT be quarantined.

#### Scenario: Swapped answers
- **WHEN** answers 3 and 4 of a 5-item response are swapped
- **THEN** no entry SHALL change and the resend SHALL be safe

#### Scenario: Unknown reject code
- **WHEN** a response answers `REJECTED` with code `SOMETHING_NEW`
- **THEN** no entry SHALL be quarantined, the 5 entries SHALL be released, and the failure SHALL be counted

#### Scenario: Unknown status value
- **WHEN** an answer has `status` `DEFERRED`
- **THEN** the whole response SHALL be refused

#### Scenario: Not JSON
- **WHEN** the response body is `<html>`
- **THEN** it SHALL be a contract error

#### Scenario: Third in a row
- **WHEN** three consecutive responses are contract errors
- **THEN** the status SHALL be `BLOCKED` with reason `CONTRACT` and a fourth attempt SHALL happen after the backoff

### Requirement: Version skew holds the upload (R-4)
The client SHALL send `X-Sync-Api-Version: 1` on every request. A 426 on any route SHALL set `updateRequired`: no entry SHALL be claimed, the claimed entries SHALL be released with unchanged `attempts` and retry times, nothing SHALL be quarantined, selling and enqueueing SHALL continue, the event `SYNC_UPDATE_REQUIRED {supportedMajorVersions}` SHALL be written once per hold, and the status SHALL be `UPDATE_REQUIRED`. While held, the only traffic SHALL be a probe `GET {base}/sync/v1/terminals/{terminalId}/high-water-mark?localLastSequence=<n>` on the backoff schedule; a 200 SHALL clear the hold. The client SHALL ignore `X-Sync-Max-Api-Version` above 1 and unknown members of responses.

#### Scenario: 426 on upload
- **WHEN** a request of 10 items answers 426 with `supportedMajorVersions` `[2]`
- **THEN** the status SHALL be `UPDATE_REQUIRED`, the 10 entries SHALL be `PENDING` with `attempts` unchanged, `counts().quarantined` SHALL be 0, one `SYNC_UPDATE_REQUIRED` event SHALL exist, and the receiver SHALL hold no item of that request

#### Scenario: Selling continues
- **WHEN** the hold is active and 5 more sales are completed
- **THEN** 5 entries SHALL be enqueued, no request to route 1 SHALL be sent, and `queueStatus.snapshot().depth` SHALL be 15

#### Scenario: Probe only
- **WHEN** the hold has lasted 20 minutes of fake time
- **THEN** the only requests SHALL be probes to route 3, each after a delay from the backoff schedule (ceiling at most 300,000 ms)

#### Scenario: Receiver upgraded
- **WHEN** the probe answers 200 after the receiver is replaced by one that speaks major 1
- **THEN** `updateRequired` SHALL clear, the 15 entries SHALL be sent and acknowledged, the receiver SHALL hold each key once, and `SYNC_UPLOAD_STATE_CHANGED` from `UPDATE_REQUIRED` to `OK` SHALL be written

#### Scenario: 426 that excludes version 1
- **WHEN** the 426 answers `supportedMajorVersions` `[2, 3]` and the probe keeps answering 426
- **THEN** the status SHALL stay `UPDATE_REQUIRED` and the probe delay SHALL not exceed 300,000 ms

#### Scenario: Newer receiver that still speaks 1
- **WHEN** a 200 response carries `X-Sync-Max-Api-Version: 2` and an extra member `futureField` in the body and in each answer
- **THEN** the answers SHALL be applied and no state change SHALL happen

#### Scenario: Header on every request
- **WHEN** a cycle sends an upload, a status query, a mark query and a gap confirmation
- **THEN** every request SHALL carry `X-Sync-Api-Version: 1` and, for the POST requests, the body member `apiVersion` `"1"`
