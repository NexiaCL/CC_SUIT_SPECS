VERDICT: CHANGES

Scope: `git diff main..HEAD` of the worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, 13 commits, all new code. I read the signing, dispatch, consumer, archive, certificate, auth, upload and router paths in full. I did not re-run `npm run ci` (reported green). One finding (H1) I reproduced with a throwaway test, since deleted; the worktree is unchanged.

The deliberate constraints (SHA-1, ISO-8859-1 `Buffer` pipeline, no database, the ten `it.todo`) are respected and not reported. The encoding pipeline, the TED byte discipline, the conditional-write folio claim and the post-submit marker design are sound. The blocking findings are about what the code does when reality differs from the synthetic fixtures, and about the one irreversible step (the folio claim).

All paths below are relative to `dte-sii-bridge/`.

## HIGH (blocking)

### H1. A pretty-printed CAF cannot be stamped: every real SII CAF is likely to fail verification 1
- `src/services/caf.service.ts:43-50,108` embeds the `<CAF>` element verbatim, whitespace included, in `DD`.
- `src/services/ted.service.ts:36-51` signs those exact bytes (`FRMT`).
- `src/services/ted-barcode.service.ts:33,44` (`cleanTedWhitespace`) then strips `>\s+<` from the TED re-read out of the signed document.
- `src/services/sign-document.service.ts:88-92` verifies `FRMT` over the cleaned `DD`, which is not the signed `DD`.
- Result: any CAF with newlines or indentation between elements throws `CAF_ERROR: The electronic stamp ... does not verify`.
- I reproduced this by pretty-printing the `tests/helpers/caf.ts` fixture around `<DA>`/`<FRMA>`: `signDocument` throws `CAF_ERROR`.
- The fixture joins its lines with `''` (`tests/helpers/caf.ts:69`), so the suite never exercises whitespace. SII-issued CAFs are indented, to my knowledge; I did not have one to confirm.
- The gate fails closed, so this is not a silent wrong document. It does mean `signDocument` would be unusable on real input, and the real contract is undecided: sign the cleaned CAF, or print the uncleaned one. The legacy Java cleaned it (`XMLUtil.getCleaned`).
- Fix: decide whether the signed and printed `DD` carries the CAF cleaned or raw, then apply the same transformation at sign time, extraction time and verify time. Add a test with an indented CAF and a CAF containing `\r\n`.
- Related: `extractTed` takes the first `<TED` and first `</TED>` by index (`ted-barcode.service.ts:37-38`). A `TED`-prefixed element name earlier in the document would break it (`<TED` also matches `<TEDX`). Low risk, but use a delimiter-aware match.

### H2. Every non-retryable error in the consumer is recorded as a permanent SII rejection, which burns the folio
- `src/handlers/dispatch-consumer.handler.ts:279-297`: `!retryable` leads to `recordSubmission(..., 'rejected')`, a tag on the claim object that is never cleared, and then `publish('rejected')`. The redelivery guard at `:216-234` honours that tag forever.
- But `retryable` defaults to false on every `BridgeError` (`src/utils/errors.ts:44`). Errors that never reached the SII's judgement are classed as rejections:
  - `CertificateError` for an S3 HEAD/GET throttle or a Secrets Manager throttle (`src/services/certificate.service.ts:112,130,157`, all non-retryable).
  - `SiiRejectedError` for "no TOKEN element" (`src/services/sii-auth.service.ts:186-192`). `requestToken` never checks `response.status`, so a 5xx or 429 HTML page becomes a permanent rejection.
  - `SiiRejectedError` for any upload response without a `trackid` at HTTP 4xx, including 401/403 (expired or revoked token) and 408/429 (`src/services/sii-upload.service.ts:93-105`). Only `>= 500` is treated as transient.
  - `InternalError` from `archive.read` with an empty body (`src/services/archive.service.ts:147-149`).
- Effect: one transient AWS throttle or one expired cached token marks a folio "rejected" with no upload attempted, and the same correlationId can never resume it. This strands CAF folios, which are a regulated, non-reissuable resource.
- Fix, in this order:
  1. Gate the "record rejected" branch on `error instanceof SiiRejectedError` raised from the upload path, not on `!retryable`.
  2. Treat 401/403 as "invalidate the cached token and retry" (`SiiAuthService.invalidate` exists and is never called, see M3), and 408/425/429 as retryable.
  3. Make S3 and Secrets Manager failures in `CertificateService` retryable, and keep only bad-password and bad-keystore errors non-retryable.
  4. Check `response.ok` in `requestToken`.
- Tests are missing for all of these. `tests/unit/handlers/dispatch-consumer.test.ts` has no case where a non-SII `BridgeError` or a 4xx status reaches the consumer; the response stub is `ok: status < 400` (`:80-81`).

