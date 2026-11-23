# Spec: 001-dte-sii-bridge-typescript

Job: `001-dte-sii-bridge-typescript` | OpenSpec change: `openspec/changes/dte-sii-bridge-typescript` | `targetRepos: [dte-sii-bridge]`

Precedence when sources disagree: this file, then `design.md` (D3, D7, D10 updated), then the capability specs, then `architecture.md`. The three decisions listed under "Decisions already made" supersede anything older, including the architect's Risks 6 and 7.

Notation: `[cap:Requirement/Scenario]` refers to `openspec/changes/dte-sii-bridge-typescript/specs/<cap>/spec.md`. Capability slugs: `inv` = dte-bridge-invocation, `cert` = dte-certificate-handling, `sign` = dte-document-signing, `disp` = dte-envelope-dispatch, `ted` = dte-ted-barcode, `auth` = sii-authentication, `stat` = sii-status-query.

## 1. Summary

Build `dte-sii-bridge`, a greenfield, stateless TypeScript serverless service (Node.js 22, arm64, Serverless Framework, esbuild) that replaces the signing and transport core of the two legacy Java DTE repos. Given a self-contained payload it builds Chilean electronic tax documents (types 39, 41, 33, 34, 52, 56, 61), stamps them with the CAF (TED/FRMT), signs them with the SII-mandated XMLDSig profile, wraps them in `EnvioDTE`/`EnvioBOLETA`, enqueues them on a FIFO queue for asynchronous submission to the SII, and publishes the outcome to SNS. It also offers token acquisition, envelope status and registro/reclamo queries, TED extraction and PDF417 generation, and a schema-validation operation. It holds no business state, opens no database connection and has no VPC. The platform keeps ownership of folios, CAFs, document state, trackIds and reconciliation. SII acceptance is byte-exact, so the dominant risks are the ISO-8859-1 byte pipeline, the fixed SHA-1 profile and secret leakage. Parts of the work cannot be proven without external SII access, and those parts must be reported as explicitly UNVERIFIED (section 2.9).

### Decisions already made (binding, closed)

1. **Queue consumer credentials: Secrets Manager.** The certificate password may arrive as plain text (`certificate.password`), legacy 3DES (`certificate.encryptedPassword` + `certificate.encryptionSeed`) or `certificate.secretArn`. Any operation that enqueues (`dispatchEnvelope`, or `signDocument` with `dispatch: true`) requires the `secretArn` form. Synchronous operations accept any one of the three. More than one form present is `VALIDATION_ERROR`. Queue messages carry only: archive reference, certificate location (`bucket`,`key`), secret reference, `environment`, `correlationId`, folio identity (`rutEmisor`,`tipoDTE`,`folio`). They never carry a password, seed, private key, CAF or document body. (Closes architect Risk 6.)
2. **`DUPLICATE_FOLIO` comes from a conditional S3 write** on the deterministic archive key (fails if the key exists; `If-None-Match: *`). It does not come from FIFO deduplication, which accepts duplicates silently. FIFO dedup (`MessageDeduplicationId = sha256(rutEmisor|tipoDTE|folio)`, `MessageGroupId = rutEmisor`) stays as a second, in-window layer. (Closes Risk 7.)
3. **Totals tolerance is 1 Chilean peso per document.** Difference of exactly 1 is accepted, anything greater is rejected. (D10.)

Items already fixed in `tasks.md` and not open: report paths under `openspec/changes/dte-sii-bridge-typescript/reports/` (note 1); factory branch `factory/<job-id>` in the worktree, no second branch (note 2); `.jrxml` field list committed as a fixture (note 8); SII XSDs vendored (note 9); `factory/config.yaml` already registered (note 11).

## 2. Acceptance Criteria

Every criterion is binary. The builder is measured against them; QA verifies each empirically (running the test, inspecting the artifact, or grepping). A criterion tagged **[UNVERIFIED-capable]** needs external SII access, a real certificate, a real CAF, AWS deployment or the legacy Java output, and follows the contract in 2.9. All other criteria MUST be verified with synthetic fixtures and reported as PASS or FAIL.

### 2.1 Service scaffold and platform-wide rules (tasks 0, 1; `inv`, `cert`)

