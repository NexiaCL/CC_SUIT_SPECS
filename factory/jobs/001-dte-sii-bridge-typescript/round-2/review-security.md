VERDICT: CHANGES

# Security review, job 001-dte-sii-bridge-typescript, round 2

Scope: worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript` vs `main`. All paths below are relative to that worktree. Compliance baseline: the SII rules in `design.md` and `dte-bridge-agent.md` (the manifest `complianceDomain` is still `TODO`).

The secret-handling core is sound. I found no path by which a password, certificate, CAF or signed document reaches a log, error response, SQS message, SNS message or callback. Three findings should be fixed before a production deploy (B-1 to B-3). The rest are medium or low hardening items.

## Verified clean

- **SQL / database**: none introduced. No SQL, no DB client, no `vpc:` block in `serverless.yml`.
- **Hardcoded secrets / cloud credentials**: none. Grepped `src`, `tests`, `docs`, `scripts` for AKIA/ASIA, PEM blocks, literal passwords, `jdbc:`, e-mail and RUT patterns. Test certificates and CAF keys are generated at runtime (`tests/helpers/certificates.ts:1-60`, `tests/helpers/caf.ts:1-50`). RUTs and names are invented (`76543210-K`, `55555555-5`, `11111111-1`). Nothing from the legacy Java repos is present. `scripts/check-no-committed-credentials.mjs` is a real CI gate.
- **Logger redaction (`src/utils/logger.ts:84-120`)**: I bundled it and attacked it. Nested objects, arrays, `password` inside an allowed key, an `Error` carrying `cause`, `$metadata` and `key`, and a `Buffer` were all dropped or reduced to the allowlist. `level` and `message` cannot be overridden because they are not allowlisted. Nothing in `src` logs a raw event, `cause`, `error.stack` or `JSON.stringify(error)`. Error `cause` is stored on `BridgeError` (`src/utils/errors.ts:44`) but `buildErrorEnvelope` (`src/utils/http.ts:35-55`) never serialises it. The unexpected-error path returns a fixed `Internal server error`.
- **Queue message (`src/services/dispatch.service.ts:97-105`)**: hand-built with exactly seven top-level keys, so extra payload keys cannot ride along. A caller-supplied `password` or `encryptedPassword` never enters the message even if it is falsy.
- **Secrets Manager form for enqueue**: `requireSecretReferenceForDispatch` runs at `src/services/router.ts:166` and `:339` and again at `src/services/dispatch.service.ts:86`, before anything is signed or claimed. I found no bypass through `resolvePasswordForm` (`src/services/certificate-password.ts:23-56`). A secretArn plus a truthy password is rejected as two forms. A secretArn plus a falsy password is harmless, because the message is hand-built.
- **Legacy 3DES fencing**: `decryptLegacyPassword` (`certificate-password.ts:73-86`) only decrypts. There is no `createCipher*` call anywhere in `src`. Seed and ciphertext are kept out of the error message. The weakness is documented in the function comment, in `CLAUDE.md:97-103` and in `docs/api-spec.yml:179`. See H-5 for what the docs should add.
- **Crypto confinement**: `createSign`/`createVerify` and the SHA-1 and RSA-SHA1 URIs live only in `src/utils/signature-profile.ts:9-26,172-190`. They are constants, and the payload is whitelisted in `src/services/document-validation.ts:98-116`, so a caller cannot select an algorithm. MD5 is used only in the legacy decrypt. SHA-256 is used for the cache key and dedup id. No timing-sensitive secret comparison exists. The only randomness is `randomUUID` (`router.ts:502`). `Math.random` is not used.
- **Cache isolation (`certificate.service.ts:83-96`)**: the cache key includes a SHA-256 of the supplied password, so a wrong password cannot be served a cached key. The S3 ETag is checked on every call.
- **XML entity expansion**: tested billion-laughs input against `fast-xml-parser` 5.12.1 (CAF parse, SII responses) and `@xmldom/xmldom` 0.9.12 (`validateDocument`). Both stayed bounded, 6 to 10 ms and a tiny output.
- **XML output escaping**: `src/utils/xml-bytes.ts:42-46` escapes text and attributes. Element names are constants. This protects the document-building path.
- **Archive bucket**: public access block, SSE-S3, versioning, no lifecycle (`serverless.yml:153-170`). The conditional write `IfNoneMatch: '*'` stops overwrites.
- **CORS**: `resolveCorsOrigin` (`src/utils/http.ts:53-65`) throws on a missing origin or `*`. Production is pinned to `https://app.comercialcastro.cl` (`serverless.yml:22-23`).
- **Dependencies**: all 10 runtime and 13 dev dependencies are exact-pinned in `package.json`. There is no `postinstall` script, no git or URL dependency and no runtime fetch of code. SII endpoints are static https hosts (`src/utils/config.ts:46-83`). Resolved versions that matter: node-forge 1.4.3, xml-crypto 6.4.0, xpath 0.0.33. I could not run `npm audit` (no network), so a CI audit step is still needed (L-4).

