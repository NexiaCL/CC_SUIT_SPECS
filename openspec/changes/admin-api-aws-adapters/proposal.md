## Why

The `api` and `k1Relay` functions deployed by `admin-backend-serverless-deploy` cannot start in AWS: `createRuntime` only builds the local adapters (key
files, mailbox files, a JSON-lines events file) and `assertLocalAdapters` refuses anything but `ADAPTERS=local`. The stage params say `adapters: aws`,
so every request to `https://admin-api-qa.nexia.cl` ends in `api: ADAPTERS must be "local": the AWS adapters are not implemented yet`. The owner needs the
API running in AWS to review the console against it. The provisioning worker already has its AWS composition; the API does not (open since design D9 and
OQ-SA1 of `pos-serverless-v3-alignment`).

## What Changes

- A second composition of the API runtime, `createAwsRuntime`, and of the relay runtime, `createAwsRelayRuntime`, used by the Lambda handlers when `ADAPTERS=aws`.
  The local composition stays for `npm run dev` and `relay:once`; the Lambda entry points accept only `aws`, so no file adapter can be reached in a deployed stage.
- **New `KmsKeyStore`** (port `KeyStore`): the issuer signing key lives in AWS KMS (asymmetric RSA 2048, RS256); the private key never leaves KMS.
- **New `SnsEventPublisher`** (port `EventPublisher`): the relay publishes the K1 envelopes to an SNS FIFO topic, ordered per tenant, deduplicated by `event_id`.
- Reuse of the adapters the worker already has: SES invitations, SQS run queue, SSM database catalogue. The K1 service key stays the static key read from SSM
  (the IAM-signed pull remains OQ-A5).
- Configuration in `aws` mode needs no file path; the three new settings are the topic ARN and the existing queue, sender and region.
- Infrastructure: the FIFO topic and its SSM parameter in `template-qa.yml`, one least-privilege role for `api` and one for `k1Relay` in `serverless.yml`, and the
  parameters in `params.qa.yml`.
- **BREAKING** (inside the admin backend only): `composeLambdaRuntime` and `composeRelayRuntime` stop accepting `local`; a Lambda started with `local` fails closed.

## Capabilities

### New Capabilities
- `admin-api-aws-runtime`: the AWS composition of the API and relay runtimes, the guard of the adapter modes, the settings and the per-function permissions.
- `admin-issuer-key-custody`: the issuer signing key held in KMS, how a key pair is created, how a token is signed and how the public key is published.
- `admin-k1-event-delivery`: the delivery of the K1 events to an SNS FIFO topic, with per-tenant order and deduplication.

### Modified Capabilities
<!-- None: the main specs of the admin unit do not exist yet; the behavior of the ports does not change. -->

## Impact

- Code (`CC_SUIT_ADMIN/backend`): `src/app/compose*.ts`, `src/handlers/runtime.ts`, `src/config/index.ts`, two new adapters under `src/adapters/aws/`, `serverless.yml`,
  `serverless/params.*.yml`, `cloudformation/template-qa.yml`.
- AWS: one KMS key per signing key (about USD 1 a month each, plus USD 0.03 per 10,000 signatures), one SNS FIFO topic (no idle cost), IAM roles.
- Not in this change: IAM-signed pull of the K1 endpoint (OQ-A5), the customer-side services (OQ-14 of `tenant-provisioning-automation`), a private network for production.