- AC-1. [inv:Stateless invocation contract] The repo has `src/handlers/`, `src/services/`, `src/utils/`, `src/models/`, `tests/unit/`; `tsconfig.json` has `strict: true`; `package.json` declares `engines.node` for Node 22; `serverless.yml` sets `arch: arm64` and Node 22 runtime.
- AC-2. The work is committed on the factory job branch in the job worktree only. No `feature/dte-sii-bridge-typescript-backend` branch exists.
- AC-3. [inv:No database connection exists] A test fails if `package.json` (dependencies or devDependencies used at runtime) lists any database client (`mysql`, `mysql2`, `pg`, `sequelize`, `typeorm`, `knex`, `mongodb`, `mongoose`, `prisma`, `@aws-sdk/client-dynamodb`, `@aws-sdk/lib-dynamodb`, `@aws-sdk/client-rds*`), if `serverless.yml` contains a `vpc:` key or any `VpcConfig`, or if it declares database credentials or environment variables for them. The bridge repo contains no import of the CC Suite `layers/*` database layers.
- AC-4. [cert:Cache is memory only] A test spies on `fs` write APIs (`writeFile*`, `createWriteStream`, `appendFile*`, `mkdir*`, `open` with write flags) across a full sign and a full cert-load flow and asserts zero calls, including to `/tmp`.
- AC-5. [inv:Response envelope] Success is `{ "data": ..., "message": ... }`; failure is `{ "message": ..., "code": ... }`. The code set is exactly `VALIDATION_ERROR`, `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `SII_REJECTED`, `SII_UNAVAILABLE`, `DUPLICATE_FOLIO`, `INTERNAL_ERROR`, `UNKNOWN_OPERATION`. Each has an error class and a test mapping a thrown error to its envelope. An unexpected throw becomes `INTERNAL_ERROR` with no stack trace and no payload content in the message.
- AC-6. [inv:Access control, architecture "one envelope across two transports"] One router and two thin adapters (direct Lambda invoke, API Gateway proxy) produce the same body. A test feeds the same input through both adapters and asserts identical `data`/`message`/`code`. The API route is private and requires an API key (asserted on the resolved serverless config). No function is exposed publicly without a key or IAM.
- AC-7. [inv:Production CORS] The response helper is written locally and is NOT copied from `docs/backend-standards.md`. It has no `'*'` fallback anywhere in `src/`. A test asserts that the production stage config has a non-`*` `CORS_ORIGIN`, and that production startup or the deploy-config validation fails when `CORS_ORIGIN` is unset. A grep for `'*'` or `"*"` as an `Access-Control-Allow-Origin` value in `src/` returns nothing.
- AC-8. [inv:Operation catalogue] The router exposes exactly 9 operations: `signDocument`, `signEnvelope`, `dispatchEnvelope`, `getToken`, `getEnvelopeStatus`, `getDocumentRegistryInfo`, `extractTed`, `generateTedBarcode`, `validateDocument`. Any other name (including `encriptar`, `desencriptar`, `getSemilla`, any PDF operation such as `generatePdf`) returns `UNKNOWN_OPERATION` with no side effect (no S3 call, no SQS call, no SII call; asserted with mocks). `serverless.yml` lists no function matching those retired names.
- AC-9. [inv:Correlation and traceability] A supplied `correlationId` is echoed in the response and appears in every log line, queue message and result notification for that invocation. When absent, one is generated once, used consistently and returned.
- AC-10. [inv:Required field missing, Folio omitted] A missing mandatory field returns `VALIDATION_ERROR` naming every missing field in one response, and the SII, S3 and SQS mocks record zero calls. A missing `folio` is rejected without deriving, reserving or defaulting a folio.
- AC-11. [sii-authentication:Environment omitted; architecture note 6] `environment` has no default. Absent or any value other than `certification`/`production` returns `VALIDATION_ERROR` for every operation that contacts the SII or builds a queue message. There is no code path reading it from the stage, an env var or a database property.
- AC-12. [architecture note 6] The following are all `VALIDATION_ERROR`, each with its own test: `folio` absent; `environment` absent; more than one certificate password form present (plain+legacy, plain+secretArn, legacy+secretArn, all three); `encryptedPassword` without `encryptionSeed` or the reverse. Caller-supplied barcode parameters are ignored (AC-62). No request field named like an algorithm (`digestMethod`, `signatureMethod`, `canonicalization`, `algorithm`, or similar) is read anywhere.
- AC-13. [inv:Caller obligations] The bridge never persists a trackId: after a completed dispatch flow the trackId appears only in the result notification and logs the notification, and tests assert no S3 put, no file write and no queue message other than the ones specified contain it. No operation increments or allocates a folio.
- AC-14. [inv:Stateless; architecture note 5] The statelessness tests of AC-3, AC-4 and AC-13 each exist as a named test (not a comment) and fail when the invariant is broken (QA verifies by mutation: add a `vpc:` key, add a DB client dependency, add an `fs.writeFileSync`).
- AC-15. [task 1.7] CI contains a check that fails when any `config.*.json` (or `.env*`) containing credential-shaped values is tracked. `.gitignore` already ignores them and is not weakened.
- AC-16. [architecture "Response-size cap", risk 8; D9] Inline response bodies above a configured threshold are replaced by `signedDocumentS3Ref`; the inline path is used below it. The threshold is measured on the serialized response including the base64 PDF417 PNG and the print field set, and is configured at or below 4 MB, so a synchronous invoke (6 MB cap) cannot fail. Tests cover both sides of the threshold. `documentS3Ref` is accepted in place of an inline document body for input, and a test covers that path.
- AC-17. [D11] IAM in `serverless.yml` is scoped to the certificate bucket, the archive bucket, the queue, the topic and the named secrets. No `Resource: '*'` for S3, SQS, SNS or Secrets Manager. No secret values appear in stage config.

### 2.2 Secret redaction (cross-cutting; `cert:Certificate secrets are never disclosed`)

- AC-18. Redaction is an allowlist in the logger module. Every emitter path goes through it: logger, error builder, SQS publisher, SNS publisher, callback publisher, and the top-level handler error path.
- AC-19. One test per emitter path feeds a payload whose `certificate.password`, `certificate.encryptionSeed`, `certificate.encryptedPassword`, private key material, keystore bytes (base64), `caf` (including its `RSASK`) and signed document body are distinct sentinel strings, then asserts no sentinel appears in any log line, thrown error message, response, SQS message body, SNS message, callback body or caught-error serialisation.
- AC-20. [cert:Invocation event is logged] The invocation log line contains operation name, `correlationId`, emitter RUT, document type and folio and none of the sentinels. The raw event is never logged at handler entry. No code path calls `JSON.stringify` on the payload for an error message.
- AC-21. [cert:Certificate failure is reported] Each certificate failure (missing object, wrong password, expired, no RUT, unreadable secret) has a returned and logged message free of password and key material.
- AC-22. The secret reference ARN may be named in an error (`cert:Secret cannot be read`) but the secret's value never is.

### 2.3 Certificate handling (group 3; `cert`)

- AC-23. [cert:Certificate loaded by S3 reference] Given a self-generated PKCS#12 test fixture in S3 (mocked), the certificate and private key are extracted from the first alias. A missing object yields `CERTIFICATE_ERROR` ("could not be retrieved"); a wrong password yields `CERTIFICATE_ERROR` with exactly one open attempt (no retry with another value).
- AC-24. [cert:Certificate password accepted] Plain: used directly (any other form alongside it is AC-12). Legacy: 3DES/ECB/PKCS#5, key = first 24 bytes of MD5(seed), Base64 input, decrypts to the plain text for an algorithm-derived vector. **That vector must be labelled in the test as algorithm-derived**. Parity with Java-produced vectors is UNVERIFIED (2.9, U-3).
- AC-25. [cert:Secret-reference password form] With `secretArn`, the password is read from Secrets Manager (mocked) and is not required in the payload. Unreadable/nonexistent secret returns `CERTIFICATE_ERROR` naming the reference only.
- AC-26. [cert:Dispatch without a secret reference] `dispatchEnvelope`, and `signDocument` with `dispatch: true`, called with a plain or legacy password and no `secretArn` return `VALIDATION_ERROR` stating that dispatch requires a secret reference. Nothing is archived or enqueued in that case. A positive test shows the same calls succeed with `secretArn`. Synchronous operations (`signDocument` without dispatch, `signEnvelope`, `getToken`, status queries, `validateDocument`) accept any single form.
- AC-27. [cert:Certificate expiry] A certificate with `notAfter` in the past returns `CERTIFICATE_ERROR` naming the expiry date and nothing is signed; one not yet valid is rejected likewise; one expiring within 30 days emits a warning log entry and the operation proceeds. The checks use the injected clock.
- AC-28. [cert:Emitter RUT] The signer RUT is derived from the certificate subject serial number attribute. When absent, `CERTIFICATE_ERROR` and the emitter RUT is not substituted.
- AC-29. [cert:Per-container certificate cache] Same S3 object and same ETag: one S3 download across two invocations. Changed ETag: re-download and re-parse. The cache is bounded (a test inserts more than the bound and asserts eviction). Nothing is written to disk (AC-4).

### 2.4 Document signing (group 4; `sign`)

- AC-30. [sign:Supported document types] Types 39 and 41 build against the boleta schema; 33, 34, 52, 56, 61 against the DTE schema; any other type is `VALIDATION_ERROR` naming the type. A type 52 without the required transfer indicators is `VALIDATION_ERROR` before signing.
- AC-31. [sign:Document built from the payload] The signed output's values match the payload exactly for `IdDoc`, `Emisor`, `Receptor`, `Totales`, line items, references and payments. A boleta `ID` attribute is `N<folio>T<tipo>`. No tax rate, no database property and no derived net/IVA arithmetic exists in `src/`.
- AC-32. [sign:Monetary amounts; D10] Declared totals equal to the line-item figure: accepted unchanged. Differing by exactly 1 peso: accepted, declared value emitted unchanged, never recomputed. Differing by 2 or more: `VALIDATION_ERROR` reporting both figures and no field silently corrected. Tests exist for exactly 0, exactly 1, and exactly 2 pesos of difference, for each of net, exempt, tax and total, in both directions (declared above and below).
- AC-33. [sign:TED generated] The TED `FRMT` verifies with `node:crypto` or `node-forge` against the CAF public key, for a locally generated RSA key pair standing in for the CAF key. A folio outside the CAF range is `CAF_ERROR` naming the folio and the range and the document is not stamped. A CAF whose document type differs from the requested type is `CAF_ERROR`. The CAF is taken only from the payload.
- AC-34. [sign:Enveloped XML signature; D5] A `Signature` element references the document element and verifies against the certificate public key. A test asserts the exact URIs: digest `http://www.w3.org/2000/09/xmldsig#sha1`, signature `http://www.w3.org/2000/09/xmldsig#rsa-sha1`, canonicalisation `http://www.w3.org/TR/2001/REC-xml-c14n-20010315`. `KeyInfo` carries both `KeyValue` and `X509Data`. The signature configuration lives in a single module. `xml-crypto` is pinned to an exact version (no `^`/`~`) and so is the signing-relevant dependency set (`node-forge`, `iconv-lite`).
- AC-35. [sign:Signature algorithms are fixed; D5] No request field, environment variable or stage config can change digest, signature or c14n algorithm. The source carries a comment stating that SHA-1 is a regulator requirement. TED `FRMT` uses SHA1withRSA, with its own test.
- AC-36. [sign:ISO-8859-1; D6] Documents containing `ñ`, `á` and `°` in emitter name, receiver name, address and item descriptions: the signed bytes declare `encoding="ISO-8859-1"`, the accented characters are single bytes (`0xF1`, `0xE1`, `0xB0`) in the output Buffer, the signature verifies, and the `DigestValue` equals a SHA-1 digest computed independently over the ISO-8859-1 bytes of the canonicalised referenced element. This proves explicitly that the digest input is the ISO-8859-1 bytes of the c14n output, not the output of a UTF-8 string round trip.
- AC-37. [D6, architecture Risk 1] The encoding pipeline is a single module. A CI-run check (test or lint) fails if `src/` contains `toString('utf8')`, `toString("utf-8")`, `TextEncoder`, `TextDecoder`, `Buffer.from(<string>, 'utf8')` or an equivalent UTF-8 hop on a document path. XML builders use no template literals to produce document bytes, and `xmlbuilder2` output is never `.end()`-ed to a JS string on the signing path. A mutation test (QA inserts a UTF-8 round trip) must make AC-36 fail.
- AC-38. [sign:Three verifications] `signDocument` returns only if stamp, schema and signature all verify, each with its own failing-then-passing test. A schema violation returns `SIGNATURE_ERROR` with the violation and nothing is returned or enqueued. A stamp failure returns `CAF_ERROR`. A signature failure returns `SIGNATURE_ERROR`.
- AC-39. [D12, architecture Risk 11] `TmstFirma`, the `Caratula` `TmstFirmaEnv` and the TED `TSTED` all take their time from the injected clock. A test pins the clock and asserts all three equal the pinned instant and that two runs with identical inputs are byte-identical. No `Date.now()` or `new Date()` exists in `src/` outside the clock module.
- AC-40. [sign:Signing is pure] `signDocument` with `dispatch: false` or the flag absent makes zero S3 writes, zero SQS sends, zero SII calls (asserted with mocks). With `dispatch: true` (and `secretArn`, AC-26) it enqueues exactly once.
- AC-41. [D4; architecture note 9; task 4.4/4.5] The official SII XSDs are vendored in the repo with their version and source recorded in a file next to them, or the schema gate is wired, fails closed on a missing schema, and the absence is reported as UNVERIFIED (U-5). Hand-written substitute XSDs must not be committed or described as official. The native option (libxmljs2 vs xmllint layer) is recorded in the task 4.5 notes, with the `external`/per-architecture packaging stated. If neither is viable on arm64, the documented fallback (CI gate plus runtime structural assertion) is taken and the lost "Schema verification fails" runtime scenario is recorded as a declared loss, not omitted.
- AC-42. `validateDocument` validates a document against the vendored schemas and reports violations without signing, enqueueing or modifying anything.

