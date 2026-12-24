VERDICT: PASS

**Orchestrator addendum (after the fix):** Defect 1 fixed by builder in 7b69882 (`publishLastDeliveryFailure`, 17 lines in `dispatch-consumer.handler.ts`); the 3 `it.failing` cases became plain `it.each`. Orchestrator re-ran `tsc` (exit 0) and `jest`: 45 suites, 1072 passed, 10 todo, 0 failed. The verdict above is superseded to PASS; the Defect 1 text below is kept as history.

QA round 5 for job `001-dte-sii-bridge-typescript`, after rework round 5. Worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript`. Builder HEAD was `c7adef3`; QA added commit `5ae1473` (tests and one doc row only, no production code). Tree is clean. Every mutation below was reverted.

The job is "implementation complete, SII-unverified" and must not be called SII-ready (see UNVERIFIED).

Reason for CHANGES: one reproducible defect against the spec scenario "Retry limit exhausted" (Defect 1). The four rework items (B-1, N-1, N-2, N-5) otherwise hold.

## Criteria

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| B-1 | A token answer without TOKEN never records or publishes `rejected`; folio not burned; redelivery retries | PASS | Token step now throws retryable `SiiUnavailableError`. The consumer records `rejected` only if `uploadStarted` (set after the write-ahead marker). 9 pre-upload failures (below) each give: zero uploads, no `submission` tag, zero SNS publishes, one `ChangeMessageVisibility`. A redelivery after a token-less answer uploads once and ends `accepted`. |
| B-1 | Auth throwing at other points | PASS | `getToken` throwing `SiiRejectedError`, `SiiUnavailableError` and a plain `Error`: no upload, no tag, no `rejected`. Seed 429/503 and no-SEMILLA; token 429/500/503, HTML 400, empty 200, ESTADO-2 answer: all retryable, nothing recorded. |
| B-1 | Upload-phase rejection still recorded | PASS | STATUS 1, 2, 3, 6, 7 (with TRACKID), 8, and STATUS 0 with no trackid: each recorded as `rejected` and published once. A redelivery republishes it and uploads nothing. |
| B-1 | Last delivery of a token-less answer | PASS | Publishes `failed` (not `rejected`), records no tag. |
| N-2 | Upload STATUS table | PASS | Service level: 1, 2, 3, 6, 7, 8 are `SiiRejectedError` with and without TRACKID. 5 is `SiiTokenRejectedError` and 9 is retryable `SiiUnavailableError`, with or without TRACKID, padded (` 5 `), as `ESTADO`, nested under `SII:RESPUESTA`, and as JSON number or string. Consumer level: STATUS 5 invalidates the token, clears the marker, schedules a retry; STATUS 9 clears the marker and retries; neither records an outcome, and the redelivery uploads and is accepted. Empty STATUS with no TRACKID is a rejection. HTML maintenance page stays `SII_IN_DOUBT`. |
| N-1 | Boleta IdDoc order | PASS | `boleta-shape.test.ts` asserts TipoDTE, Folio, FchEmis, IndServicio, FchVenc and the adjacent string. Mutation M7 fails it. Order is from memory of the schema: U-5, U-11. |
| N-5 | Receiver copy refused; SII RUT spellings; zero claims | PASS | SII RUT accepted as `60803000-K`, `60.803.000-K`, `60803000-k`, `60.803.000-k`. Refused with `VALIDATION_ERROR` and zero S3 puts and zero SQS sends: receiver RUT, emitter RUT, wrong body, wrong check digit, malformed RUT, empty RUT. Mutation M10 shows a missing `RutReceptor` is refused by the code. |
| Retry limit | Spec "Retry limit exhausted": failure result published naming the last error | FAIL | Defect 1 below. |
| 66 | Every spec scenario mapped to a test, counts correct | PASS | Recount from the spec files: 47 requirements, 118 scenarios (invocation 6/13, certificate 8/19, signing 9/23, dispatch 12/36, TED 3/7, authentication 4/11, status query 5/9). The doc states 47 / 118 and its table matches. A script matched each `#### Scenario:` heading, with requirement and capability, against the doc rows: 118 headings, 0 missing, 0 duplicated. The three new or changed rows cite test names that exist. QA corrected one stale sentence in the "Upload answers that are not a judgement" row (it said STATUS 1, 3, 6 were untested). |
| 67 | Full suite green | PASS | Below. |
| 1 | Strict TypeScript | PASS | `npx tsc --noEmit` exit 0, no output. |
| Others | AC-1..AC-65 | PASS | Round-3 verdicts stand. The full suite that backs them passes, and none of the round-5 diffs touches their code (the diff is confined to the files listed under "Round-5 production diff reviewed"). |

