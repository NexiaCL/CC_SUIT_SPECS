## Context

`admin-backend-serverless-deploy` creates the stack of a stage and deploys four functions. `provisioningWorker` and `provisioningRequeue` already run with AWS adapters
(`createWorkerRuntime`). `api` and `k1Relay` go through `composeLambdaRuntime` / `composeRelayRuntime`, which call `assertLocalAdapters` and then `createRuntime` /
`createRelayRuntime`, built only from files: `FileKeyStore` (PEM files), `FileMailboxSender`, `JsonLinesEventPublisher`. `params.default.yml` sets `adapters: aws` for every deployed
stage, so both functions fail on the first request. No AWS credentials are available in this workspace: nothing here is deployed or run against AWS (same as D12 of the previous change).

## Goals / Non-Goals

**Goals:** the API and the relay start and work in AWS with the same ports and the same behavior; no file adapter is reachable in a Lambda; least-privilege roles; the review of the console in QA is possible.

**Non-Goals:** IAM-signed pull of the K1 endpoint (OQ-A5, the static service key stays); the services of the customers (OQ-14); a private network or production hardening; scheduling the deletion of old KMS keys.

## Decisions

- **D1 Two compositions, one guard per mode.** `createAwsRuntime(env)` and `createAwsRelayRuntime(env)` sit beside the local ones. The Lambda composers call `assertAwsAdapters` (the guard that
  already exists for the worker) and build the AWS one; the local composers keep `assertLocalAdapters` and are reachable only from `dev-server`, `relay:once` and tests. Rejected: one
  composition that picks adapters per port from the environment, because a stage could then mix a file adapter with an AWS one.
- **D2 Issuer key in KMS (confirmed 2026-12-12).** One asymmetric KMS key per `kid`, `RSA_2048`, `SIGN_VERIFY`, alias `alias/ccsuite-<env>-admin-issuer-<kid>`, tags `Sistema` and `Ambiente`.
  `privateKeyRef` is `kms:<KeyId>`; `sign` calls `Sign` (`RSASSA_PKCS1_V1_5_SHA_256`, `RAW`), which is RS256 exactly. The public JWK comes from `GetPublicKey` (SPKI DER to `n`, `e`). Rejected: an SSM
  SecureString holding the PEM, because the private key would pass through the memory of the Lambda and be readable by anyone with `ssm:GetParameter` and `kms:Decrypt`. Cost: about USD 1 a month per key plus
  USD 0.03 per 10,000 signatures; latency: one KMS call per token, about 20 to 50 ms.
- **D3 Idempotent key creation.** `createKeyPair` runs inside a database transaction (`rotateKeys`). If the transaction fails after KMS created the key, a retry finds the alias and reuses the key
  instead of creating a second one. The local store refuses an existing file; KMS reuses it, because an orphan key costs money. Recorded as a difference between the two adapters.
- **D4 Events to an SNS FIFO topic (confirmed 2026-12-12).** `MessageGroupId = tenant_id` keeps the per-tenant order that `publishPending` guarantees, `MessageDeduplicationId = event_id`
  makes the second attempt of an unmarked event harmless, and the topic costs nothing idle. The consumers today pull through the K1 endpoint, so the topic may have no subscriber yet; that is accepted.
  Rejected: a no-op publisher (it would hide that nothing is delivered), and a standard topic (no order).
- **D5 Service caller unchanged.** The K1 service key is already a parameter read from SSM (`k1-service-key`). `StaticServiceCallerAuthenticator` is not a file adapter, so it stays; the IAM-signed
  caller is OQ-A5.
- **D6 Reuse what the worker has.** `SesInvitationSender` through `chooseInvitationSender`, `SqsRunQueue`, `SsmDbInstanceCatalogue`. `chooseInvitationSender` moves to a shared module (pattern: it would
  otherwise be copied into the API composition).
- **D7 Configuration by mode.** `loadConfig` stays for `local`. `loadAwsApiConfig` wraps it (its three paths have defaults, so none is needed) and adds `ADMIN_STAGE`, `PROVISIONING_QUEUE_URL`,
  the optional sender and the region (`AWS_REGION`, set by Lambda); `loadAwsRelayConfig` takes the platform database and adds `K1_EVENTS_TOPIC_ARN` (new). `ADMIN_STAGE` is separate from
  `PROVISIONING_ENVIRONMENT` on purpose: the latter names the tenant catalogue (`dev` in `params.qa.yml`), the former names this stage's own resources. Errors name variables, never values.
- **D8 One role per function.** `serverless.yml` declares `ApiRole` and `RelayRole` in `resources` and each function points to its own (`role: ApiRole`). `api`: KMS `CreateKey` (resource `*`, the
  only action that cannot be scoped), and `CreateAlias`, `TagResource`, `DescribeKey`, `GetPublicKey`, `Sign` on the keys and aliases of the stage; SSM read of the catalogue; `sqs:SendMessage` on the
  provisioning queue; `ses:SendEmail`. `k1Relay`: `sns:Publish` on the topic. Both: the logs. Reviewed by a test like `executor-policy.test.ts`.
- **D9 Infrastructure owner.** The topic and its SSM parameter belong to `template-qa.yml` (rule of the previous change: each name has one owner). The names the API needs from the executor stack
  (`provisioning-queue-url`, `invitation-from-address`) already exist.
- **D10 What is verified here.** Adapters with fake AWS clients (same technique as `kms-key-adapter.test.ts`), composition and guard tests, contract tests on the role statements and the template, and the
  local runtime unchanged. Verified only in AWS, by the owner after a deploy: first request, JWKS, sign-in, a rotation, a relay run.

- **D11 TLS to the database (found in the first run in AWS, 2026-12-12).** The first deployed `api` failed with `SequelizeConnectionError`: the server answered `no pg_hba.conf entry ... no encryption`
  (`rds.force_ssl` is 1 on PostgreSQL 16) and the network was fine (the security group admits 5432). The shared `database` layer sets no `ssl`, so the answer is the environment: `PGSSLMODE=require` makes
  node-postgres open TLS and verify the certificate, with no change to code shared with other repositories. Verification needs the RDS authority: the zip functions get `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem`
  (Lambda Node.js 20+ no longer loads it by default); the worker image carries the RDS global bundle. Rejected: `rejectUnauthorized: false` (encrypts, verifies nothing) and a code change in the shared layer
  (drift against MAESTRA and TENANT_ADMIN). A stage with a database without TLS (local) sets `dbSslMode` empty.

## Risks / Trade-offs

- A KMS call per token adds latency and a quota (shared per account and region); the console is low volume. Mitigation: none now, measure in QA.
- A failed rotation can leave an orphan KMS key (D3 mitigates the retry). A key whose database row never exists stays until someone deletes it.
- The worker image downloads the RDS bundle at build time from `truststore.pki.rds.amazonaws.com`; if that host is unreachable the build fails, which is the safe direction.
- A topic without subscribers delivers to nobody: consumers must keep pulling until one subscribes.
- `CreateKey` needs `Resource: *`; the stage cannot stop `api` from creating other keys. Mitigation: a condition on the request tags (`aws:RequestTag/Sistema`) and review of the role.

## Open Questions

- OQ-1 (resolved 2026-12-12) The owner confirmed KMS for the signing key (D2) and an SNS FIFO topic for the events (D4).
- OQ-2 Who consumes the events: do the services of the customers subscribe to the topic, or do they keep pulling? Decides whether SQS subscriptions belong in a later change.
