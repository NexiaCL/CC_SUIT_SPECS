VERDICT: CHANGES

Scope: `git diff main...HEAD` of `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, HEAD `155a6e0`, no code modified. I re-read the consumer, archive, upload, auth, CAF and TED paths against the round-2 findings and the rework brief. I did not re-run the suite (QA round 4 reports tsc clean, 1002 passed, 10 todo). The finding below is from reading the code, not from a reproduction. Paths are relative to `dte-sii-bridge/`.

## Round-2 findings: status

| Round-2 finding | Status | Evidence |
|---|---|---|
| H1 indented CAF fails stamp verification | Closed | `caf.service.ts` `normaliseCafElement` strips inter-tag whitespace once, before signing, so signed, embedded and printed `DD` are the same octets. `extractTed` is delimiter-aware (`/<TED[\s>]/`). |
| H2 non-retryable errors recorded as SII rejection | **Partly closed, see B-1** | Upload 401/403 is `SiiTokenRejectedError` (retryable, token invalidated, attempt cleared). 5xx/408/425/429 and unparseable bodies are `SiiInDoubtError`. The auth step still raises `SiiRejectedError` and the consumer still records it as a rejection. |
| H3 `environment` missing from ledger, dedup id, submission key | Closed | `archive.service.ts` `archiveKeyFor` / `folioIdentityKey`; consumer uses `folioIdentityKey(identity)`. |
| H4 fail-open tag read, no timeouts | Closed | `submissionRecord` throws a retryable `InternalError` on a read failure. `outboundInit(...)` with a timeout and no redirects on upload and token calls. Tags merge and a terminal outcome is never replaced (`mergeTags`). Write-ahead marker and `IN_DOUBT` added. |
| H5 envelope not verified before the claim | Closed | `router.ts:387-430` `assertEnvelopeMatchesIdentity` verifies the signature and ties the identity to the bytes before `claim`. |
| H6 presence-only validation, `as never` casts | Closed | No `as never`, `as any` or `: any` remains in `src`. `document-validation.ts` checks integer, finite and range. |
| M1 per-invocation AWS clients, M2 schema mode, M3 token invalidation, M4 unbounded map | Closed | `setBounded` caps the submission map; `auth.invalidate` is called on `SiiTokenRejectedError`. |
| M5 queue message unvalidated, claim owner swallows errors | Closed | `parseDispatchMessage` runs before any I/O; `claimOwner` distinguishes not-found from failure. |

## Blocking

### B-1. A token-less answer from the SII token endpoint permanently marks the folio rejected, and no upload was ever made
- `src/services/sii-auth.service.ts:216-220` throws `SiiRejectedError` (`SII_REJECTED`) when the token response has no `TOKEN` element. The status check above it (`:205-212`) covers only 5xx, 408 and 429, so a 4xx, a 200 with an error body, or an "expired seed" answer all reach this throw.
- `src/handlers/dispatch-consumer.handler.ts:~327-340` handles `code === 'SII_REJECTED'` by `recordSubmission(..., 'rejected')` and `publishSubmissionResult('rejected')`, with no check of where the error came from. The tag is terminal: `mergeTags` never replaces it, and the redelivery guard republishes it forever.
- Result: an authentication failure (certificate not yet authorised at the SII, a seed that expired between the two calls, an SII front-end 4xx) is recorded as the SII's judgement of the document. The folio is claimed, never uploaded, and cannot be resumed by the same correlationId. This is the failure round-2 H2 named ("`SiiRejectedError` for no TOKEN element") and the rework brief item 5 asked to close. The upload half was fixed; the auth half was not.
- No test covers it: `rg "no TOKEN" tests` finds nothing, and the consumer tests do not drive a token response without `TOKEN`.
- Fix: stop the token step from throwing `SII_REJECTED`. Throw a retryable error (for example `SiiUnavailableError`, or a distinct `SiiAuthenticationError` with `retryable: true`) so the message goes back to the queue and only reaches the DLQ after `maxReceiveCount`. As a second guard, record `rejected` in the consumer only when the error was raised by `uploadEnvelope`, for instance by wrapping the upload call and catching `SiiRejectedError` there. Add a consumer test: token response 200 with no `TOKEN`, expect no upload, no `rejected` tag, and the message rethrown.

## Non-blocking

1. `src/services/caf.service.ts:~58-60`: two stacked doc comments over `extractCafElement`. The first ("Extracts the `<CAF>` subtree verbatim") is stale and contradicts the second, which says whitespace is removed. Delete the first. The `cafElementBytes` field comment (`:34`, "exactly as supplied ... untouched") is also now wrong.
2. `normaliseCafElement` removes whitespace between tags of the CAF as a whole. Whether the SII's `FRMA` covers the indented `DA` or the compact one is not known (U-10); the code and comment assume compact. Keep this on the U-10 list so it is checked against a real CAF.
3. `src/handlers/dispatch-consumer.handler.ts`: the consumer records `accepted` in the warm map before `recordSubmission`, and `recordSubmission` swallows a tag failure with a `warn`. If the tag write fails and the publish then fails, a cold-container redelivery sees `attempting` and publishes `IN_DOUBT`, losing a known trackId. The trackId is in the `publishSubmissionResult` error log, so it is recoverable, but raise the tag-write failure to `error` with `trackId` in the fields so it can be alarmed.
4. `src/services/archive.service.ts:~132` `callbackUrlFor` swallows every `HeadObject` error and returns `undefined`. A transient S3 error then publishes the result without the callback, and the caller never learns it. Distinguish not-found from failure, and let a failure retry.
5. `src/services/sii-upload.service.ts` `parseUploadResponse` still finds `TRACKID` / `STATUS` / `GLOSA` anywhere in the tree, first match wins. Tighten to the known paths once U-6/U-7 are verified.
6. `clearAttempt` failure is swallowed with a `warn`; the next delivery then stops as in doubt. That is the safe direction, but it makes a stale token turn into a manual resolution. Log at `error` so it is visible.
7. `src/services/archive.service.ts:~147` `archive.read` with an empty body throws a non-retryable `InternalError`; the consumer retries any non-rejected error, so this is harmless, but the flag misleads.
8. Duplication noted in round 2 (three tree-walkers, `splitRut` copies) was not addressed. Low priority.
9. Tests: QA round 4 mutation-tested the dispatch deduplication and RUT guards. The auth-failure path (B-1) and the callback-lookup failure (item 4) are the two untested error branches I found.

## Verdict reasoning

Everything from round 2 is closed except one branch of H2. B-1 loses a regulated, non-reissuable folio on a condition that is realistic (the token step failing for a non-document reason) and gets no retry. It is a small, local fix (one error class and one test). Nothing else rises above non-blocking.