### Defect 1: no `failed` result on the last delivery for token-refused and STATUS 9 answers

Spec (`dte-envelope-dispatch`, "Retry limit exhausted"): when the retry limit is reached, the message goes to the dead-letter queue and a failure result SHALL be published naming the last error.

Observed: on the last delivery (`ApproximateReceiveCount` = `MAX_RECEIVE_COUNT`), these three inputs reject with no SNS publish and no tag:

| Input | Branch in `dispatch-consumer.handler.ts` | Origin |
|---|---|---|
| Upload STATUS 9 | `uploadStarted && error instanceof SiiUnavailableError` | new in round 5 |
| Upload STATUS 5 | `error instanceof SiiTokenRejectedError` | new in round 5 (via N-2) |
| Upload HTTP 401 | `error instanceof SiiTokenRejectedError` | existing, not caught by earlier rounds |

Each branch calls `scheduleRetry` and rethrows before reaching the `receiveCount >= MAX_RECEIVE_COUNT` block that publishes `failed`. Token-less answers and generic transport errors do reach it (tested, passing). A persistent STATUS 9 (SII blocked) therefore ends in the dead-letter queue with the platform never told, and the claimed folio is stranded.

Pinned by `it.failing.each` in `tests/unit/qa/qa-round5.test.ts` (3 cases, suite stays green). It flips to a failure when the builder fixes it; then change `it.failing.each` to `it.each`. Suggested fix: in both branches, publish `failed` with `errorCode` when `receiveCount >= MAX_RECEIVE_COUNT` before rethrowing. No spec amendment is needed.

## Tests added

Commit `5ae1473`: `tests/unit/qa/qa-round5.test.ts` (54 tests, all passing; 3 are `it.failing`).

| Group | Proves |
|---|---|
| B-1 (24 tests) | The 9 pre-upload failures, three auth-service error types, folio not burned across redelivery, last delivery gives `failed`, upload-phase rejection table, republish after a recorded rejection, STATUS 5/9 leave no marker and the redelivery succeeds. |
| N-2 (17 tests) | The status table at service level, odd spellings and JSON, retryable flag, empty STATUS, unparseable body, only STATUS 0 plus trackid accepts. |
| N-5 (10 tests) | Four SII RUT spellings accepted; six wrong or malformed receivers refused with no S3 put and no SQS send. |
| Open defect (3 `it.failing`) | Defect 1. |

Also `docs/spec-scenario-coverage.md`: one row corrected.

## Mutations (production code changed, targeted suites run, `git checkout src` after each)

Targeted suites: `qa-round5`, `dispatch-consumer`, `router`, `sii-upload.service`, `sii-auth.service`, `boleta-shape`.

| Mutation | Result |
|---|---|
| M1 token step throws `SiiRejectedError` again | 2 fail, in `sii-auth.service.test.ts`. The consumer tests stay green, because the `uploadStarted` guard is a second layer. |
| M2 consumer drops `&& uploadStarted` on the rejection branch | 2 fail (the auth-throws-`SiiRejectedError` tests) |
| M3 `uploadStarted` initialised `true` | 3 fail |
| M4 STATUS 5 branch removed | 10 fail |
| M5 STATUS 9 branch removed | 7 fail |
| M6 STATUS 9 branch no longer clears the marker | 2 fail |
| M7 boleta order reverted to FchVenc before IndServicio | 1 fail |
| M8 receiver-copy check removed | 7 fail |
| M9 receiver RUT compared as raw strings | 3 fail (the spelling cases) |
| M10 missing `RutReceptor` tolerated | 1 fail |

All ten mutants were caught.

## Suite result

| Command | Result |
|---|---|
| `npx tsc --noEmit` | exit 0, no output |
| `npx jest` (builder HEAD `c7adef3`, before QA tests) | exit 0. 44 suites passed. Tests: 10 todo, 1018 passed, 1028 total. |
| `npx jest` (with QA tests, `5ae1473`) | exit 0. 45 suites passed. Tests: 10 todo, 1072 passed, 1082 total. |
| `npm run check:secrets` | passed, 106 tracked files |
| `npm run check:encoding` | passed |

Node here is v18.16.0 (runtime target is Node 22, U-8). Jest prints "A worker process has failed to exit gracefully" once; it did not fail any test.