### 2.5 Envelope assembly and dispatch (group 6; `disp`)

- AC-43. [disp:Envelope assembly] The SII envelope `Caratula` receiver RUT is `60803000-K`; the sender RUT comes from the certificate; the receiver-copy option produces a second signed envelope carrying the document receiver; an envelope with several types carries one subtotal entry per type with correct counts; the envelope is signed with the same fixed profile and the same Buffer pipeline. `EnvioBOLETA` is used for 39/41 and `EnvioDTE` for the others.
- AC-44. [disp:Dispatch through a queue, Folio-level deduplication] `dispatchEnvelope` first writes the exact envelope bytes to the deterministic key (emitter RUT, year, month, document type, folio) with `If-None-Match: *`, then sends one SQS message and returns an accepted response with the `correlationId` before the SII is contacted. The claim precedes the enqueue.
- AC-45. [disp:Duplicate dispatch, Key collision] A second dispatch of the same emitter/type/folio finds the key present: the conditional write fails, the response is `DUPLICATE_FOLIO`, nothing is enqueued, and the existing archived object is byte-identical afterwards (test reads it back). This is independent of FIFO behaviour (the test mocks SQS to accept anything and still expects `DUPLICATE_FOLIO`). Different folios of the same emitter and type both pass. A concurrency test with two simultaneous claims on one key shows exactly one success and exactly one message.
- AC-46. [D7 second layer] The SQS message uses `MessageDeduplicationId = sha256(rutEmisor|tipoDTE|folio)` and `MessageGroupId = rutEmisor`; `serverless.yml` declares a FIFO queue and its dead-letter queue. A test asserts the deduplication id value.
- AC-47. [disp:Queue messages carry no secrets] The message body is limited to: archive reference, certificate `bucket`/`key`, `secretArn`, `environment`, `correlationId`, `rutEmisor`, `tipoDTE`, `folio`. A test asserts the key set is exactly these (any additional key fails) and that no sentinel from AC-19 appears. The consumer reads the certificate from S3, reads the password from the secret and obtains its own token.
- AC-48. [disp:Submission to the SII] Against a mocked SII the consumer sends a multipart upload with `rutSender`, `dvSender`, `rutCompany`, `dvCompany` and the XML file; the XML part is the archived ISO-8859-1 bytes (a byte-equality assertion, no re-encoding); the token is sent as a `TOKEN` cookie scoped to the upload host; the returned `trackid` is captured and published. A response without `trackid` is treated as a rejection, published as failure with the SII state, and not retried.
- AC-49. [disp:Retry and dead-letter] Transport failures and SII unavailability are retried with exponential backoff to a configured limit, then the message goes to the DLQ and a failure result naming the last error is published. Business rejection is consumed once, failure published, never retried. The bridge never resubmits an envelope on its own initiative beyond these rules.
- AC-50. [disp:Result publication] Each terminal outcome yields exactly one SNS notification with `correlationId`, `rutEmisor`, `tipoDTE`, `folio`, `outcome`, `trackId` when present, `estado` and `glosa` when present (absent fields are omitted, not null or 0). Nothing is stored. A `callbackUrl` receives the same payload by POST; a callback failure does not suppress the SNS notification (test). The callback URL is validated as `https` and is not logged with credentials.
- AC-51. [disp:Envelope stored before submission] The archived bytes are written before the enqueue and equal the submitted bytes.
- AC-52. [Gap, see Risk R-8] If the conditional write succeeds and the SQS send then fails, the response is `INTERNAL_ERROR` (retryable flag set) carrying the archive reference and `correlationId`; the archived object is not deleted or overwritten by the bridge, and the failure is logged. A test pins this behaviour. The recovery procedure is not defined by this job.