## Blocking for a production deploy

### B-1. The "private" API route is a public, API-key-only endpoint (high)
- **File:line**: `serverless.yml:43-48` and `:110-117`
- **Issue type**: auth bypass / exposed route
- **Detail**: In Serverless Framework, `private: true` only means "API key required". It does not make the API private. No `endpointType: PRIVATE`, VPC endpoint, resource policy, `authorizer: aws_iam` or WAF is configured, so this is a regional or edge endpoint on the internet. The only gate is one static shared API key (throttled to 10 rps). That endpoint accepts the certificate password and the CAF private key, and signs tax documents with the company certificate. The header comment at `src/handlers/api.handler.ts:2-7` and `docs/api-spec.yml` say "private", and the review brief requires "no public route". The deployed behaviour contradicts the stated design.
- **Fix**: pick one. Set `provider.apiGateway.endpointType: PRIVATE` with `vpcEndpointIds` and a resource policy restricting to those endpoints (the Lambda stays outside any VPC). Or set `authorizer: { type: aws_iam }` on the http event so the caller authenticates with SigV4, and keep the API key only as a usage-plan control. Correct the "private" wording if the second option is chosen.

### B-2. `callbackUrl` has SSRF and exfiltration weaknesses (medium, fix before production)
- **File:line**: `src/services/dispatch.service.ts:64-78`, `src/services/notification.service.ts:91-108`, `src/services/archive.service.ts:96`
- **Issue type**: SSRF / secret in URL
- **Detail**:
  1. The only check is `protocol === 'https:'`.
  2. `fetch` follows redirects by default. An attacker-controlled https host can answer `302 Location: http://127.0.0.1:9001/...` (the Lambda runtime API) or another internal http target. The status is the only thing read, so this is blind, but it still reaches loopback.
  3. There is no timeout, so a slow endpoint holds the consumer until the 120 s function timeout, which causes redelivery and republication up to five times.
  4. URLs with `user:pass@` or secrets in the query are accepted. They are stored in plaintext as S3 object metadata (`callbackurl`), readable by anyone with `s3:GetObject` or `HeadObject` on the archive bucket. `fetch` itself throws on embedded credentials, so such URLs can never deliver.
  5. Any host is allowed (no allowlist), so the result payload (RUT, folio, trackId, glosa) can go to any third party.
- **Fix**: in `validateCallbackUrl`, reject userinfo, IP literals, `localhost` and non-443 ports, cap the length, and check the host against an allowlist from config (for example `CALLBACK_HOST_ALLOWLIST`). In `publishResult`, call `fetch` with `redirect: 'error'` and `signal: AbortSignal.timeout(5000)`. Do not store the full URL in metadata if the allowlist cannot make it safe.

