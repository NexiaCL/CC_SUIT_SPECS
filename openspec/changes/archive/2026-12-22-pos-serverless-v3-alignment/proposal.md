# Serverless Framework v3 Alignment of the Three Backends

## Why

Decisions round 6 of `factory/jobs/003-pos-platform-discovery/answers.md` (2026-12-03) make two stack
rules mandatory. All backend services are Serverless Framework **^3.40.0** (`frameworkVersion: '3'`,
devDependency `serverless@^3.40.0`) on AWS Lambda `nodejs22.x`. The `node:http` servers are allowed only as
local development harnesses that call the same handlers; the deployable entry points are Lambda handlers
declared in `serverless.yml`.

The audit of 2026-12-03 found three non-compliant backends:

| Repo | State today |
|---|---|
| `CC_SUIT_MAESTRA` | Has `serverless.yml`, an `api` Lambda with one `httpApi` event per route, an SQS consumer, an adapter and a config test. `frameworkVersion` is `'4'` and `serverless` is not a devDependency. The local `node:http` server (`src/http/server.ts`) has its own request mapping, not the Lambda adapter. `profile-load` handler exists but is not declared. |
| `CC_SUIT_ADMIN` | No `serverless.yml`, no Lambda handler. Router table `ALL_ROUTES` (`src/app/routes.ts`), `node:http` server, relay command (`scripts/relay-once.ts`). |
| `CC_SUIT_TENANT_ADMIN` | No `serverless.yml`, no Lambda handler. Router table `ALL_ROUTES` (`src/app/routes.ts`), `node:http` server, K3 relay, K1 consumer (`handleK1Batch`), enrolment cleanup command. |

This change brings the three repos to the same shape, with one test that fails when a route and an `httpApi`
event drift apart.

**It supersedes the `frameworkVersion: '4'` of `CC_SUIT_MAESTRA/serverless.yml`** (written by
`pos-master-tenant-store-registry` design D1 and extended by `pos-master-catalog-core`). The other contents
of that file (function names, paths, SQS settings) are kept.

## What Changes

For each of `CC_SUIT_MAESTRA`, `CC_SUIT_ADMIN`, `CC_SUIT_TENANT_ADMIN`:

- `serverless.yml` with `frameworkVersion: '3'`, provider `aws`, runtime `nodejs22.x`, and `package.json`
  devDependency `serverless` with the exact range `^3.40.0`.
- **One Lambda per API** (`api`) with one `httpApi` event for every route of the router table, and no event
  for a route that does not exist. A test compares both lists in both directions.
- **Lambda handlers for the queue consumers and relays** the code already has: SQS consumers and scheduled
  relays and cleanups (list in `design.md` D4). Each is a thin function over the existing logic.
- **A thin API Gateway v2 (payload 2.0) event adapter** in `src/handlers/` that maps `APIGatewayProxyEventV2`
  to the existing `ApiRequest`, calls the existing router and maps the `ApiResponse` back. No business logic
  is copied. The `node:http` server becomes a harness that builds the same event and calls the same Lambda
  handler.
- **Stage parameters** (`params`): stage `local` resolves with fixed local values and no `${ssm:...}`, so
  `npx serverless package --stage local` works with no AWS credentials. Other stages read secrets from
  SSM Parameter Store.
- **Build output**: `tsc` (`tsconfig.build.json`, `dist/`) stays the build. Handler paths point into
  `dist/src/handlers/`. A check proves each handler path exists in the build and exports a function.
- **CORS** on the HTTP API for the browser consoles of `pos-tenant-admin-console-web`,
  `pos-admin-console-web` and `pos-master-catalogue-web` (none of the three backends sends CORS headers
  today).
- **Tests**: a config test (framework version, package range, route parity both ways, handler paths), an
  adapter unit test (event to router and back: headers, query, body, base64, status), a package-content test,
  and a task that runs `npx serverless package --stage local` and records the output.
- The three repos are independent task groups so three builders can run in parallel.

Not in this change: the AWS account, IAM, VPC and RDS Proxy resources, deployment (`serverless deploy`),
the real AWS adapters behind ports (key store, mail sender, event publisher, queue publisher), any
infrastructure for queues (the SQS ARN is a parameter), and any front end. `CC_SUIT_POS` has no backend
here (its Signing Module and branch server are a later change).

## Capabilities

### New Capabilities

- `serverless-v3-packaging`: framework version, dependency range, runtime, stage parameters, package
  contents, build output and handler paths, CORS, the config test and the local package run.
- `http-api-lambda-adapter`: the thin event adapter, the one-Lambda-per-API rule, route parity with the
  router table, and the `node:http` harness.
- `event-and-scheduled-handlers`: Lambda handlers for queue consumers, relays and cleanups.

### Modified Capabilities

None. No main spec exists for the earlier changes yet (they are not archived). The effect on
`pos-master-tenant-store-registry` (D1: `frameworkVersion: '4'`), `pos-admin-tenant-lifecycle` (D1: serverless
packaging later) and `pos-tenant-admin-store-registry` (D1 and OQ-S9: serverless packaging later) is
recorded in `design.md` "Relation to other changes".

## Impact

- **Target repos**: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`), `../CC_SUIT_ADMIN` (`cc-admin-agent`),
  `../CC_SUIT_TENANT_ADMIN` (`cc-tenant-admin-agent`). Branch `main`; feature branch
  `feature/pos-serverless-v3-alignment` in each repo.
- **Depends on**: merged `pos-platform-dev-environment`, `pos-master-catalog-core`,
  `pos-master-tenant-store-registry`, `pos-admin-tenant-lifecycle`, `pos-tenant-admin-store-registry`,
  `pos-tenant-admin-terminal-registry`. The route table of each repo as merged on `main` on the day the
  change is applied is the source of truth; the parity test keeps it so.
- **Depended on by**: the three web changes (CORS, base URLs), `pos-tenant-admin-fleet-dashboard` (its
  `/k9` and `/v1/fleet` routes join the router table; the parity test then forces their `httpApi` events),
  every later deployment change. Roadmap: this change goes **before** further increments (see
  `docs/pos-platform/04-roadmap.md`).
- **Shared files**: this change does not touch the byte-identical shared files of
  `scripts/check-shared-drift.sh` (`jest.config.base.cjs`, `eslint.config.mjs`, `tsconfig.base.json`,
  `scripts/check-*.{mjs,sh}`, `.githooks`, tenant-isolation harness).
- **Data**: none. No Liquibase changeset.
- **Contracts**: no K-contract changes. HTTP behaviour is unchanged; CORS headers are added.
