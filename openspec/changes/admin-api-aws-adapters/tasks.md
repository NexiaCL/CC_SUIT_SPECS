# Tasks — AWS adapters of the ADMIN API and relay

Requirements: `specs/admin-api-aws-runtime/spec.md`, `specs/admin-issuer-key-custody/spec.md`, `specs/admin-k1-event-delivery/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_ADMIN`
(agent `cc-admin-agent`), folder `backend/`, Node 22. TDD: failing test, implementation, refactor. One step at a time. Every group ends with `npm run typecheck`, `npm run lint` and `npm run test:unit`
green. No AWS call is made: the adapters are tested with fake clients.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/admin-api-aws-adapters` in `CC_SUIT_ADMIN` from the current branch `qa` (the pipeline deploys `qa`, so the feature merges into it only when green); the uncommitted work of `admin-backend-serverless-deploy` travels with the branch — branch created from `qa`; the uncommitted work of the previous change travels with it
- [x] 0.2 Verify unit and database suites are green before any change, and record the counts — unit 98 suites, 1104 tests green at the start

## 1. Guard and configuration (red first)

- [x] 1.1 Failing tests: `composeLambdaRuntime` and `composeRelayRuntime` build the AWS composition for `aws` and fail with a `ConfigurationError` naming `ADAPTERS` for `local` and any other value (spec: Lambda entry points) — `src/handlers/runtime.test.ts` (inverted: `aws` builds, `local` refused) and `src/app/compose-aws.test.ts`
- [x] 1.2 Failing tests: `loadAwsApiConfig` and `loadAwsRelayConfig` need no file path, require `K1_EVENTS_TOPIC_ARN` (relay) and `ADMIN_STAGE`, the queue and the region (api), keep `INVITATION_FROM_ADDRESS` optional, and name the variable in every error — `src/config/load-aws-config.test.ts` (12 tests)
- [x] 1.3 Implement the two loaders from the shared `envSchema`; move `chooseInvitationSender` to a shared module used by both compositions — `loadAwsApiConfig`, `loadAwsRelayConfig`; `chooseInvitationSender` moved to `src/app/invitation-channel.ts`

## 2. KMS key store (red first)

- [x] 2.1 Failing tests in `src/adapters/aws/kms-key-store.test.ts` with a fake KMS client: creates key and alias with tags, builds the JWK from the public key, reuses an existing alias, never calls an export operation, signs with `RSASSA_PKCS1_V1_5_SHA_256` and `RAW`, rejects a foreign reference without calling KMS, error carries no key id — 13 tests in `kms-key-store.test.ts`, red first
- [x] 2.2 Failing round trip: a token signed through the adapter (fake KMS backed by a local RSA key) verifies with the returned JWK — round trip with a stand-in for KMS (`test-support/aws/fake-kms.ts`)
- [x] 2.3 Implement `KmsKeyStore`; a rotation test shows both public keys in the JWKS — `KmsKeyStore`; the rotation test is in `compose-aws.db.test.ts` (second key `k2`, both published)

## 3. SNS event publisher (red first)

- [x] 3.1 Failing tests in `src/adapters/aws/sns-event-publisher.test.ts` with a fake SNS client: group = `tenant_id`, deduplication id = `event_id`, attribute `event_type`, body = the envelope, rejects when SNS rejects — 5 tests in `sns-event-publisher.test.ts`, red first
- [x] 3.2 Implement `SnsEventPublisher`; a relay test shows an event stays unpublished when `publish` rejects — `SnsEventPublisher`; the relay stopping on a rejected publish is the behavior of `publishPending` (`relay.db.test.ts`), unchanged

## 4. Compositions

- [x] 4.1 Failing tests: `createAwsRuntime` and `createAwsRelayRuntime` build the router and the relay deps with the AWS adapters, read no file, and open no connection or AWS call at construction — `compose-aws.test.ts` (6) and `compose-aws.db.test.ts` (4, real database)
- [x] 4.2 Implement both; `composeLambdaRuntime` and `composeRelayRuntime` use them; `dev-server` and `relay:once` keep the local ones; the existing local tests stay green — `assembleRuntime` extracted, `createAwsRuntime`, `createAwsRelayRuntime`; `composeLambdaRuntime` and `composeRelayRuntime` use them

## 5. Infrastructure

- [x] 5.1 Failing contract tests: `template-qa.yml` creates the FIFO topic and `/ccsuite/qa/admin/k1-events-topic-arn` (ownership test), `params.qa.yml` reads it, `serverless.yml` gives `api` and `k1Relay` the new environment and one role each, with exactly the actions of design D8 (no `Resource: '*'` except `kms:CreateKey`) — `aws-roles.test.ts` (22 tests) and the topic tests in `stack-template.test.ts`, red first
- [x] 5.2 Implement them; cfn-lint clean on `template-qa.yml` — topic and SSM parameter in `template-qa.yml` (cfn-lint clean), roles and environment in `serverless.yml`, params; `serverless print --stage local` needs no AWS
- [x] 5.3 The `ApiRole` and `RelayRole` do not reach the provisioning executor, the layers or the database secrets — the roles name only KMS, SSM, SQS, SES and SNS actions, no IAM, CloudFormation, S3 or STS

## 6. Docs

- [x] 6.1 Update `CC_SUIT_ADMIN/CLAUDE.md` and `docs/deploy.md` (modes, the topic, the KMS keys, what to check in AWS) and `CC_SUIT_SPECS/docs/pos-platform/02-technical-architecture.md` — `CLAUDE.md`, `docs/deploy.md`, `docs/dev-environment.md` and the architecture doc updated

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Review the tests that mention `assertLocalAdapters`, `composeLambdaRuntime`, `ADAPTERS=local` and `params.default.yml` `adapters: aws`, and update them to the two modes — `runtime.test.ts`, `compose-worker.test.ts` and two assertions of `serverless-config.test.ts` updated to the two modes

## 8. Step N+1: Run Unit Tests and Verify Database State (MANDATORY)

- [x] 8.1 Agent runs targeted tests, then `npm run test:unit` and `npm run test:db`, with the database row counts before and after, and writes `reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` — unit 103 suites / 1164 tests, db 59 / 629, row counts identical; `reports/2026-12-12-step-8-unit-test-and-db-verification.md`

## 9. Step N+2: Manual Endpoint Testing with curl (MANDATORY)

- [x] 9.1 Agent runs the local runtime (`npm run dev`) and calls the endpoints that use the key store, the mailbox and the events with curl, to show the local mode is unchanged; the AWS mode cannot be called here (no credentials) and the report says so; `reports/YYYY-MM-DD-step-9-curl-endpoint-testing.md` — local runtime unchanged, all calls as expected; the AWS mode is not callable here; `reports/2026-12-12-step-9-curl-endpoint-testing.md`

## 10. Step N+3: E2E Testing (MANDATORY if applicable)

- [x] 10.1 Agent runs the Playwright suite of `CC_SUIT_ADMIN/frontend` against the local runtime; `reports/YYYY-MM-DD-step-10-e2e-browser-verification.md` — Playwright 22 of 22 (after installing the browser of this Playwright version); `reports/2026-12-12-step-10-e2e-browser-verification.md`

## 11. Verification in AWS (the owner, after a deploy; blocked until then)

- [ ] 11.1 `GET /.well-known/jwks.json` returns one key and KMS shows one key with its alias
- [ ] 11.2 Sign in from the console of QA, then check the token against the JWKS
- [ ] 11.3 Rotate the keys and check the JWKS lists two keys and the new one signs
- [ ] 11.4 Run `k1Relay` once with an event pending and check the message in the topic (a subscription from a test queue)

## 12. TLS to the database and a readable failure (found in the first run in AWS, 2026-12-12: `api: invocation failed (SequelizeConnectionError)`; design D11)

The checks of group 11 need this group deployed first.

- [x] 12.1 Failing tests: `serverless-config.test.ts` (the four functions get `PGSSLMODE: ${param:dbSslMode}`, the three zip functions `NODE_EXTRA_CA_CERTS`, defaults and local params), a test of the worker Dockerfile (bundle copied, `NODE_EXTRA_CA_CERTS` set), `src/db/tls-environment.db.test.ts` (the pool honors `PGSSLMODE=require`), `src/handlers/error-kind.test.ts` and the log lines of `api.test.ts` — tests red first (10 failing); `tls-environment.db.test.ts` passed at once because it characterizes what node-postgres already does with `PGSSLMODE`
- [x] 12.2 Implement: environment in `serverless.yml`, `dbSslMode` in the params, the bundle in the Dockerfile, `errorKind` used by the API handler; unit, db, lint, typecheck, check:secrets green — `PGSSLMODE` and `NODE_EXTRA_CA_CERTS` per function, `dbSslMode` in the params, the RDS bundle in the worker image, `errorKind` in the API and relay logs
- [x] 12.3 Docs: `docs/deploy.md` and `CLAUDE.md` (TLS, what to do if the certificate is not trusted) — `docs/deploy.md` and `CLAUDE.md`