### 2.6 SII authentication (group 5; `auth`)

- AC-53. [auth:Seed and signed token exchange] Against a mocked SII: the seed is retrieved, the `getToken` request is signed with the same fixed profile, posted as `application/xml` in ISO-8859-1 bytes, and the token returned. Seed failure returns `SII_UNAVAILABLE` and the token endpoint is not called. A token response with no token element returns `SII_REJECTED` with the response body, never an empty token. Seed and token hosts for `certification` and `production` are asserted.
- AC-54. [auth:Token cache] Cached token reused within lifetime with no new seed request, discarded within the safety margin of expiry, and on an SII "invalid token" response invalidated, refreshed and the request retried at most once.
- AC-55. [auth:Bounded retry] A transport failure on token acquisition waits and retries exactly once, then fails with `SII_UNAVAILABLE` with no further requests (asserted by call count; the wait uses the injected clock or a fake timer).
- AC-56. [inv:Response envelope] `SII_REJECTED` carries the SII state code and glosa and is never presented as success. `SII_UNAVAILABLE` marks the work retryable.

### 2.7 Status queries (group 7; `stat`)

- AC-57. [stat:Envelope status] `getEnvelopeStatus` returns state, glosa and the accepted/rejected/reparo counts parsed from XML by `fast-xml-parser` (no regular-expression extraction). An unknown trackId returns `SII_REJECTED` with the SII response. A response lacking the state element returns `SII_REJECTED` with the raw response and throws nothing. A response with a state but no counts returns the counts as absent (key absent from the JSON, never `0`).
- AC-58. [stat:Document registry] `getDocumentRegistryInfo` returns reception date, cedible response and every event (code, description, date, responsible RUT). A boleta type (39/41) returns `VALIDATION_ERROR` (DTE types only).
- AC-59. [stat:Endpoints pinned] Endpoints are resolved from `environment` only; `certification` targets certification hosts only (asserted by captured request hosts). No service client or bundle references a local filesystem path or a `file:` WSDL location (grep of `src/` and the built bundle).
- AC-60. [stat:Queries are read-only] Both operations make zero S3 writes, zero SQS sends and issue no upload, including when the document's dispatch had failed.

### 2.8 TED and PDF417 (group 8; `ted`)

