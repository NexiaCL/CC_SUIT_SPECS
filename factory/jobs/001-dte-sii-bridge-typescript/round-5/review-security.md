VERDICT: PASS

# Security review, job 001-dte-sii-bridge-typescript, round 5

Scope: worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript`, diff `155a6e0..HEAD` (15 files, source changes in 6). Paths are relative to the worktree. No code was modified. I read the diff and the surrounding code in `dispatch-consumer.handler.ts`, `sii-upload.service.ts`, `archive.service.ts` (`clearAttempt`) and `outbound.ts` (`siiExcerpt`). I did not re-run the test suite (QA round 5 is PASS).

No blocker or high finding. Round-4 PASS stands: the diff touches no IAM, `serverless.yml`, callback validation, logger, auth middleware or SQL. The five rules hold: no SQL, no hardcoded secrets or cloud credentials, the SigV4 route is unchanged, and no request bodies are logged.

## Points checked

**1. The `failed` notification leaks nothing.**
`dispatch-consumer.handler.ts:241-247` (`publishLastDeliveryFailure`) publishes `publishTerminal('failed', { errorCode })`. The only caller-visible fields are `correlationId`, `rutEmisor`, `tipoDTE`, `folio`, `outcome` and the `errorCode` string (a bridge error code such as `SII_TOKEN_REJECTED`). No `glosa`, no error message and no `details` are published. The log line carries `errorCode`, attempt and max attempts only. A publication failure is caught and logged with `error.message` of the SNS/fetch error, and never replaces the original error, because the caller rethrows afterwards. The two new branches `throw` after publishing, so the generic last-delivery `publish('failed')` at line ~412 does not run a second time for the same delivery.

**2. Error paths leak no certificate, CAF, password or raw SII body.**
- `sii-auth.service.ts:217-222`: the missing-`TOKEN` error puts `siiExcerpt(body)` in `details.reason`. `siiExcerpt` strips control characters and tags, collapses whitespace and caps at 200 characters (`outbound.ts:52-59`). The consumer never forwards `details` to the topic or callback, and logs only `errorCode`. The only other readers are synchronous callers of the auth service, which receive the same sanitised, bounded excerpt as in round 4 (H-6). The request that caused the error contains the signed `getToken` and the seed, not the certificate or password, and none of it is echoed.
- `sii-upload.service.ts:116-127`: the new STATUS 5 and 9 errors carry only `estado` and the upload `host`. The body is not included.
- `router.ts:398-405`: the new RutReceptor `ValidationError` message names the expected constant `SII_RECEIVER_RUT` and `details.field`. It does not echo the supplied value.

**3. Retry on STATUS 5 / 9 cannot cause unbounded retries.**
Every new branch rethrows after `scheduleRetry`, so SQS redrives. Retries are capped by the queue redrive policy (`maxReceiveCount`, matched by `MAX_RECEIVE_COUNT`). On the last delivery the message goes to the DLQ and `failed` is published. The backoff is applied by `ChangeMessageVisibility` on the record's own receipt handle. A caller cannot raise the retry count: the queue message is built by the router after validation, and the consumer validates it again.

**4. Marker clearing cannot cause a duplicate submission, with one accepted residual.**
- `clearAttempt` (`archive.service.ts:231-250`) clears only when the tag is exactly `attempting`. It never touches `accepted` or `rejected` markers, so a recorded outcome cannot be erased. If clearing fails it logs a warning and the next delivery stops as in doubt, which is the safe direction.
- `uploadStarted` is set only after `recordAttempt` succeeds, and the `SiiUnavailableError` branch requires it. Within the upload call, `SiiUnavailableError` is thrown only for STATUS 9 (`sii-upload.service.ts:125`). Transport failures, 5xx, 408/425/429 and unparseable bodies still raise `SiiInDoubtError`, which keeps the marker and stops. Token-step `SiiUnavailableError` (before the marker) falls through to the generic retry path, and no rejection is recorded.
- Residual (low): clearing the marker on STATUS 5 or 9 trusts the SII's status table, which is from memory of the manual (U-6). If the SII returned STATUS 9 but had actually queued the file, a retry could submit the same folio twice. The SII rejects a duplicate folio, so the cost is a rejected second upload, not a leak or a compromise. This is already recorded as UNVERIFIED in `CLAUDE.md` and in `docs/spec-scenario-coverage.md`. Fix: no code change. Clear U-6 against certification before production.

**5. Token-step error change (`SII_REJECTED` to `SII_UNAVAILABLE`).**
`SII_REJECTED` is now recorded only when `uploadStarted` is true (`handler:410`). A token-step error can no longer retire a folio. This reduces the risk of a permanent denial of a folio by a front-end 4xx. Retries stay bounded as in point 3.

**6. RutReceptor check (`router.ts:398-405`).**
It fails closed: a missing or different `RutReceptor` is refused before the claim. This closes a path where a receiver copy would burn a folio. It is a validation tightening with no new input surface. `readEnvelopeIdentity` reads the value through the existing parser path.

**7. Boleta element order.**
`document-builder.service.ts:44-45` swaps two element positions. There is no security impact.

## Non-blocking findings

- **N-1. Low, `dispatch-consumer.handler.ts:396`.** The `SiiUnavailableError` branch is guarded by `uploadStarted`, but `clearAttempt` is unconditional on the token branch and on this one. This is correct today. If a later change lets `SiiUnavailableError` come from another call made after `recordAttempt`, the marker would be cleared after a possible submission. Fix: add a test that pins that `SiiUnavailableError` is thrown after the file is sent only for STATUS 9. No code change required now.
- Round-4 non-blocking items N-1 to N-6 and the deferred H-1 and H-5 are unchanged.

## Deploy note

Unchanged from round 4: set `callbackHostAllowlist` per stage, and do not describe the service as SII-ready until the U items (notably U-6 for the STATUS table) are cleared.