### B-3. Lockfile is not tracked, so the supply chain is not reproducible (medium)
- **File**: `package-lock.json` (absent from `git ls-files`), `buildspec.yml:14`
- **Issue type**: supply chain
- **Detail**: `package-lock.json` exists in the working tree but is not tracked. It is excluded by the global ignore (`~/.gitignore_global:4`), and the repo `.gitignore` does not un-ignore it. `buildspec.yml` runs `npm ci`, which fails without a lockfile. If someone "fixes" that with `npm install`, the roughly 400 transitive dependencies (the lockfile lists 419 packages) float, including the whole AWS SDK tree and `xpath`, on a service that holds signing keys.
- **Fix**: add `!package-lock.json` to the repo `.gitignore` and `git add -f package-lock.json`. Add `npm audit --omit=dev --audit-level=high` to `buildspec.yml`.

## Medium, should fix (not strictly deploy-blocking)

### M-1. SOAP XML injection through unescaped request fields
- **File:line**: `src/services/status-query.service.ts:163` (trackId, rut body and dv, token), `:249` (rut, folio)
- **Issue type**: XML injection
- **Detail**: `request.trackId` and `request.rutEmisor` come from the caller (`router.ts:394-395`) and are interpolated into the SOAP body with no escaping. `requireField<number>` is a type cast only, so `folio` can also be a string (`router.ts:426`). A caller can inject elements into a request sent to the SII under the emitter's token. The caller is already IAM or API-key authenticated, so the impact is limited. `sii-auth.service.ts:203` has the same pattern, but it is dead code fed by an SII-supplied seed.
- **Fix**: validate `trackId` against `^\d{1,20}$`, `rutEmisor` against the RUT pattern, and `folio` and `tipoDTE` with `Number.isInteger`. Or reuse the escaping writer from `xml-bytes.ts`.

### M-2. Dispatch inputs that build the S3 ledger key and the queue message are not validated
- **File:line**: `src/services/archive.service.ts:43-46`, `src/services/router.ts:341-346`, `:148`, `src/services/certificate-password.ts:61-69`
- **Issue type**: path and key injection
- **Detail**: in the `dispatchEnvelope` operation, `rutEmisor`, `fechaEmision`, `tipoDTE` and `folio` go from the payload straight into `${rutEmisor}/${year}/${month}/${tipoDTE}/${folio}.xml`, with `fechaEmision` split on `-`. S3 keys are literal, so `../` does not traverse, but a caller can create arbitrary key shapes, including inside `responses/` or another emitter's prefix. Folio custody is the key itself, so key hygiene matters. Also, `correlationId` (unbounded, caller-chosen) is used as a key segment (`router.ts:148`), as S3 metadata, and as an unbounded log field. `secretArn`, `certificate.bucket` and `certificate.key` are not type-checked before they enter the queue message, so non-string objects could ride in those three values.
- **Fix**: validate before the claim. RUT must match `^\d{1,8}-[\dK]$`, `fechaEmision` `^\d{4}-\d{2}-\d{2}$`, `tipoDTE` and `folio` positive integers, `correlationId` `^[A-Za-z0-9._-]{1,128}$`, and `secretArn` must be a string matching `^arn:aws:secretsmanager:[^:]+:\d{12}:secret:dte-sii-bridge/[A-Za-z0-9/_+=.@-]+$`.

### M-3. One shared IAM role for all three functions
- **File:line**: `serverless.yml:49-87`
- **Issue type**: least privilege
- **Detail**: the invoke and API functions can `ReceiveMessage` and `DeleteMessage` on the queues, including the DLQ, and write archive tags. The consumer can read every certificate and secret. `sqs:SendMessage` on the DLQ is not needed, because SQS redrive does not use the function role. Per-resource scoping and the secret prefix scoping are otherwise good, with no wildcard actions. The `/*` object scope is as narrow as it can be without a per-tenant layout.
- **Fix**: per-function roles (a `role:` per function or `serverless-iam-roles-per-function`). Drop `SendMessage` and `ReceiveMessage` on the DLQ.