- AC-61. [ted:TED extraction] `extractTed` returns the TED block cleaned of formatting whitespace as ISO-8859-1 (a Buffer or a latin1-safe representation consistent with D6), and a document without a TED returns `VALIDATION_ERROR` and never an empty barcode payload. The whitespace cleaning rules are documented in the module and covered by a test on a synthetic signed document. Golden-fixture comparison is UNVERIFIED (U-2).
- AC-62. [ted:PDF417 generation] `generateTedBarcode` returns a PNG using: module width 0.008 in, row height 3x module width, quiet zone 0.25 in, error correction level 5, 14 columns, bitonal at 300 dpi (asserted from PNG pixel dimensions and bit depth where derivable, and from the `bwip-js` options object). Caller-supplied parameters are ignored (test passes alternatives and asserts the output equals the default output).
- AC-63. [ted:Barcode round trip] Decoding the generated PNG with a PDF417 reader (test dependency) returns a payload equal to the TED supplied, including a TED containing `ñ`/`á`/`°`.
- AC-64. [ted:PDF rendering out of scope] A request for a PDF returns `UNKNOWN_OPERATION`; no PDF library, JasperReports artifact or `.jrxml` is a runtime dependency.
- AC-65. [ted:Frontend has what it needs; task 8.5; architecture note 8] A committed fixture lists the field set the legacy `.jrxml` layouts consume (derived once from the legacy repos, read-only; no personal data, no credentials). A test asserts the `signDocument` response carries every field in that fixture (emitter, branch, receiver, totals, line items, references, payments, resolution data, folio, document type label, TED). The test reads only the committed fixture and never opens a legacy repo path at runtime. The fixture records which `.jrxml` files it was derived from (30 in `DTE-SERVERLESS-JAVA`, 10 in `DTE-FTN-SERVERLESS-JAVA`).

### 2.10 Verification, tests, reports and docs (groups 2, 10, 11, 13, 15)

- AC-66. [task 10] Every scenario in `specs/*/spec.md` (98) maps to at least one test or to a recorded justification. The mapping table is committed in the bridge repo and each exempt scenario is either UNVERIFIED with a reason string (U-list) or justified. Jest coverage for the service layer is at least 80% lines and at least 80% branches.
- AC-67. [task 11] The full Jest suite passes with zero failures; the run records totals, failures and runtime. The post-test state is clean (no fixture object, no queue message, no leftover file) and the step 11 report exists.
- AC-68. [task 13] The step 12 report records that no frontend surface exists, so no Playwright run applies.
- AC-69. [task 15.1, 15.2] The bridge repo has a `CLAUDE.md` (operations, payload contracts, caller obligations, SII protocols, encoding and signature constraints, secret-handling rules) and `docs/api-spec.yml` documenting all 9 operations, with missing counts documented as absent rather than 0. The contract-freeze surface is written down: the 9 operation names, the `certificate` shapes (plain, legacy, `secretArn` and the rule that enqueueing requires `secretArn`), required `environment`, required `folio`, `dispatch` default false, `documentS3Ref`/`signedDocumentS3Ref`, the error code set and the result-notification fields. `docs/api-spec.yml` is completed before group 12 starts.
- AC-70. [Security hygiene, architecture Risk 10] No file in the bridge repo contains a credential, connection string, API key, private key that is not a clearly named synthetic test fixture, or personal data copied from the legacy repos (`config.*.json`, `plantillas_xml/*.xml`). Test certificates and CAF keys are generated by the test setup, are committed only under clearly named fixture paths, and are never derived from a real emitter. RUTs and names in fixtures are synthetic. A secret scanner step runs in CI or the QA report.
- AC-71. [Legacy read-only] `git status` on `DTE-SERVERLESS-JAVA` and `DTE-FTN-SERVERLESS-JAVA` is unchanged by the job, and `cc-suite-services` and `cc-frontend` are untouched.
- AC-72. [task 15.6] The cutover/rollback procedure (per-type switch, Java services stay deployed until migration step 9) and the preservation of `.jrxml` templates, `DocumentoDTEModel` and the SII XSDs as frontend reference are written in the bridge repo docs.

### 2.9 The UNVERIFIED contract (applies to the whole job)

External SII access (certification emitter, certificate and password, a certification CAF for each of 39/41/33/34/52/56/61, the ability to run the deployed legacy Java service against certification, an AWS stage to deploy to, official XSDs) may not be available to the builder. Task group 2 blocks groups 4 and 5 in the original plan. The job does not stop. It proceeds as in architecture "Build sequencing" (synthetic fixtures; groups 1, 3, 4.1 to 4.11, 5.1 to 5.5, 6, 7, 8, 9, 10, 11).

Rules, binding on builder and QA:

