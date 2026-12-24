VERDICT: PASS

Scope: `git diff 155a6e0..HEAD` (HEAD `7b69882`) in `dte-sii-bridge/`, plus a skim of the whole branch. No code modified. I ran `tsc --noEmit` (clean) and the full Jest suite: 45 suites passed, 1072 passed, 10 todo, 0 failed. The `it.failing` that QA round 5 added for the last-delivery defect is gone, replaced by a normal passing test. Paths are relative to `dte-sii-bridge/`.

## Round-4 B-1: closed

- `src/services/sii-auth.service.ts:~214-222`: a token answer without `TOKEN` now throws `SiiUnavailableError` (retryable). `SiiRejectedError` is no longer imported there, so the auth step cannot produce `SII_REJECTED`.
- `src/handlers/dispatch-consumer.handler.ts:~303-307, ~341, ~409`: the second guard I asked for is in place. `uploadStarted` becomes true only after `recordAttempt`, and `SII_REJECTED` is recorded as `rejected` only when `uploadStarted` is true. An `SII_REJECTED` raised earlier falls through to the generic retry path.
- Tests (`tests/unit/handlers/dispatch-consumer.test.ts:~589-620`) cover both guards: a token response with no `TOKEN` gives no upload, no `submission` tag and no publish; a `SiiRejectedError` thrown from `getToken` records nothing. The two tests assert what B-1 required.

## Round-5 items

- **N-1** `document-builder.service.ts:41-45`: boleta `IdDoc` order is `IndServicio` then `FchVenc`; `boleta-shape.test.ts` updated. The order is still UNVERIFIED against the XSD (U-5/U-11), now stated in the comment.
- **N-2** `sii-upload.service.ts:~116-128`: STATUS 5 gives `SiiTokenRejectedError`, STATUS 9 gives `SiiUnavailableError`. Both checks run before the `trackId` test, so neither becomes a rejection. The consumer clears the attempt marker in both cases (the token-refused branch existed; the new `uploadStarted && SiiUnavailableError` branch is the STATUS 9 path). Tests cover 5, 9, and that 7/8 are still rejections. The table is flagged from memory under U-6 in `CLAUDE.md`.
- **N-5** `router.ts:~398-405`: `assertEnvelopeMatchesIdentity` requires `Caratula/RutReceptor` equal to the SII RUT, so a receiver copy cannot claim a folio. It runs before the claim, as the other envelope checks do. `readEnvelopeIdentity` returns `rutReceptor` as an optional field. `router.test.ts` is updated.
- **Defect 1** `dispatch-consumer.handler.ts:~233-247`: `publishLastDeliveryFailure` publishes `failed` with `errorCode` on the last delivery for the token-refused and STATUS 9 branches. It uses `publishTerminal`, so a publication failure is logged and never replaces the original error, and the caller still rethrows to reach the DLQ. Covered by the QA round 5 tests.
- **U-4 note** is in `CLAUDE.md`.

## Non-blocking (round-4 items: no regression seen)

1. `dispatch-consumer.handler.ts:~420-431`: the generic last-delivery path still calls `publish('failed', ...)` directly, not `publishLastDeliveryFailure`. If that publish throws, it propagates before `scheduleRetry`. The message still goes back to SQS through the thrown error, so the effect is only a skipped visibility change on the last delivery, which is irrelevant at the redrive limit. Low severity; use `publishLastDeliveryFailure(code)` here so the three branches share one code path (it also repeats the same log line).
2. `publishLastDeliveryFailure` emits the "retry limit exhausted" error log without the `reason` that the generic branch includes. Cosmetic.
3. The round-4 non-blocking items (stale `caf.service.ts` comments, `callbackUrlFor` swallowing `HeadObject` errors, tag-write failure logged at `warn`, loose `parseUploadResponse` paths, `clearAttempt` failure at `warn`, tree-walker duplication) are unchanged by this round. None is a regression and none is high severity.
4. `tests/unit/handlers/dispatch-consumer.test.ts` uses `as never` for the injected `auth` stubs in tests only. `src` has none. Acceptable.

## Whole-branch skim

I found nothing of high severity. The folio-safety invariants (claim before upload, write-ahead marker, in-doubt on ambiguous answers, terminal outcomes never overwritten, rejection recorded only from the upload) are consistent across the consumer, upload and auth services. U-1..U-11 are treated as accepted.
