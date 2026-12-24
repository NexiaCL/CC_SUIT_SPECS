VERDICT: PASS

# Security review, job 001-dte-sii-bridge-typescript, round 4

Scope: worktree `.factory-worktrees/001-dte-sii-bridge-typescript/dte-sii-bridge`, branch `factory/001-dte-sii-bridge-typescript`, HEAD `155a6e0`, diff `main...HEAD`. Paths are relative to the worktree. No code was modified. I read the code and config (`serverless.yml`, `buildspec.yml`, `src/services/dispatch.service.ts`, `notification.service.ts`, `certificate-password.ts`, `src/utils/outbound.ts`, `router.ts`) and ran `npm audit --omit=dev` (0 vulnerabilities). I did not re-run the test suite (QA round 4 reports 1002 passed).

No blocker or high finding remains. The five rules hold: no SQL anywhere (no DB client, no `vpc:` block), no hardcoded secrets or cloud credentials, SigV4 on the API route, and no request bodies or secrets in logs.

## Round-2 findings: status

| ID | Status | Evidence |
|---|---|---|
| B-1 public API-key-only route | **Closed** | `serverless.yml:84-93` sets `authorizer: type: aws_iam` on the http event. The API key now only serves the usage plan. The comment and `docs/api-spec.yml:100` state that SigV4 is the access control. |
| B-2 callbackUrl SSRF and exfiltration | **Closed** | `dispatch.service.ts:103-143` requires https, no userinfo, no query or fragment, default port, and no IP literal or local name. It requires the host to be in `CALLBACK_HOST_ALLOWLIST`, and an empty allowlist means no callback is accepted. The validated URL is the one stored. `notification.service.ts:102-103` calls `fetch` with `outboundInit(CALLBACK_TIMEOUT_MS)`, which sets `AbortSignal.timeout` and `redirect: 'error'` (`outbound.ts:33-34`). |
| B-3 lockfile untracked | **Closed** | `git ls-files` lists `package-lock.json`. `buildspec.yml` runs `npm ci` and `npm audit --omit=dev --audit-level=high`. See N-5. |
| M-1 SOAP injection | **Closed** | Commit `e1efa0e` validates and escapes every value in the SOAP body. QA round 3 attacked it. |
| M-2 ledger key and queue message inputs | **Closed** | Commit `b7df324` adds typed validation. `validate.ts:13` pins the secret ARN pattern. The consumer validates the queue message before any I/O (`0e623d9`). |
| M-3 shared IAM role | **Closed** | `RouterRole` and `ConsumerRole` are separate (`serverless.yml:107-199`). Neither has any DLQ access. The router has no `sqs:Receive` or `sqs:Delete`. The consumer has no `s3:PutObject`. Secrets access is scoped to the `dte-sii-bridge/*` prefix. No wildcard actions. |
| M-4 caller-chosen buckets | **Closed** | `router.ts:117-122` calls `assertPermittedBucket` and restricts caller references to the archive bucket. Size caps were added in `b7df324`. |
| H-1 signEnvelope TED not checked | **Deferred, acceptable.** See below. | |
| H-2 CAF authenticity | **Documented** | Commit `ad2922e` and U-10/U-11 record the limit. The SII rejects a forged CAF, so this is not a compromise. |
| H-3 logger | **Closed** | Commit `195c31d`: depth bound, never throws, free text scrubbed and truncated under allowed keys (`logger.ts:111`). |
| H-4 data at rest | **Closed** | `SqsManagedSseEnabled: true` on both queues, `KmsMasterKeyId: alias/aws/sns`, and an `aws:SecureTransport` deny policy on the archive bucket (`serverless.yml:227-243`). |
| H-5 legacy 3DES flag | **Deferred, acceptable.** See below. | |
| H-6 SII body excerpts to the caller | **Closed** | `outbound.ts:48-59` sanitises and bounds the text. `reason: body.slice(0, 500)` is gone. |
| H-7 API Gateway logging | **Closed** | No access or execution logging or `dataTrace` is configured. |
| L-4 dependency audit | **Closed** | The `buildspec.yml` audit step is a build gate. |

## Deferred items

**H-1, TED not verified in `signEnvelope`: acceptable to defer.**
- The caller is SigV4-authenticated, so the signing oracle is available only to principals already trusted with the emitter certificate.
- What a bad document can do is limited to burning a folio in the ledger and being rejected by the SII. It cannot leak a secret or sign for another emitter.
- Round 3 added envelope verification and a check tying the claimed identity (RUT, tipo, folio) to the envelope bytes before the claim (`de3c095`). That removes the main abuse path, a request that claims one folio and carries another.
- Recommended follow-up: run `verifyTedBytes` per document before `signEnvelope`. It is a small change and would stop a bad TED from burning a folio.

**H-5, no legacy-password flag: acceptable to defer.**
- The form is accepted for synchronous operations only. Enqueueing requires a Secrets Manager reference (`requireSecretReferenceForDispatch`), so the weak form never reaches the queue.
- `decryptLegacyPassword` only decrypts. There is no encrypt path, and neither the seed nor the ciphertext appear in error messages.
- `CLAUDE.md:97-106` now says the form gives no confidentiality beyond plain text and is a candidate for removal. This was the documentation half of H-5.
- Recommended follow-up: an `ALLOW_LEGACY_PASSWORD` flag that is off in production once callers have migrated.

## Non-blocking findings

- **N-1. Allowlisted callback hosts that resolve to private addresses (low).** `dispatch.service.ts:134-141`. Host names are checked, not resolved addresses. The allowlist is operator-set and redirects are refused, so the residual risk is DNS rebinding on a host the operator already trusts. Fix: only allowlist hosts the operator controls. No code change needed.
- **N-2. `callbackHostAllowlist` defaults to empty in `serverless.yml:16-18` (informational).** This is safe by default, but callbacks stop working until a stage sets it. Set it per stage in the deploy parameters, never to a wildcard.
- **N-3. Flat authorisation model (accepted risk).** Any SigV4 principal allowed to call the API can use any emitter's certificate and secret under the `dte-sii-bridge/*` prefix. M-4 bucket pinning does not change that. Record it in `design.md` as an accepted risk if it is not already there.
- **N-4. RUT and folio in logs and S3 tags (low).** `notification.service.ts:88-95` logs `rutEmisor`, folio and trackId. The spec allows this. Set a log retention policy for it. `logRetentionInDays: 30` is already configured.
- **N-5. `.gitignore` does not un-ignore `package-lock.json` (low).** The file is tracked, because it was added with `git add -f`. Add `!package-lock.json` to the repo `.gitignore`, so the next lockfile update is not silently dropped on a machine with the global ignore.
- **N-6. SNS uses the AWS managed key `alias/aws/sns` (low).** This is fine for now. If a result topic gets cross-account subscribers later, switch to a customer-managed key, because the managed key's policy cannot be edited.

## Accepted, outside this review

SII-unverified items U-1 to U-11. SHA-1 and RSA-SHA1, which the SII mandates. Structural-only schema mode (U-5). The certificate and CAF checks that depend on SII data.

## Deploy note

Before any production deploy, set `callbackHostAllowlist` for the stage if callbacks are used, confirm the CodeBuild `npm audit` step runs with network access, and do not describe the service as SII-ready until the U items are cleared.