## Pre-existing failures

None.

## Behaviour changes to existing tests

None by QA. The builder changed `sii-upload.service.test.ts` (the old "STATUS 5 is a rejection" case was replaced by the 5/9 classification and a 1, 2, 3, 6, 7, 8 table), `sii-auth.service.test.ts` (now expects `SII_UNAVAILABLE`) and `boleta-shape.test.ts` (new order). All three follow the spec amendments and the rework brief.

## Observations (not failing criteria)

- STATUS is trimmed but not otherwise normalised. A non-numeric or empty STATUS that arrives with a valid TRACKID is accepted, and `09` is treated as a generic rejection, not as STATUS 9. Not specified, and the table is UNVERIFIED (U-6).
- Builder-owned open decisions (retired-folio rule F-4.5, CAF expiry, security H-1 TED check at `signEnvelope`) are unchanged and were not retested.

## UNVERIFIED

None of these was run as passing. Each is an `it.todo` or is in `CLAUDE.md` section 11.

| Id | What | Missing input |
|---|---|---|
| U-1 | Byte parity with legacy output per type | Java output per type, certification emitter, certificate, CAF |
| U-2 | Golden-fixture assertions | Golden fixtures not captured |
| U-3 | Legacy 3DES parity | Java-produced vectors |
| U-4 | Seed to token round trip, including the DTE seed/token protocol (SOAP vs REST) | Certification certificate and SII network access |
| U-5 | Official XSD conformance, including the boleta IdDoc order (N-1) | Official SII XSDs |
| U-6 | Real upload, `TOKEN` cookie scoping, the upload STATUS table (5 and 9 meanings, N-2), 401/403 meaning | SII certification upload access |
| U-7 | Real status and registry response shapes | Certification access |
| U-8 | Deployment, private route, SQS redrive, S3 conditional write, SHA-1 on Node 22 | AWS account and stage |
| U-9 | SII acceptance per type | Certification access |
| U-10 | CAF authenticity and dates | Real CAF and SII CAF key |
| U-11 | Boleta schema element order | Official BOLETA XSD |

## Manual verification needed

1. After deploy (U-8): `signDocument` with `dispatch:false` for types 33, 34, 39, 41, 52, 56, 61 under Node 22 on arm64.
2. An unsigned request to the API route gets 403; one signed by an allowed principal succeeds.
3. Dispatch one folio, then the same again: expect `DUPLICATE_FOLIO`. Dispatch it in the other environment: expect a second claim.
4. Kill the consumer between upload and outcome write on a certification stage. The next delivery publishes `IN_DOUBT` and uploads nothing; resolve with `getEnvelopeStatus`.
5. With a real certification token, upload with a stale token and record whether the SII answers 401, 403 or STATUS 5, and whether it took the file (U-6). `clearAttempt` depends on it.
6. Run an upload against a stage where the SII is blocked (or force STATUS 9) until the retry limit: after the Defect 1 fix, a `failed` result must arrive.

## Round-5 production diff reviewed

`dispatch-consumer.handler.ts`, `document-builder.service.ts`, `envelope.service.ts`, `router.ts`, `sii-auth.service.ts`, `sii-upload.service.ts`, plus `CLAUDE.md` and the coverage doc. No other source file changed since `155a6e0`.

## History

| Round | Verdict | Notes |
|---|---|---|
| 1 | CHANGES | Nine defects D-1..D-9 (certificate loaded before validation, encoding guard evasion, `?` substitution, API Gateway base64, SNS-failure double upload, raw error as `glosa`, missing `api-spec.yml`, instance caches, no backoff). |
| 2 | PASS | All nine fixed. Residuals R-1 (write-ahead marker) and F-1 (result loss) opened. Reviewers then returned CHANGES and the job was escalated. |
| 3 | CHANGES | 997 passed, 95 QA attacks, mutations caught except two equivalent status-branch mutants. AC-66 failed (mapping 43/107 vs specs 44/112). O-1 (RUT `0-0`), O-2 (stale comment). |
| 4 | PASS | AC-66 complete (116/116), O-1 and O-2 fixed, 1002 passed. Reviewers then raised B-1 (token-less answer burned the folio), N-1, N-2, N-5. |
| 5 | CHANGES | B-1, N-1, N-2, N-5 verified and mutation-checked, 47/118 recount correct, 1072 passed. Defect 1: no `failed` result on the last delivery for STATUS 5, STATUS 9 and HTTP 401. |
