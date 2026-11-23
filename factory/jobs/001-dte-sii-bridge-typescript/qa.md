VERDICT: PASS

QA round 2 for job `001-dte-sii-bridge-typescript`. Worktree: `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript`, HEAD `e8f20e4` (10 commits). Everything below was run by QA in this pass; nothing is taken from the builder's summary.

## What this PASS means, and what it does not

It means: every acceptance criterion that can be checked without the SII is backed by a test that passes and that I showed can fail; the nine round-1 defects are fixed in code (not only in tests); the fixes did not open new holes that I could find, apart from the open items listed below. The full suite is green on Node 18.16 (shell default) and Node 22.22.3 (declared engine).

It does **not** mean the SII accepts these documents. Nothing in this job has talked to the SII, used a real CAF, a real certificate, or compared against the legacy Java output. Ten criteria stay UNVERIFIED (table below). The job is "implementation complete, SII-unverified". It must not be called SII-ready, and the per-type cutover is blocked on U-9.

Three things need a human decision or an edit before this is relied on. They are listed under "Open items" and none is a failing criterion.

## Round 1 findings and their disposition

| Id | Round-1 finding | Round-2 status | How I checked |
|---|---|---|---|
| D-1 | Certificate loaded before payload validation (missing `folio` cost S3 calls) | FIXED | Round-1 test passes (0 S3, Secrets, SQS, fetch calls). The new D-3 matrix also asserts zero S3/Secrets/fetch calls for 60 rejected payloads. |
| D-2 | Static encoding guard evadable with `Buffer.from(x.toString('latin1'), 'utf8')` | FIXED for the single-line form; see O-2 for what still evades | Mutation M1b below: guard now red. |
| D-3 | `?` silently substituted for characters outside ISO-8859-1 | FIXED at the signing boundary; one adjacent path open (O-3, low) | 60-case matrix plus unwalked-field cases, see "D-3". |
| D-4 | API Gateway base64 body decoded as latin1 | FIXED | Round-1 test passes (UTF-8 base64 body and plain body both match the direct invoke). |
| D-5 | SNS failure after a successful upload caused a second upload | FIXED, with a residual (R-1) and a lost-notification consequence (F-1) | 11 tests plus 5 mutations, see "D-5". |
| D-6 | Raw error message published as `glosa` | FIXED; `errorCode` is a spec-surface addition (E-1) | Test plus mutation, see "D-6". |
| D-7 | `docs/api-spec.yml` missing | FIXED | File exists (692 lines); `contract-docs.test.ts` parses it and checks operations, error codes, certificate forms, queue key set, notification keys. |
| D-8 | Caches per instance, never hit across invocations | FIXED | Round-1 tests pass; mutations below. |
| D-9 | No exponential backoff | FIXED | 7 schedule cases plus degradation tests plus 2 mutations. |
| Doc | Coverage doc said 41 requirements / 102 scenarios | FIXED | I counted the spec files: 42 requirements, 103 scenarios. `docs/spec-scenario-coverage.md` line 7 now says the same. |
| Vacuous test | `dispatch-consumer.test.ts` "retains no trackId" installed the fs spy and restored it before the flow | FIXED | Mutation M7: that test now goes red on its own (builder's file alone: `Tests: 1 failed, 1 todo, 22 passed`). |
| U-8/U-9 | No `it.todo` | FIXED | `contract-docs.test.ts:75,79`. 10 todos now, see "UNVERIFIED contract". |

## Orchestrator decision 1: the D-8 certificate test fix

**Confirmed: the test was wrong, the code is right.** Evidence:

- With the `clearCertificateCache()` line neutralised (`void clearCertificateCache;`), the whole file gives `Tests: 1 failed, 50 passed, 51 total` with `Expected length: 1 / Received length: 0` on the D-8 certificate test.
- With the same neutralised line, `-t "downloads the certificate once"` alone gives `Tests: 50 skipped, 1 passed, 51 total`.
- So the result depends on which tests ran first, and the "0 downloads" is the module-scope cache doing what D-8 asked (an earlier test had warmed it).
- The strong form is still capable of failing: with the cache reverted to an instance field (`new Map()` in the class), that test goes red together with three others (mutation D8-instance-cache). So clearing the cache did not make it vacuous.
- I also ran the whole suite twice with `--randomize` (seeds 11 and 4242): no order-dependent failure anywhere. The only red test was my own then-open D-10 probe, since converted to `it.failing`.

One residual worth knowing: because the cache is now module state, any future test that relies on a cold certificate download must call `clearCertificateCache()`. The suite has no other such test today.

## Orchestrator decision 2: the QA attack suite is committed

Fine. `tests/unit/qa/qa-contract.test.ts` (51 tests) passes. I added a second file, `tests/unit/qa/qa-round2.test.ts`, uncommitted, for you to commit.

## Criteria

PASS = I ran something that proves it and showed it can fail. UNVERIFIED = needs external input and is an `it.todo` naming the missing input. N/A = owned by the orchestrator. Round-1 evidence for criteria not touched by the fixes still stands (same code, same tests, suite green); only the criteria the fixes touched are re-argued here.

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1-9 | Layout, commit scope, no DB/VPC, no `fs` writes, envelope, router/transports, CORS, nine operations, correlationId | PASS | Round-1 evidence unchanged; re-run green. Transport parity (AC-6) re-checked after the D-4 fix. |
| 10 | Missing field -> `VALIDATION_ERROR`, zero S3/SQS/SII calls | PASS (was FAIL, D-1) | QA D-1 test green. |
| 11-30 | Environment/ambiguity rules, no persisted trackId, claim-check, IAM, redaction, certificate forms | PASS | Round-1 evidence plus the redaction regression sweep below. |
| 29, 54 | Per-container certificate and token caches | PASS (was FAIL, D-8) | Cache is module scope, `src/services/certificate.service.ts` and `src/utils/container-state.ts`. Mutation: instance cache -> 4 tests red. |
| 31 | Values match the payload exactly | PASS (was FAIL, D-3) | See "D-3". |
| 32-36, 38-40 | Totals, TED, signature profile, ISO-8859-1 pipeline, three verifications, clock | PASS | Round-1 oracles (xmllint, OpenSSL) not re-run: the encoding path changed only by adding a refusal in front of `iconv.encode`, and all signing tests, including the byte-level ones, are green on both Node versions. |
| 37 | Single encoding module, guard, mutation test goes red | PASS | M1/M1b/M2: behavioural tests red every time. Static guard: red on M1b, green on M1 and M2 (O-2). |
| 41, 42 | XSD vendoring or fail-closed, `validateDocument` | PASS (second branch) / UNVERIFIED (U-5) | Unchanged. |
| 43-47 | Envelope, claim, `DUPLICATE_FOLIO`, FIFO ids, queue key set | PASS | Round-1 tests green. Queue-message key set: `contract-docs.test.ts` "closed queue-message key set" (`additionalProperties: false`, seven required keys). The D-6 change did not touch the queue message. |
| 48 | Multipart upload, `TOKEN` cookie, no trackid = rejection | PASS vs mocks / UNVERIFIED (U-6) | Unchanged. |
| 49 | Transport failure retried with exponential backoff to a limit then DLQ; rejection once; no resubmission beyond these rules | PASS (was FAIL, D-5, D-9) | See "D-5" and "D-9". |
| 50 | One notification per outcome, absent fields omitted, callback failure does not suppress | PASS, with F-1 | Notification now also carries optional `errorCode` (E-1). |
| 51, 52 | Archived bytes, claim then enqueue failure | PASS | Round-1 tests green. |
| 53, 57, 58, 61 | SII round trip, status shapes, TED golden | PASS vs mocks / UNVERIFIED (U-4, U-7, U-2) | Unchanged. |
| 62, 63 | PDF417 parameters, round trip | PASS | Unchanged; see O-3 for the adjacent gap. |
| 66 | Scenario mapping and coverage | PASS (was FAIL, doc) | 42/103 confirmed. Coverage: all files 95.74% statements, 83.92% branches, 95.96% lines; the 80/80 threshold in `jest.config.js` passed. |
| 67 | Full suite zero failures, clean post-test state | PASS | `npm run ci` green on Node 18.16 and 22.22.3; `git status` clean. |
| 69 | `CLAUDE.md` and `docs/api-spec.yml` | PASS (was FAIL, D-7) | Both exist; `errorCode` declared in both (E-1). |
| 68, 72 | Step-12 report; cutover/rollback | N/A / PASS | Unchanged. |

## D-3: attack results

Rejection is at the right boundary. `validateSignDocumentPayload` walks every text field and rejects **before** the certificate is loaded (zero S3, Secrets Manager and fetch calls asserted). Behind it, `encodeIso88591` itself now throws, so a path that skips the walk cannot reach the signer with a `?`.

Matrix: 12 fields x 5 characters = 60 cases, through the router `signDocument`. Fields: `emisor.razonSocial`, `emisor.giro`, `emisor.direccion`, `emisor.nombreFantasia`, `receptor.direccion`, `receptor.razonSocial`, `receptor.contacto`, `detalles[1].nombre`, `detalles[0].descripcion`, `referencias[0].razon`, `referencias[0].folio`, `pagos[0].glosa`. Characters: euro sign (U+20AC), curly apostrophe (U+2019), CJK (U+65E5), emoji (U+1F600), en dash (U+2013). Every case: `code: VALIDATION_ERROR`, the JSON envelope contains the field path, the character and its code point. All 60 pass.

Verified that the guard does not over-reject: the accented fixture (`Ñuñoa`, `30°`) still signs, and the bytes `F1` and `B0` are present. A literal `?` the caller sent (`¿Pan?`) is preserved.

Fields the walk does not list (`referencias[0].fecha`, `pagos[0].fechaVencimiento`, `resolucion.fechaResolucion`, `detalles[0].unidad`, `detalles[0].codigo.valor`, `emisor.email`, `emisor.codigoSucursalSii`, `textoLibre`, an unknown extra field): none of them can be signed with a substituted character; each is either rejected or never reaches the output. Proof that the backstop is what protects the date fields: with the backstop mutated out, `referencias[0].fecha` and `pagos[0].fechaVencimiento` go red (they would sign with `?`). With the backstop in place they are rejected as `VALIDATION_ERROR`, but the message does not name the field (it says "The value to encode contains the character ..."). Low; the caller still learns the character.

Mutations: removing the validation walk -> red (field-naming tests); reverting the backstop -> 8 red.

## D-5: attack results

Setup: stateful S3 fake whose tags persist across "containers"; each "container" is a distinct injected transport, which is the key of the warm per-container record.

| Scenario | Result |
|---|---|
| Accepted path | tag written before the publish (`['tag','publish']`) |
| Business rejection path | tag written before the publish with value `rejected` (`['tag','publish']`) |
| Tag and every other S3 write | never contain the trackId |
| Publish fails after upload; message redelivered twice on the same container | handler resolves (no rethrow); 1 upload; republished with the trackId from the warm record |
| Publish fails after upload; redeliveries on two different cold containers | 1 upload in total; both redeliveries consumed with **no publish at all**; the trackId was never delivered (F-1) |
| Tag write fails alone; same-container redelivery | 1 upload (warm record covers it) |
| Tag read (`GetObjectTagging`) denied | upload proceeds (does not wedge the queue) |
| Transport failure before the upload completes | rethrown, no tag, retried; 2 uploads over 2 deliveries (correct: the first never reached the SII) |
| Rejected document redelivered, same and other container | 1 upload in total |
| **Tag write fails and publish fails and the redelivery lands on a cold container** | **second upload** (R-1) |

Judgement of the builder's stated design (publish failure after a successful upload is logged and consumed; a cross-container redelivery that finds only the tag consumes without republishing):

- It is sound for its purpose. The folio never reaches the SII twice in any single-fault scenario, which is the property the design exists for. IAM for the tag calls is present (`s3:PutObjectTagging`, `s3:GetObjectTagging`), `batchSize: 1`, so a failure cannot replay records that already succeeded.
- It is **not** loss-free, and the loss matters to the platform. See F-1.
- R-1 needs two independent faults plus a container change, and the builder's own comments describe the dependency on the tag. I recorded it as an `it.failing` test, which expresses the desired outcome and goes red if the residual is ever closed.
- A crash or timeout between a successful upload and the tag write is a third way to the same double submission; there is no atomic step that closes it. It is inherent and not testable here.

Mutations (all reverted): removing the tag write -> red; removing the tag check -> red; removing the warm record -> red; rethrowing on publication failure -> red; not tagging a rejection -> red.

## D-6, E-1: the `errorCode` addition

- Final-attempt failure through the consumer: SNS message and callback body are identical, `{outcome:'failed', errorCode:'INTERNAL_ERROR'}`, no `glosa`, sentinel password absent, callback query token absent from every log line. Mutation (raw message in `glosa`) -> 3 tests red.
- `errorCode` is declared in `docs/api-spec.yml` (schema property at line 651, freeze summary at line 689) and in `CLAUDE.md` (lines 158 and 162). `contract-docs.test.ts` asserts the exact notification key set.
- The closed **queue-message** key set still holds: `additionalProperties: false`, seven required keys, asserted by `contract-docs.test.ts`; the consumer change did not touch the message.
- **However**: `errorCode` is not in the frozen field list of the spec. `spec.md` line 176 lists `correlationId, rutEmisor, tipoDTE, folio, outcome, trackId?, estado?, glosa?`, and AC-69 freezes "the result-notification fields". The addition is optional and additive, no platform code consumes the notification yet, and it is documented. But `spec.md` itself still reads the old way. See E-1 under "Open items".

## D-8: attack results

- Wrong password for an already-cached certificate is refused; the failed attempt does not poison the cache; the right password afterwards is served from the cache (2 downloads over 3 calls, as expected).
- A password rotated in Secrets Manager is keyed apart (the `secretArn` form refuses the new wrong value).
- The response contains neither the wrong password nor the right one.
- Digest cannot leak: a hit and a miss are both logged; no log line contains the SHA-256 hex, its first 16 characters, the password, or the wrong password. The log line carries `etag`, `cacheHit` and `cacheSize` only. This test is capable of failing: with `password` allowlisted and logged it goes red (see the leak sweep).
- Mutation: digest replaced with a constant (`update('')`) -> 5 red, including the wrong-password refusal.
- One design point, not a defect: the password is now resolved on every call (a Secrets Manager read per invocation for the `secretArn` form) before the cache is consulted. That is the price of refusing a wrong password and is acceptable.

## D-9: attack results

- Schedule through the consumer with a receipt handle: receive 1..6 and 20 -> `VisibilityTimeout` 30, 60, 120, 240, 480, 900, 900. Note the schedule is 30/60/120/240/480 within the five allowed attempts; the 900 s cap is reached from the sixth receive and is not reachable with `maxReceiveCount: 5`. The builder's description ("30/60/120/240s, capped at 900s") is accurate for the code, but the 480 s step at receive 5 is also real.
- The visibility call failing (`ReceiptHandleIsInvalid`) does not replace the original error.
- Missing receipt handle, missing queue client and missing queue URL each degrade with a warning (`the retry backoff could not be applied`) and the original error still propagates; no `ChangeMessageVisibility` is sent.
- A business rejection sets no backoff and is not rethrown.
- Mutations: backoff never called -> 7 red; backoff failure masking the original error -> 1 red.
- `serverless.yml` carries `sqs:ChangeMessageVisibility` and the queue default `VisibilityTimeout: 300` is documented as a starting point.

## Regression sweep (round-1 mutations plus new ones)

Each mutation was applied to a source file from a byte copy and restored from that copy. After every run `git diff --stat` printed nothing and `git status --short` showed only the new untracked test file. Final state: all mutations reverted.

| Mutation | `check:encoding` | Jest |
|---|---|---|
| M1: UTF-8 round trip, multi-line, `'utf8'` on its own line (visible variant, document path) | green (O-2) | RED: 7 suites, 33 tests |
| M1b: `Buffer.from(b.toString('latin1'), 'utf8')` on one line | RED (`Buffer.from(...)`, line 123) | RED: 8 suites, 34 tests |
| M2: `['ut','f8'].join('')` (evasive variant) | green (cannot be caught statically) | RED: 7 suites, 32 tests |
| Planted leak: `password` allowlisted | n/a | RED: 3 suites, 4 tests |
| Planted leak: `password` allowlisted and logged from the invocation log | n/a | RED: 4 suites, 10 tests (6 from the QA file, 3 builder's, 1 round-2) |
| Same log line without allowlisting | n/a | green, correctly: the allowlist drops the key, nothing leaks |
| `vpc:` in `serverless.yml` | n/a | RED: 3 tests |
| `mysql2` in `package.json` | n/a | RED: 2 tests |
| `appendFileSync` in `dispatch.service.ts` | n/a | RED: 2 tests |
| `writeFileSync` of the trackId in `sii-upload.service.ts` | n/a | RED: 4 tests; the builder's fixed test is red on its own |
| D-3: validation walk removed / backstop reverted | n/a | RED / RED (8) |
| D-5 x5, D-6, D-8 x3, D-9 x2 | n/a | RED each, details above |

Four of my first attempts did not compile (unused import, `event` out of scope, unreachable code) and so showed "suite failed to run" instead of a real red. I discarded those and re-ran valid mutations; only the valid ones are counted above.

## Vacuity sweep

Scanned every test body changed or added since `a973bc2` (`dispatch-consumer`, `router`, `contract-docs`, `qa-contract`, `qa-round2`, `certificate.service`, `document-validation`, `sign-document.service`, `encoding`): no `it` body without an expectation, and none whose only assertions are `toBeDefined`/`toBeTruthy`/`not.toBeNull`. `router.test.ts` now compares the error-code set instead of asserting only a length. The previously vacuous fs-spy test is live (mutation M7). Every mutation table row above shows the tests that guard each fix are capable of failing.

Two `it.failing` tests of mine are intentional and annotated (see O-3 and R-1); they pass while the gap exists and fail when it closes. They are not hiding a failure behind a green run: both gaps are listed in this report.

## UNVERIFIED contract

Ten `it.todo` entries, each with `UNVERIFIED (U-n)` and a reason naming the missing input; all appear in the Jest summary (`10 todo`). None has a body that could pass.

| Id | File | Missing input |
|---|---|---|
| U-1 | `sign-document.service.test.ts:225` | no golden fixture, no certification access |
| U-2 | `ted.service.test.ts:86`, `ted-barcode.service.test.ts:40` | no golden fixture captured |
| U-3 | `certificate-password.test.ts:102` | no Java-produced 3DES vector |
| U-4 | `sii-auth.service.test.ts:212` | no certification certificate, no network access to the SII |
| U-5 | `schema-validation.test.ts:64` | official XSDs not obtainable, no arm64 Lambda runtime |
| U-6 | `dispatch-consumer.test.ts:445` | no certification upload access |
| U-7 | `status-query.service.test.ts:206` | no certification access, no submitted document |
| U-8 | `contract-docs.test.ts:75` | no AWS account, no deployed stage |
| U-9 | `contract-docs.test.ts:79` | no certification access; blocks every per-type cutover |

No criterion is reported as passing on a test that asserts nothing. Where a synthetic check sits next to an UNVERIFIED item, the test name says "algorithm-derived" or "synthetic" and does not claim parity.

## Open items (none is a failing criterion)

**F-1 (Medium, needs a human decision, and a sentence in `CLAUDE.md` is inaccurate).** When the SNS publication fails after a successful upload, the notification is lost, and the bridge persists nothing (AC-13), so the **trackId is unrecoverable**. `CLAUDE.md` line 180 says "the platform reconciles that folio with `getEnvelopeStatus`", but `getEnvelopeStatus` requires the trackId (`status-query.service.ts:157` throws without it). What remains is `getDocumentRegistryInfo`, which works by folio but covers DTE types only (not boletas) and returns the reception date, not the trackId or the SII state. A rejected document loses its `glosa` the same way. A platform retry of `dispatchEnvelope` with the same `correlationId` is answered as a resumption, re-enqueued, and then consumed by the tag with no notification, so retrying does not recover it either. The folio is also permanently consumed for any other `correlationId` (`DUPLICATE_FOLIO`). Options: (a) accept the loss and correct the sentence; (b) on the tag-found path, publish the outcome the tag records (without trackId), so at least the outcome reaches the platform; (c) rethrow on publication failure, which the new guards now make safe on a warm container; (d) store the trackId in the tag, which conflicts with AC-13 and is the spec owner's call. I did not pick one.

**E-1 (Low, needs sign-off).** `errorCode` is an addition to a surface the spec calls frozen. It is declared in `docs/api-spec.yml` and `CLAUDE.md`, but `spec.md` line 176 and AC-69 still list the old fields. Either update the spec or record the deviation as accepted.

**R-1 (Low).** Double submission needs: tag write fails, publication fails, redelivery lands on a cold container. Recorded as `it.failing`.

**O-2 (Low).** The static encoding guard is line-based and literal-based. It does not catch a `'utf8'` literal on a different line from `Buffer.from(`, a computed encoding name, or a variable holding the label. The behavioural tests catch all three mutations; the guard is the weaker layer by design.

**O-3 (Low, D-10).** `generateTedBarcode` hands the caller's TED straight to `bwip-js`, bypassing the new ISO-8859-1 refusal. A TED containing `€` returns a barcode instead of `VALIDATION_ERROR`; `bwip-js` encodes characters above U+00FF in a different mode, so the barcode is not an ISO-8859-1 octet stream. A TED produced by `signDocument` can never contain such a character, so this needs a caller-fabricated TED, and AC-63 ("payload equal to the TED supplied") holds as written, so it is not a spec failure. Recorded as `it.failing` in `qa-round2.test.ts`.

**O-4 (observation).** The D-3 walk does not list the date fields; the backstop covers them but without naming the field.

Round-1 observations still apply and were not re-examined: per-figure totals tolerance, ledger key built from the caller's strings, the R-8 retry after the FIFO window, `validateDocument` in `xsd` mode returning `INTERNAL_ERROR`, the Secrets Manager prefix resource.

## Tests added

`tests/unit/qa/qa-round2.test.ts` (new, uncommitted, 97 tests including the two `it.failing`). Matches repo conventions: Jest, `aws-sdk-client-mock`, existing helpers, no new dependency or directory.

- D-3: 60-case field x character matrix, over-rejection guard, literal `?` preserved, nine unwalked-field cases, one `it.failing` for the barcode path.
- D-5: eleven scenarios across warm and cold containers, tagging failures, rejection, transport failure; one `it.failing` for R-1.
- D-6: final-attempt notification and callback, plus docs declare `errorCode`.
- D-8: wrong password, rotation, digest and password absent from logs.
- D-9: schedule at seven receive counts, failure of the visibility call, three degradation paths, no backoff on rejection.

Previously committed: `tests/unit/qa/qa-contract.test.ts` (51 tests, e8f20e4).

## Suite result

Command: `npm run ci` (typecheck, `check:encoding`, `check:secrets`, `jest`) in the worktree.

Node 22.22.3:
```
Credential scan passed over 87 tracked files.
Test Suites: 30 passed, 30 total
Tests:       10 todo, 564 passed, 574 total
```
Node 18.16.0 (shell default), same command:
```
Encoding pipeline check passed: no UTF-8 hop in src/.
Credential scan passed over 87 tracked files.
Test Suites: 30 passed, 30 total
Tests:       10 todo, 564 passed, 574 total
```
`npx jest --coverage`: `All files | 95.74 | 83.92 | 96.03 | 95.96`; thresholds met. `npx jest --randomize` with seeds 11 and 4242: no order dependence.

The orchestrator's pre-pass count was 29 suites, 467 passed, 10 todo. My file adds one suite and 97 tests (467 + 97 = 564).

## Pre-existing failures

None.

## Behaviour changes to existing tests

None by QA. No existing test was modified, skipped or deleted. (The orchestrator's `clearCertificateCache()` line is in my own file, covered above.)

## Manual verification needed

Unchanged from round 1; none of it is possible without access that does not exist yet. In order: U-4 first (a real `getToken` against certification), then U-1/U-2 (golden documents per type from the legacy Java code, reviewed for real RUTs before committing), U-3 (one Java 3DES vector), U-5 (official XSDs and the arm64 validator choice), U-6/U-7 (one certification submission, real multipart and cookie scoping, real status shapes), U-8 (deploy a stage, SHA-1 smoke sign under Node 22 / OpenSSL 3, private route without a key, FIFO collapse of a resumed retry, bundle free of `file:`), U-9 (one accepted trackId and glosa per type; blocks every per-type cutover).

Two additions from this round. After deployment, check in CloudWatch that the consumer log never shows `the retry backoff could not be applied` (that line means the IAM grant or the queue URL is wrong and the backoff silently fell back to the flat 300 s). And force an SNS publication failure in the stage to see F-1 for real before choosing an option.