### H3. The folio ledger, the submission key and the dedup id ignore `environment`
- `src/services/archive.service.ts:43-46` builds the key as `rutEmisor/year/month/tipoDTE/folio.xml`.
- `src/services/dispatch.service.ts:34-35` builds the dedup id from `rutEmisor|tipoDTE|folio`.
- `src/handlers/dispatch-consumer.handler.ts:86,197` builds the in-memory submission key the same way.
- `environment` is a per-request field with no tie to the deployed stage (`src/utils/config.ts:1-8`, and design D1). One bucket serves both.
- Consequences:
  - A certification dispatch of folio N makes the later production dispatch of folio N fail with `DUPLICATE_FOLIO`.
  - A certification run of the same folio is served the earlier outcome from the container map or marker without ever contacting the SII. That is a silently wrong "accepted" and trackId for the wrong environment.
  - The token cache does key on environment (`sii-auth.service.ts:89`), so the codebase is inconsistent about this.
- Fix: put `environment` in the archive key prefix, the dedup id and the consumer's submission key. This is a key-format change, so decide it before the first object is written.
- Decide also whether a `production` request against a non-production stage should be refused, and write that into the spec.

### H4. Duplicate-submission windows that the "exactly once" comment overstates
- Fail-open tag read: `src/services/archive.service.ts:227-231` returns `undefined` on any `GetObjectTagging` error. The consumer then uploads (`dispatch-consumer.handler.ts:216-236`). A transient S3 error on a redelivery is exactly when the marker matters. Make a read failure retryable instead of "not submitted". Only a genuinely absent tag set should mean "not submitted".
- Best-effort tag write: `archive.service.ts:200-206` swallows `PutObjectTagging` failures. If the write fails and the SNS publish then fails, a redelivery on a cold container re-uploads the same folio. The in-memory map covers only the warm container. This should at least be an error-level log with an alarmable field. Consider throwing after the SNS publish, so the failure is visible while the in-memory record protects the same container.
- No timeouts: none of the SII `fetch` calls (`sii-upload.service.ts:73`, `sii-auth.service.ts:123,133`, `status-query.service.ts` `postSoap`, `notification.service.ts:93`) has an `AbortSignal`. A hung upload runs into the 120 s Lambda timeout after the SII may already have accepted the body, and no marker is written. SQS then redelivers a message whose outcome is unknown. Add `AbortSignal.timeout(...)` well below the Lambda timeout, and classify an abort on upload as "outcome unknown" with its own log field. The callback fetch can currently stall a record that has already published, which is a fault of the same kind.
- A transport error on the upload (`sii-upload.service.ts:83-88`) is handled the same way: after the request body is sent, a socket reset is ambiguous, yet it is treated as "safe to retry". With the marker design this is unavoidable, but it should be a documented residual risk, not a "never twice" claim (`dispatch-consumer.handler.ts:201`, `sii-upload.service.ts:8-9`).

### H5. The envelope, which is what claims the folio, is never verified before the irreversible claim
- Verification applies only to the document (`sign-document.service.ts:88-107`). In `src/services/router.ts:220-252` the envelope is built by `buildEnvelopeCopies` and then archived and claimed (`dispatchEnvelope`) with no signature check and no structure check. Nothing in `envelope.service.ts` verifies its own `SetDTE` signature.
- The claim has no compensating delete by design (D7). A malformed envelope therefore burns the folio, is submitted, is rejected, and is recorded as rejected.
- Fix: run `verifyEnveloped(envelopeBytes, certificatePem, { referenceUri: '#' + setDteId })` before the claim, plus a cheap structural check of `EnvioDTE`/`EnvioBOLETA`.
- Also (`router.ts:220-235`): `resolucion` and `fechaEmision` are re-read from the raw request after signing and after the oversize S3 write (`:210-216`), via `requireField`. They should come from the validated payload. They are validated by `validateSignDocumentPayload`, but `fechaEmision` is only checked as truthy (see H6).