1. Every SII-dependent criterion is reported with the literal status `UNVERIFIED` and a reason string that names the missing input (for example `UNVERIFIED: no certification CAF for type 33 available`). It is never reported as PASS, and never silently skipped.
2. In Jest, such a test is `it.todo(...)` or `it.skip(...)` with the reason string in the test name, so it shows in the run output. A vacuous pass (an `expect(true)`, an empty test body, a test that passes when the fixture is absent) is a FAIL of the criterion.
3. QA does not accept "skipped" without the reason string, and does not accept a PASS on a self-consistency check as proof of SII acceptance. A signature that verifies with `xml-crypto` proves nothing about SII acceptance.
4. The job may be merged as "implementation complete, SII-unverified". It must not be reported "SII-ready" and no per-type cutover is authorised until group 14 passes for that type.
5. When access arrives, run the token spike (U-4) before investing in byte-parity debugging (U-1).
6. Synthetic fixtures must not be passed off as golden fixtures. Synthetic material is generated by the test setup (self-generated PKCS#12, locally generated RSA key standing in for the CAF key, synthetic payloads with `ñ/á/°`, signing timestamp pinned).

Criteria that are UNVERIFIED unless the stated access exists:

| Id | Criterion | Missing input that justifies UNVERIFIED | Task |
|---|---|---|---|
| U-1 | Byte parity with legacy output per type [sign:Byte equivalence with the legacy output]; AC-38 gate against golden documents | Legacy Java output per type (needs certification emitter, certificate, CAF per type, ability to run `DTE-SERVERLESS-JAVA`) | 4.12, 4.13 |
| U-2 | All golden-fixture assertions (`extractTed` against goldens, signed XML against goldens) | Golden fixtures not captured | 4.6, 8.1, 4.13 |
| U-3 | Legacy 3DES decryption parity with Java-produced vectors | Java-produced vectors (an algorithm-derived vector is acceptable for AC-24 but must be labelled as such) | 3.3, 3.4 |
| U-4 | Seed to token round trip on SII certification | Certification certificate and network access | 5.6 |
| U-5 | Official-XSD conformance, and which native option (libxmljs2 vs xmllint layer) actually loads on Lambda arm64 | Official SII XSDs (not on disk locally) and an arm64 Lambda runtime | 4.4, 4.5, 4.12 |
| U-6 | Real multipart upload and `TOKEN` cookie host scoping | SII certification upload host access | 6.7, 6.8 |
| U-7 | Real `getEnvelopeStatus` and `getDocumentRegistryInfo` response shapes | SII certification access and a submitted document | 7.x |
| U-8 | Deployment and every curl check, including smoke sign of SHA-1 under the Lambda runtime (Node 22 / OpenSSL 3) and the deployed `validateDocument` | AWS account and stage | all of group 12 |
| U-9 | SII certification acceptance, one accepted trackId and glosa per type (release gate) | Certification access (blocks every per-type cutover) | all of group 14 |

Required report artifacts (written by the orchestrator in the platform repo, section 3): when access is missing, `reports/<date>-golden-fixture-capture.md` lists every type 39, 41, 33, 34, 52, 56, 61 as `NOT CAPTURED` with the missing input named; the other reports record each U-item as UNVERIFIED with its reason. The builder supplies the facts for these reports in its handoff (what ran, what was `it.todo`, and why).

## 3. Target Repos

| Repo | Path | Branch | Agent | What changes |
|---|---|---|---|---|
| `dte-sii-bridge` | `/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE` | factory job branch off `main` (HEAD `254854c`, only `README.md` and `.gitignore`) | `dte-bridge-agent` (backend) | Greenfield: `package.json`, `tsconfig.json`, `serverless.yml`, Jest config, `src/handlers/*`, `src/services/*`, `src/utils/{logger,http,clock}.ts` (plus the encoding and signature-profile modules), `src/models/*`, vendored XSDs with provenance, `tests/unit/**`, `tests/fixtures/**` (synthetic only, plus the `.jrxml` field-list fixture), `docs/api-spec.yml`, `CLAUDE.md`, CI checks. |

Platform-repo edits (`CC_SUIT_SPECS`) are the orchestrator's, not the builder's, and are committed on the platform branch. They are: reports under `openspec/changes/dte-sii-bridge-typescript/reports/` (tasks 2.4, 5.6, 11.5, 12.10, 14.3), the `docs/data-model.md` ownership statement (15.3), the graphify entry (15.5). Task 15.4 is already satisfied: `factory/config.yaml` registers the service and `dte-bridge-invocation.consumers` stays `[]`. The builder works only in its worktree and never writes to the platform repo.

Read-only references (never modified): `DTE-SERVERLESS-JAVA` (golden-fixture source, `.jrxml` reference, protocol), `DTE-FTN-SERVERLESS-JAVA` (protocol reference only).

## 4. API Changes

Greenfield, no existing API changes. The new contract is `dte-bridge-invocation` (lambda-invoke, owned by this repo, no registered consumers). It is the v1 public surface and is frozen by this job. A change to any frozen item later is breaking for the platform.

- **Transports.** Direct Lambda invoke under IAM (primary). Private API Gateway route with an API key (secondary). One body shape across both.
- **Envelope.** Success `{ data, message }`; failure `{ message, code }`; `correlationId` echoed.
- **Operations (exactly 9):** `signDocument`, `signEnvelope`, `dispatchEnvelope`, `getToken`, `getEnvelopeStatus`, `getDocumentRegistryInfo`, `extractTed`, `generateTedBarcode`, `validateDocument`.
- **Common request fields.** `operation`, `correlationId?`, `environment` (required, `certification`|`production`, no default), `certificate`, `callbackUrl?` (dispatch only).
- **`certificate` shapes (exactly one password form):** `{ bucket, key, password }` | `{ bucket, key, encryptedPassword, encryptionSeed }` | `{ bucket, key, secretArn }`. Enqueueing operations require the `secretArn` form.
- **`signDocument`.** Inputs: `tipoDTE` (39, 41, 33, 34, 52, 56, 61), `folio` (required), `caf` (XML), emitter, branch, receiver, totals, line items, references, payments, resolution data, `dispatch` (default false), or `documentS3Ref` in place of an inline body. Output: signed XML (or `signedDocumentS3Ref` above the size threshold), TED, PDF417 PNG as base64, the print field set, the three verification results.
- **`dispatchEnvelope`.** Input: signed envelope (or `documentS3Ref`), `secretArn` certificate, `environment`, `callbackUrl?`. Output: accepted response with `correlationId` and the archive reference; `DUPLICATE_FOLIO` on key collision.
- **`getEnvelopeStatus`.** `trackId`, `rutEmisor`, `environment`, certificate. Output: `estado`, `glosa`, and the accepted/rejected/reparo counts, each absent when the SII omits it.
- **`getDocumentRegistryInfo`.** `rutEmisor`, `tipoDTE` (DTE types only), `folio`. Output: reception date, cedible response, events list.
- **Queue message (internal contract):** exactly the keys in AC-47. **Result notification (SNS and callback):** `correlationId`, `rutEmisor`, `tipoDTE`, `folio`, `outcome`, `trackId?`, `estado?`, `glosa?`.
- **Archive key:** deterministic from emitter RUT, year, month, document type, folio. The bridge never deletes or overwrites it.

No change to the CC Suite REST `docs/api-spec.yml`. The bridge contract is documented in the bridge repo's own `docs/api-spec.yml`.

## 5. DB Changes

None. The bridge has no database, no migration, no ORM and no VPC (AC-3). It owns three AWS resources only: an S3 archive bucket (also the folio ledger), a FIFO SQS queue with a DLQ, and an SNS topic. The archive bucket must not be lifecycle-expired without accepting that an expired key stops protecting its folio (D7 trade-off). `serverless.yml` must not configure a lifecycle expiration on it. Platform `docs/data-model.md` receives only the statement that `dte_*` data belongs to the platform and the bridge holds none (orchestrator, 15.3).

## 6. Frontend Changes

None. No change to `cc-frontend`. PDF rendering and thermal-ticket rendering are a separate frontend change. The bridge's only obligation is AC-65 (every field the print layouts need is in the response) and AC-62/63 (PDF417).

## 7. Out of Scope

- Any modification of `DTE-SERVERLESS-JAVA` or `DTE-FTN-SERVERLESS-JAVA` (read-only: protocol and golden-fixture reference only; no redeploy, no edits).
- Any change to `cc-suite-services` or `cc-frontend`. No platform code invokes the bridge in this job. Wiring the platform to the bridge, and reconciling the platform's folio counter (`sale_folio_reserva`, not keyed by emitter, SII type and CAF range) with CAF ranges, are later changes.
- Any database, schema, migration, VPC, trackId persistence, folio assignment or CAF custody inside the bridge.
- PDF rendering, ESC/POS thermal output, JasperReports, translating the `.jrxml` layouts.
- v2 items: IMAP exchange mailbox, acuses de recibo, AEC/cesión, libros, consumo de folios (RCOF).
- The legacy debug operations (`encriptar`, `desencriptar`, seed debug) and the dead code paths of the Java repos.
- Obtaining certification access, a certification certificate, CAFs or an AWS stage. Group 14 (certification acceptance) and group 12 (deployment) are listed and reported UNVERIFIED when access is lacking, not faked.
- Per-type production cutover and retirement of the Java services (migration steps 8 and 9).
- Registering any consumer for `dte-bridge-invocation` (stays `consumers: []`) and any change to the `sii-dte-issuance` contract.
- Platform-repo edits by the builder (reports, `docs/data-model.md`, graphify note): orchestrator only.
- Batching more than one document per envelope as a v1 caller pattern (the contract accepts 1..N; v1 callers send one).
- Resolving the open design questions on SNS vs an existing event bus and the source of resolution data (`FchResol`, `NroResol`). The bridge takes them from the payload and publishes to SNS.

## 8. Risk Notes

Severity per `architecture.md`; closed items are marked.

- R-1. **ISO-8859-1 byte pipeline (critical, silent).** Any `Buffer -> string -> Buffer` hop, template literal, `xmlbuilder2` string output, `fast-xml-parser` re-serialisation, `xml-crypto` operating on a JS string, `FormData` appending a string, or `TextEncoder` changes digests for `ñ/á/°`. Guarded by AC-36 and AC-37. `xml-crypto` canonicalises a string DOM, so the builder must prove the digest input is the ISO-8859-1 bytes of the c14n output. Most likely source of "verifies locally, rejected by SII".
- R-2. **Hardcoded SHA-1 / RSA-SHA1 (critical).** A dependency upgrade defaulting SHA-1 off, switching to exclusive c14n, or a "modernising" change to SHA-256 breaks acceptance. Node 22 / OpenSSL 3 may refuse SHA-1 under some security levels. Guarded by AC-34, AC-35 (exact URIs, exact pins) and the deployed smoke sign (U-8).
- R-3. **Secret leakage (critical, compliance).** Certificate password, encryption seed and the CAF `RSASK` must never reach logs, errors, queue messages, notifications or Lambda's own error serialisation. Allowlist, not denylist (AC-18 to AC-22). Callers must not use `LogType: 'Tail'`. The CAF still travels in the payload over TLS, which is accepted by design.
- R-4. **Native XSD validation on Lambda arm64 (high).** `libxmljs2` prebuilts may be missing for Node 22 arm64, and a `.node` file must not be inlined by esbuild (mark `external`, package per architecture); an `xmllint` layer must be arm64. Fallback and declared loss in AC-41. Unverifiable offline (U-5, U-8).
- R-5. **Golden fixtures unobtainable (high, schedule).** Removes the only proof of parity (U-1, U-2). Self-consistency is not parity (2.9, rule 3).
- R-6. **Queue consumer credentials: CLOSED.** Secrets Manager (`secretArn`), required for enqueueing operations (AC-26, AC-47). Cost: one secret per certificate to provision and rotate; callers that today hold a plain or 3DES password must provision a secret before using dispatch. This narrows the synchronous-versus-dispatch contract and is part of the frozen surface.
- R-7. **`DUPLICATE_FOLIO`: CLOSED.** Conditional S3 write (AC-44, AC-45). The `If-None-Match` conditional write must be supported by the pinned AWS SDK v3 version and the target region/S3 behaviour; the builder confirms it and records the version. The archive key is also a folio ledger (section 5). A retry after the 5-minute FIFO window is blocked by the S3 key, not by SQS. Outside any ledger loss, the SII rejects and the bridge surfaces `SII_REJECTED` with the glosa, never success, never silent resubmission.
- R-8. **Claim-then-enqueue gap (medium, new, not resolved by this job).** The claim (S3 put) precedes the SQS send. If the send fails the folio is claimed and nothing is queued, and a naive retry returns `DUPLICATE_FOLIO`. AC-52 only fixes the visible behaviour (retryable `INTERNAL_ERROR` with the archive reference, no deletion). A re-drive or release procedure for the platform is not defined. The orchestrator should raise it for the wiring change or for a design decision before production cutover.
- R-9. **Response-size cap (medium).** A synchronous invoke response is capped at 6 MB; the base64 PNG plus signed XML plus the print field set can exceed the limit. AC-16 sets the threshold at or below 4 MB, which is a spec-writer choice to leave margin, not a figure from the design.
- R-10. **Future integration: folio counter (medium, not this job).** `cc-suite-services` `FolioReserva.reservar()` starts at folio 1, keyed by `{sucuId,cajaId,tipvId}`, not emitter+type+CAF range. Fed to the bridge it will give `CAF_ERROR` or cross-terminal collisions. Recorded for the wiring change only.
- R-11. **Legacy credentials and personal data (medium, compliance).** `config.*.json` and `plantillas_xml/*.xml` in the Java repos hold real credentials and personal data. None may be copied into fixtures, tests or docs (AC-70). Captured goldens, if they ever exist, carry real RUTs and names from certification and must be reviewed before commit.
- R-12. **Clock injection gap (medium).** `TmstFirma`, `TmstFirmaEnv` and `TSTED` must all use the injected clock (AC-39) or parity fails for an untraceable reason.
- R-13. **Contract freeze and shared contracts.** `dte-bridge-invocation` is created here with no consumers, so it is vacuously compatible today. Its frozen surface (section 4) becomes breaking for the platform later. `sii-dte-issuance` is not touched and is retired only at migration step 9. No propagation is required in this job. The deliberate stack difference from `docs/backend-standards.md` (Node 22, Serverless Framework, esbuild, arm64, not Node 18/20 + SAM) is intentional per D11 and is not a defect. Do not use the CC Suite `layers/*` database layers.
- R-14. **Compliance baseline for reviewers.** The `complianceDomain` in the manifest is still TODO. Reviewers apply the SII rules from `design.md` and `dte-bridge-agent.md` as the baseline for this job: byte-exact acceptance, folio custody (the bridge never assigns a folio), never resubmit automatically, secrets never at rest in the queue.
- R-15. **Response helper.** Do not copy `buildResponse` from `docs/backend-standards.md` as-is: its `CORS_ORIGIN ?? '*'` fallback violates AC-7. Re-implement locally per the standard's shape.

### Builder non-negotiables (checklist)

1. ISO-8859-1 as a Buffer pipeline end to end, no UTF-8 hop (D6, AC-36, AC-37).
2. SHA-1 / RSA-SHA1 and REC-xml-c14n-20010315 hardcoded, not caller-configurable, exact URIs asserted, dependencies pinned exactly (D5, AC-34, AC-35).
3. `certificate` and `caf` redacted by allowlist from every log, error, queue message, notification and callback (AC-18 to AC-22).
4. No defaults for `environment` or `folio`; more than one password form is `VALIDATION_ERROR` (AC-10 to AC-12).
5. Enqueueing operations require `certificate.secretArn`; queue messages carry no secret, CAF or document body (AC-26, AC-47).
6. `DUPLICATE_FOLIO` comes from the conditional S3 write, never from SQS (AC-45).
7. The CORS helper has no `*` fallback (AC-7).
8. Every SII-dependent criterion is `UNVERIFIED` with a reason string, never PASS and never silently skipped (2.9).
9. No credential or personal data from the legacy repos in any file; legacy repos and other platform repos unmodified; work only in the job worktree (AC-70, AC-71).

---

## Addendum — R-8 resolved by the orchestrator (supersedes AC-52 and R-8 above)

R-8 (claim-then-enqueue gap) is **CLOSED**. Leaving a folio claimable-but-unqueued was not
acceptable: a folio burned by an infrastructure hiccup is a lost legal resource.

**Mechanism.** The folio claim records the claiming `correlationId` on the archived object.

- Enqueue fails after a successful claim → retryable `INTERNAL_ERROR` carrying the archive reference
  and `correlationId`; the archived object is **not** deleted or overwritten (AC-52 unchanged).
- A retry carrying the **same** `correlationId` as the existing claim is a **resumption**: it
  proceeds to enqueue and succeeds. It is **not** answered `DUPLICATE_FOLIO`.
- A dispatch whose `correlationId` differs from the claim's is answered `DUPLICATE_FOLIO`.
- If the original send had in fact succeeded, queue deduplication collapses the retry, so the SII
  receives the envelope once.

No compensating delete, because a failing delete would recreate the stranded state it was meant to
prevent. The claim object is both the ledger entry and the resumption token.

Authoritative text: `openspec/changes/dte-sii-bridge-typescript/specs/dte-envelope-dispatch/spec.md`
(requirement "A claimed folio is never stranded", 4 scenarios) and `design.md` D7. Implement
tasks 6.5 and 6.6 against those scenarios; group 6 is renumbered to 6.1–6.13.

---

## Addendum 2 — corrections from round 1 build (orchestrator)

Four defects in the acceptance criteria were found during the build and corrected in the capability
specs. The capability specs are authoritative; these AC texts are superseded.

**AC-36 — the digest input is the canonical octet stream, not the ISO-8859-1 bytes.** AC-36's last
sentence was wrong. Canonical XML 1.0 (`REC-xml-c14n-20010315`) defines its output as UTF-8 octets,
and XMLDSig digests that stream; the SII's own verifier is a standard one. Digesting the ISO-8859-1
bytes would make every accented document fail verification. Verified independently in
`tests/unit/services/sign-document.service.test.ts` → "digests the canonical octets of the
referenced element, computed independently", which recomputes SHA-1 over the UTF-8 octets of the
c14n form and matches `DigestValue`.

The rest of AC-36 stands and is unchanged: the signed bytes declare `ISO-8859-1`, `ñ`/`á`/`°` are
single bytes (`0xF1`, `0xE1`, `0xB0`), no UTF-8 lead byte appears, and the signature verifies.
AC-37's mutation test still applies to the document pipeline.

**AC-40 vs AC-16 — signing purity has one carve-out.** A signed document above the inline threshold
must be returned as `signedDocumentS3Ref`, which is a write. Permitted, under a response prefix
distinct from the envelope archive so it is never mistaken for a folio claim. AC-40's zero-write
assertion holds on the inline path.

**AC-47 vs AC-50 — `callbackUrl` belongs on the claim object's metadata**, not in the queue message.
The message key set stays closed at the agreed seven keys.

**Certificate password forms — the capability spec contradicted itself** ("plain supplied → legacy
ignored" vs "more than one form → `VALIDATION_ERROR`"). Rejecting is correct and is what the job
spec required; the contradictory sentence is removed.

Counts corrected: the capability specs carry **42 requirements and 103 scenarios**.
