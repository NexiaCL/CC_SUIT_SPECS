VERDICT: PASS

Domain review, job `001-dte-sii-bridge-typescript`, round 5. Worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, HEAD `7b69882`, diff `155a6e0..HEAD` (src: consumer handler, builder, envelope, router, auth, upload). Paths are relative to the worktree. I changed no code.

What I ran: `git diff 155a6e0..HEAD` read in full for `src/` and `CLAUDE.md`; `npx tsc --noEmit` (exit 0). I tried to re-run `npx jest` (full run, and a subset of five files); both hit the 120 s tool timeout with no output, so I did not observe a test result myself. I rely on `qa.md` (PASS) for the test count. Nothing here was observed against the SII; every "the SII will..." is domain judgement.

## Round-4 findings

| # | Status | Evidence |
|---|---|---|
| N-1 boleta `IdDoc` order | Closed (order still UNVERIFIED, U-5/U-11) | `document-builder.service.ts:44-46` now emits `IndServicio` before `FchVenc`, matching the `BOLETA_v11.xsd` sequence as I know it. `boleta-shape.test.ts` updated. The comment now correctly says the Java call order is not evidence. |
| N-2 upload STATUS 5/9 | Closed | `sii-upload.service.ts:119-128`: STATUS 5 is `SiiTokenRejectedError`, STATUS 9 is `SiiUnavailableError`, both tested before the trackid check and before the non-zero-STATUS rejection, so neither retires the folio. 7/8 stay rejections. The consumer handles both (below). |
| N-3 U-4 wording | Closed | `CLAUDE.md` U-4 now says protocol, not only host, and U-6 lists the STATUS table as from memory. |
| N-5 RutReceptor | Closed | `router.ts:398-405` requires `Caratula/RutReceptor` to equal `SII_RECEIVER_RUT` (normalised) after the signature check and before the claim. `readEnvelopeIdentity` returns it only when present, and a missing one is refused. |
| B-1 token failure burns the folio | Closed | `sii-auth.service.ts:217`: a token-less answer is now `SiiUnavailableError` (retryable, `SII_UNAVAILABLE`). The consumer records `rejected` only when `code === 'SII_REJECTED' && uploadStarted` (`dispatch-consumer.handler.ts:~410`), and `uploadStarted` becomes true only after `recordAttempt`, which comes after the token step. Two guards, as asked. An auth-step error falls to the generic branch: no tag, retry, `failed` on the last delivery. |
| Last-delivery `failed` | Closed | `publishLastDeliveryFailure` (`:239-248`) runs on the token-refused and STATUS 9 branches only on the final receive, publishes `failed` with `errorCode` only (no message text, so no payload quoted), uses `publishTerminal` so a publish failure is logged and never replaces the thrown error, and the caller still rethrows to reach the DLQ. The generic branch already published on the last delivery. |

## Assessment of the marker-clearing assumption

Clearing the `attempting` marker on HTTP 401/403, STATUS 5 and STATUS 9 is safe only if the SII did not take the file when it answered. What is assumed:

1. 401/403 and STATUS 5 are produced by the SII's authentication step before the body is parsed or a trackid is allocated. That is how I understand the token check on both upload services: the cookie is validated first, and a document is stored only after. UNVERIFIED (U-6).
2. STATUS 9 ("system blocked") means the upload service refused work, not that it blocked after storing. Same status table from memory.
3. The answer is a real SII answer. A 401/403 from an intermediary (WAF, load balancer) that forwards the request and then rewrites a late response is not a case I can exclude, but it is implausible for an answer produced before the origin responds.

The failure mode if an assumption is wrong is a second upload of an envelope the SII already holds. The SII then answers the duplicate with its own rejection, or a second trackid for the same folio; either way the document is not issued twice as a valid second legal document, but a rejection of the duplicate must not overwrite the first acceptance. That is protected: `mergeTags` never replaces a terminal outcome, and a duplicate's `rejected` would be refused as a replacement only if the first trackid was recorded. That holds only if the first `recordSubmission` ran, which it did not in the scenario where the SII took the file but the bridge saw a 401. So the residual risk is real but small, and it sits inside U-6. I rate the trade (retry instead of retiring a folio on an authentication error) as right for this domain, and no stronger evidence is available without a certification run. Recommended follow-up, not a blocker: on the first certification run, record the raw answers for a stale token and compare `getDocumentRegistryInfo` for the folio.

## New non-blocking findings

### M-1 (low). `clearAttempt` failure skips the last-delivery `failed` and the retry schedule
`dispatch-consumer.handler.ts` token-refused and STATUS 9 branches call `await archive.clearAttempt(...)` unguarded. If it throws, the handler throws that error, `publishLastDeliveryFailure` and `scheduleRetry` are skipped, and the marker stays. The next delivery then finds `attempting` and publishes `in_doubt` for a file the SII refused. This errs in the safe direction (no second upload) and needs a double fault (S3 tagging failing right after a successful upload call). Fix if cheap: catch the `clearAttempt` failure, log it at `error`, and carry on to the publication and rethrow. Not blocking.

### M-2 (low). The STATUS 5/9 check applies to any parseable upload answer carrying `estado`
`parseUploadResponse` also parses the boleta JSON answer, whose `estado` is a string state, not the DTE numeric STATUS. A boleta `estado` of exactly `"5"` or `"9"` is not a known value to my knowledge, so I see no collision today. If the boleta API ever returns numeric codes, the mapping would misclassify them. UNVERIFIED; settle with the boleta upload answer captured in U-6.

### M-3 (informational). Auth-step errors never reach `SII_REJECTED` now, so a permanently unauthorised certificate retries to the DLQ
A certificate the SII will never authorise is now retried up to `maxReceiveCount`, then `failed` with `SII_UNAVAILABLE` and a DLQ entry. That is the intended behaviour for B-1 and gives the operator a loud signal. The `errorCode` does not tell the platform "authentication", only "unavailable"; a distinct code would help triage. Not required.

## Not re-opened

U-1..U-11 accepted. Round-4 N-4, N-6, N-7, N-8 are unchanged and were low or informational.

## Unverified, needs real SII evidence

- STATUS table (5, 9) and 401/403 timing: certification upload run (U-6).
- Boleta `IdDoc` order, `DescuentoPct` on boleta `Detalle`: XSD validation (U-5, U-11).
- DTE seed/token protocol: certification run (U-4).
- Test results for this round: not re-observed by me; see above.