### H6. Type safety at the payload boundary is presence-only, and the folio identity is not tied to the document
- `src/services/document-validation.ts:41-79` checks truthiness. It never checks `typeof` for strings, array shape or the numeric type of the optional totals. `montoNeto`, `montoExento` and `iva` are used unvalidated in `src/services/totals.ts:42-54`. A string `"1000"` for `montoNeto` hits `"1000" + 0 + 0` string concatenation and then `Math.abs` coercion. That is a money path.
- `montoItem` and `montoTotal` accept negative and fractional numbers. SII amounts are whole pesos.
- `fechaEmision` has no format check, yet it becomes S3 key path segments (`archive.service.ts:43-45`: `split('-')`). A malformed value gives a key like `undefined/undefined` or lets the caller inject `/` segments.
- Casts: `router.ts:172,187` use `request as never` to defeat the type system at the point where untrusted JSON enters. `caf.service.ts:61` types the parsed CAF as `Record<string, any>`, and `router.ts` reads `request.receptor as {...}` in several places.
- The `dispatchEnvelope` operation (`router.ts:336-350`) takes `rutEmisor`, `tipoDTE`, `folio` and `fechaEmision` from the request as given. Nothing ties them to the content of the archived envelope. A caller can claim folio A while archiving and submitting an envelope for folio B, so the ledger and the submission diverge. The only protection is that the caller is a trusted IAM principal.
- `correlationId` is caller-supplied and untrusted. It is used in S3 object metadata (`archive.service.ts:92`) and in an S3 key (`router.ts` `storeOversizedBody`, `responses/${correlationId}/...`), unchecked for length or character set. A non-ASCII or over-long value produces an opaque S3 failure after the signing work is done.
- The CAF `RE` is never compared with `payload.emisor.rutEmisor` (`caf.service.ts:102` reads it and nothing uses it). Stamping with another emitter's CAF is accepted here, rejected by the SII later, and the claim has been made by then.
- Fix: one runtime schema (zod or hand-rolled) at the router boundary that produces a `SignDocumentPayload`, with the `as never` casts removed. Check RUT format and DV, integer pesos, ISO date format, and `caf.rutEmisor === emisor.rutEmisor`. For `dispatchEnvelope`, parse the identity out of the envelope bytes, or at least assert it matches.

## MEDIUM

### M1. A fresh set of AWS clients is built on every invocation of the two API handlers
- `src/handlers/invoke.handler.ts:17` and `src/handlers/api.handler.ts:50` call `defaultDependencies(systemClock)` per invocation, which constructs `S3Client`, `SQSClient`, `SNSClient` and `SecretsManagerClient` each time (`router.ts:544-548`). A new client per invocation means no connection reuse and a new credential-provider chain each time.
- The consumer hoists its clients to module scope (`dispatch-consumer.handler.ts:333-338`), and `containerClients` is the right pattern. `router.ts:260,360,530-531` also falls back to `new SQSClient({})`/`new S3Client({})` inline.
- Fix: hoist `defaultDependencies` to module scope in both handlers.

### M2. `verifications.schema: true` is reported as schema verification, but the deployed mode is "structural"
- `sign-document.service.ts:94-101,115,128` returns `schema: true` without the mode. The runtime gate is the structural fallback (`schema-validation.service.ts:15-29`), not the XSD. A consumer reading `verifications.schema` will believe the official XSD passed. Return the mode (and `schemas`) with the verification result, or name the field `structure`.

### M3. The token cache is never invalidated on a downstream rejection
- `SiiAuthService.invalidate` (`sii-auth.service.ts:93`) has no caller anywhere in `src/`. A token the SII has revoked, or that is shorter-lived than the assumed 6 hours (`:22`), stays cached for the whole warm container. The consumer then repeatedly fails uploads with the same token (and, per H2, records them as rejections). Invalidate on 401/403 from upload or status calls and retry once.
- `TOKEN_LIFETIME_MS` is an assumption, not a documented SII figure. Mark it UNVERIFIED next to U-4.

### M4. Unbounded or order-dependent state
- `recordedSubmissionsFor` (`dispatch-consumer.handler.ts:86`) grows by one entry per folio for the life of the container. Small per entry, but unbounded. Cap it the way the certificate cache is capped (`certificate.service.ts:227-236`).
- `containerStateFor` is keyed by a `WeakMap` on the `fetch` function (`src/utils/container-state.ts:16-27`). That is correct, but a test-driven design leaking into production semantics: "the transport" is not what the state is about. It works, so this is a note, not a request.
- `MAX_RECEIVE_COUNT = 5` (`dispatch-consumer.handler.ts:31`) is duplicated in `serverless.yml:142`, kept in sync by a comment. Pass it through an environment variable, or add a test that parses the yml.
- `serverless.yml:121-125`: `batchSize: 1` with `MessageGroupId = rutEmisor` means a single failing message holds back every later document of that emitter for up to the retry window, which can reach 900 s times 5. That is a designed trade-off, but it should be stated in the design, because the first transient SII outage will stall all of an emitter's boletas.