### M-4. Caller-chosen S3 reads reach any object in the two granted buckets
- **File:line**: `src/services/router.ts:100-107`, `src/services/certificate.service.ts:107-134`; `CERTIFICATE_BUCKET` is set (`serverless.yml:36`) but never read (grep of `src`)
- **Issue type**: broken object-level authorisation
- **Detail**: `documentS3Ref` and `certificate.bucket` and `key` accept any bucket and key within IAM reach, which is the certificate and archive buckets. Via `validateDocument`, a caller can point at another emitter's `.p12` in the certificate bucket, and xmldom parse errors are returned in `violations`. The leak is tiny, but the check is not enforced in code. Authorisation is flat by design (any authorised caller can use any emitter's certificate and secret), which should be recorded as an accepted risk in `design.md`. There is also no size cap on the downloaded object (1 GB memory).
- **Fix**: require `certificate.bucket === CERTIFICATE_BUCKET` and `documentS3Ref.bucket === ARCHIVE_BUCKET`, and cap object size via `ContentLength` from `HeadObject`.

## Low and hardening

- **H-1. `signEnvelope` is a signing oracle (`router.ts:280-334`, `envelope.service.ts:98-117`).** Caller-supplied `documentBase64` bytes are spliced raw and signed with the emitter certificate. They are not checked as well-formed, not checked for a valid prior signature and not checked for a valid TED. Verify each document (`verifyEnveloped` plus `verifyTedBytes`) before signing the envelope.
- **H-2. CAF authenticity is not checked (`caf.service.ts:60-110`, `ted.service.ts:62-76`).** The stamp is verified against the public key inside the same CAF, so a forged CAF verifies. The SII will reject it, so this is not a compromise, but the "stamp verifies" result proves less than it implies. Verify the CAF `FRMA` against the SII public CAF key, or document that limit.
- **H-3. Logger.** (a) Allowlisted keys with free-text values (`reason`, `glosa`, `key`, `field`) are not content-filtered, so a caller-supplied value logged under them is logged verbatim (for example `reason: envelope.message` at `router.ts:537`, which includes a caller-supplied `secretArn` at `certificate.service.ts:157` and `environment` at `config.ts:22`). (b) `redactValue` has no depth limit or cycle guard (`logger.ts:84-95`) and a circular or BigInt value under an allowed key makes `logger.*` throw (I confirmed RangeError and TypeError). Add a depth limit of about 6 and a `try/catch` around `JSON.stringify`. (c) `rutReceptor` and `rutEmisor` are personal data (`logger.ts:27-29`). The spec allows them, but note that for retention.
- **H-4. Data at rest.** `serverless.yml:128-152`: `SqsManagedSseEnabled: true` and the topic `KmsMasterKeyId` are not set explicitly, and the archive bucket has no `aws:SecureTransport` deny policy. The archive holds signed documents with receptor names and RUTs, retained indefinitely by design (D7). Make the SQS and SNS encryption explicit and add the TLS-only bucket policy.
- **H-5. Legacy 3DES documentation.** Add one sentence to `CLAUDE.md` and `api-spec.yml`: because `encryptionSeed` travels in the same payload as `encryptedPassword`, the legacy form gives no confidentiality beyond plain. Also note that the key is `MD5(seed)` zero-padded to 24 bytes, so K3 is all zeros. Consider an env flag (`ALLOW_LEGACY_PASSWORD`, default off in production) so it can be turned off once callers have migrated.
- **H-6. Error details to the caller include SII body excerpts** (`sii-auth.service.ts:190`, `sii-upload.service.ts:103`, `status-query.service.ts:179`): `reason: body.slice(0, 500)`. It is SII content, not secret, but it bypasses the allowlist. Remove it or sanitise it.
- **H-7. API logging.** Confirm API Gateway execution logging with `dataTrace` stays off. `serverless.yml` does not enable access or execution logs, which is correct, so do not add them with body logging.
- **L-4. No automated dependency audit** (see B-3 fix).

## What would not block

SHA-1 and RSA-SHA1 (SII-mandated), the structural-only schema mode (declared as U-5), the unsigned CAF check (H-2) and the flat authorisation model (M-4, accepted if recorded) are not blockers.

## Deploy gate

Fix B-1, B-2 and B-3 before any production deploy. M-1, M-2 and M-4 should be fixed in the same round because each is a small, local change. M-3 and the H items can follow.