### M5. Remaining correctness and robustness gaps
- `sii-upload.service.ts:131-170` and `sii-auth.service.ts:57-71` search the parsed tree for a tag name anywhere, depth-first, first match wins (`walk`, `findValue`). A `STATUS` or `TRACKID` nested in an error detail block can be picked up as the real one. Tighten to the known response paths once U-6/U-7 are verified.
- `sii-upload.service.ts:164`: `trackId !== '0'` handles one sentinel. Anything else numeric but invalid is accepted as a trackId and recorded as accepted.
- `dispatch.service.ts:63-78`: `validateCallbackUrl` accepts any https host. There is no allowlist, so the consumer will POST the result to a caller-chosen URL. Not SSRF into a VPC (there is none), but it is an outbound channel carrying `rutEmisor`, folio and trackId. Add a host allowlist or document the decision.
- `archive.service.ts:96`: the callback URL is stored in S3 user metadata, which is headers. It must be ASCII (and below the 2 KB metadata limit). A URL with non-ASCII characters fails the claim `PutObject` after signing. `new URL(...).href` would normalise it. Validate or percent-encode it.
- `archive.service.ts:132-138`: `claimOwner` swallows every `HeadObject` error and returns `undefined`, so a transient S3 error during the 412 handling reports `DUPLICATE_FOLIO` (a business error) for what is a retryable resume. Distinguish "not found" from "failed".
- `dispatch-consumer.handler.ts:132`: `JSON.parse(record.body) as DispatchQueueMessage` is unvalidated and unguarded. A poison message throws an unclassified error and burns five retries before the DLQ. Parse and validate it, and treat a malformed message as terminal.
- `dispatch-consumer.handler.ts:341-349`: records are processed sequentially and a throw aborts the loop. With `batchSize: 1` this is harmless today. If `batchSize` is ever raised, switch to `reportBatchItemFailures`.
- `router.ts:94-109` (`resolveDocumentBytes`): reads an arbitrary caller-supplied bucket and key with the Lambda role. IAM limits it to the archive and certificate buckets, but the caller can read any archived envelope, or the keystore, and have it echoed. Pin the bucket to the archive bucket.

## LOW / maintainability

- Duplicated code: `splitRut` in `sii-upload.service.ts:42` and `status-query.service.ts:48`. The recursive tree-walkers (`findValue`, `findText`, the `find`/`walk` in `parseUploadResponse`, `findNodes`) exist in three places. The identical dispatch wiring (`ArchiveService` + `dispatchEnvelope` + three env lookups) is in `router.ts:243-267` and `:341-367`.
- `handleSignDocument` (`router.ts:164-278`) does validation, certificate load, signing, inline-vs-S3 sizing, envelope build, claim and enqueue. Split it. The sizing step serialises the whole response (including base64 PDF417 and print fields) once just to measure it, then serialises again.
- Comment errors: `dispatch-consumer.handler.ts:35` says 900 s is the SQS maximum for a visibility change. It is 12 hours in total. 900 s is a policy choice, not an API limit.
- `sign-document.service.ts:64-65` re-validates a payload the router already validated (`router.ts:172-178`). It is harmless for stateless safety, but it is the second parse of the CAF with private key material. Pass the parsed result through.
- `certificate.service.ts:83`: an unsalted SHA-256 of the password is used in a cache key held in memory only. Acceptable. Use an HMAC with a per-container random key if you want to remove the question.
- `certificate.service.ts:158` puts the `secretArn` in the error message and details. Fine (an ARN is a name, not a value), but note the account id is exposed to the API caller.

## Tests

- Over-fitted fixtures: the synthetic CAF has no whitespace (H1). The upload stub treats every status below 400 as ok (`dispatch-consumer.test.ts:80-81`). There is no consumer test for a non-SII `BridgeError`, a 4xx status, or a tag-read failure (H2, H4). `recordSubmission` failure is covered only by log expectations, not by a "second delivery on a cold container" test.
- Money and folio paths lack edge cases: string and negative amounts, fractional pesos, `montoNeto` absent on a DTE, `fechaEmision` malformed or in another month than the retry, and two environments with the same folio (H3, H6).
- `tests/unit/qa/qa-contract.test.ts` and `qa-round2.test.ts` are a separate layer of QA tests written against the implementation. Several contract expectations there are satisfied by the same mock they configure. Spot-check that each fails when the production line is removed.
- Coverage 83.8% branches is respectable, but the uncovered branches are likely the error branches that matter here (H2, H4). Run `--coverage` and read the consumer and archive uncovered branch list, not the summary.

## Out of scope for this job (noted, not blocking)

- No alarm or runbook on the DLQ, and no alarm on the `retryable: true` "enqueue failed after the folio claim succeeded" log line (`dispatch.service.ts:136`). Needed before production, but belongs to platform work.
- `getEnvelopeStatus` and the registry query have no result caching and rely on the same token cache (M3).
- Dependency pins are exact and recent. Run `npm audit` in CI before release (not run here).

## Verdict reasoning

Blocking: H1 (stamping fails on indented CAFs, which a golden fixture would have revealed), H2 and H3 (irreversible folio loss or a false cross-environment result), H4 and H5 (duplicate or poisoned submissions), H6 (money path and ledger identity are not validated at the boundary). I would expect H1 to need a decision from the spec owner (clean or raw CAF in `DD`). The rest are code changes with local scope.
