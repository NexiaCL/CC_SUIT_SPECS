# Design: Serverless Framework v3 alignment of the three backends

Sources: `factory/jobs/003-pos-platform-discovery/answers.md` (decisions round 6, binding), the repos as
inspected read-only on 2026-12-03 (`CC_SUIT_MAESTRA/serverless.yml`, `src/handlers/*`, `src/http/*`;
`CC_SUIT_ADMIN/src/app/routes.ts`, `src/http/*`, `scripts/relay-once.ts`; `CC_SUIT_TENANT_ADMIN/src/app/routes.ts`,
`src/http/*`, `src/k1/handle-k1-batch.ts`, `scripts/*`), their `docs/api.md` and
`CC_SUIT_MAESTRA/openapi/master.v1.yaml`.

## Context

The three unit backends already separate handlers from transport: a framework-free `Router` over a route
table (`Route { method, pattern, handler }`), handlers that take an `ApiRequest` and return an `ApiResponse`,
and a small `node:http` server for local runs and curl checks. That separation is what makes a thin Lambda
adapter possible. MAESTRA has gone furthest (`src/handlers/api.ts`, `api-adapter.ts`, `consumer.ts`,
`store-events.ts`, `profile-load.ts` and `serverless-config.test.ts`). ADMIN and TENANT_ADMIN have a route table and
local commands but no Lambda entry point.

The rule from round 6: Serverless Framework `^3.40.0`, `frameworkVersion: '3'`, Lambda `nodejs22.x`,
`node:http` only as a local harness calling the same handlers.

## Goals / Non-Goals

**Goals**

- Each backend packages with `npx serverless package --stage local` on a laptop with no AWS credentials.
- Each backend has one `api` Lambda whose `httpApi` events equal its route table, enforced by a test.
- Every queue consumer, relay and scheduled cleanup the code has is a Lambda handler declared in
  `serverless.yml`.
- The local server and the Lambda run the same code path from the event inward.
- Three builders can work on the three repos at the same time, with no shared file between them.

**Non-Goals** (see open questions)

- Deploying to AWS, IAM roles, VPC, RDS Proxy, queues, topics, buckets, alarms, custom domains, authorizers.
- The real AWS adapters behind ports (see D9).
- Changing any route, body, status code or business rule.

## Decisions

### D1. Serverless Framework 3.40 conventions (and what v4 syntax must go)

- `frameworkVersion: '3'` and `devDependencies.serverless: "^3.40.0"` (the exact range string, tested).
  The npm package installs a local CLI, run with `npx serverless` and not a global one.
- Stage-specific values use the **top-level `params` map** (`params: default:`, `params: local:`,
  `params: dev:`), which v3 supports. The `stages:` key and the v4 `serverless login` flow are v4 only and
  must not appear.
- The stage in expressions is `${sls:stage}`. `provider.stage` defaults to `${opt:stage, 'dev'}`.
- No `org`, `app` or `dashboard` key (the v3 dashboard prompts for login). Telemetry stays off in the
  recorded run with `SLS_TELEMETRY_DISABLED=1`, which is an environment setting and not a file change.
- `${ssm:...}` is resolved when the framework **reads the file** (package time included), and needs
  credentials. Therefore secrets are referenced only inside `params.<stage>` of stages other than `local`
  (D5). Assumption to prove in the package task: v3 resolves only the selected stage's `params` entry, so an
  `${ssm:}` under `params.dev` is not resolved for `--stage local`. If it is, the fallback is a conditional
  include (`${file(./serverless/params.${sls:stage}.yml)}`) with one file per stage. **Result of job 019 (TENANT_ADMIN,
  Serverless 3.40.0): the assumption is false.** v3 resolved every `params` entry it loaded and failed `--stage local`
  without credentials on the `${ssm:}` of `params.dev`; the fallback (one file per stage under `serverless/`) is in use
  in TENANT_ADMIN and passes. Also, v3 spells the SQS option `functionResponseType` (singular) and the CORS option
  `exposedResponseHeaders`; the plural and `exposedHeaders` are ignored with a warning. The config test fails
  if any `${ssm:` appears outside a non-local `params` entry.

### D2. One Lambda per API

Each repo exposes one `api` function that owns every `httpApi` event of that repo, as MAESTRA does. This is
what the instruction calls "one Lambda per API". Consequences:

- A cold start builds the whole runtime once (pools, key service) and keeps it in module state.
- The handler memoises the **promise** of the runtime, and clears it when it rejects, so a failed start is
  retried by the next invocation instead of failing forever (scenario in the adapter spec).
- ADMIN's routes use different database roles (`databaseRole: 'platform' | 'tenant' | 'none'`). The one Lambda
  holds both pools, as the dev server already does, and the wiring guard test
  (`src/app/role-wiring.test.ts`) keeps the role per route. A split by role would not reduce the code and is
  deferred (open question OQ-SA4).
- `/device/v1/enrolments` (TENANT_ADMIN) and `/k1/*`, `/.well-known/*`, `/auth/*` (ADMIN) stay in `api`. They
  are unauthenticated or service-authenticated at the application level; authorizers are not used (the
  routers verify tokens themselves, as today).

### D3. The adapter

One module per repo, `src/handlers/http-api-adapter.ts`, with two pure functions and no I/O:
`toApiRequest(event)` and `toHttpApiResult(response)`. The handler (`src/handlers/api.ts`) is
`async (event) => toHttpApiResult(await router.handle(toApiRequest(event)))` plus the lazily built runtime.

Mapping (payload format 2.0, type `APIGatewayProxyEventV2` of `aws-lambda` types, as a devDependency
`@types/aws-lambda`, no runtime dependency):

| Event field | ApiRequest field | Notes |
|---|---|---|
| `requestContext.http.method` | `method` | upper case |
| `rawPath` | `path` | The stage prefix is not part of `rawPath` for the `$default` stage. A test uses a path with an encoded segment and checks it reaches the router unchanged (the router decodes). |
| `queryStringParameters` | `query` | `undefined` values dropped. For a repeated key API Gateway sends one comma-joined value; routes today take one value. |
| `headers` | `headers` | keys lower-cased (API Gateway already lowers them; the adapter does not rely on it) |
| `cookies` | not mapped | no route reads a cookie |
| `body`, `isBase64Encoded` | `body` | base64 decoded to UTF-8 text first |
| `requestContext.http.sourceIp` | `remoteAddress` (TENANT_ADMIN only) | the caller address as API Gateway saw it. `x-forwarded-for` is never read. This answers OQ-T4 of `pos-tenant-admin-terminal-registry` for the AWS runtime |

Body handling differs by repo, because the routers differ today:

- MAESTRA routers take the body as text (`parseBody(request, schema)`); the adapter passes text, as it does.
- ADMIN and TENANT_ADMIN routers take a parsed JSON value (`body: unknown`, `null` when absent), and the
  1 MiB limit, the `INVALID_JSON` (400) and `PAYLOAD_TOO_LARGE` (413) answers live in `src/http/server.ts`
  today. **That logic moves into `src/http/body.ts`** (`parseJsonBody(raw: Buffer | string, maxBytes)`,
  throwing the existing error shapes) and is called by both the adapter and the harness, so the behaviour
  is defined once. The existing server tests (`server.db.test.ts`, `store-routes.db.test.ts`,
  `terminal-routes.db.test.ts`) must keep passing without edits to their expectations.

Response mapping: `statusCode`, the same default headers the harness sends today (`content-type:
application/json; charset=utf-8`, `cache-control: no-store`, `x-content-type-options: nosniff`, then
`response.headers`, which win), `body` as `JSON.stringify(response.body)` or `''` when there is no body. A
`deferred` function (TENANT_ADMIN `ApiResponse.deferred`, design D8 of the terminal registry) is awaited by the Lambda
handler **before** it returns, because Lambda may freeze after the return. This lengthens the answer by the
deferred work in the one case that uses it (expired PIN audit), which weakens the "same cost for an unknown
and an expired PIN" property of the enrolment route on AWS. Recorded as OQ-SA2 for the security reviewer;
the default is correctness of the audit write over timing parity, with the exchange bounded by the
existing per-source rate limits.

The adapter test uses fixtures of real events (a `GET` with query, a `POST` with JSON, a `POST` base64, an
unknown path, a method not allowed, a 413 body, a response with extra headers) and the real router with fake
deps, with no database.

### D4. Handler inventory (what the code has today)

| Repo | Function | Handler path (in `dist/`) | Event | Wraps |
|---|---|---|---|---|
| MAESTRA | `api` | `dist/src/handlers/api.handler` | httpApi per route (32 events on 2026-12-03: 2 store routes and 30 catalogue routes) | `createApi` router (exists) |
| MAESTRA | `eventConsumer` | `dist/src/handlers/store-events.handler` | `sqs` with `ReportBatchItemFailures` | `createSqsHandler` (exists) |
| MAESTRA | `profileLoad` | `dist/src/handlers/profile-load.handler` | none (invoke only) | `loadProfile` (exists in `src/handlers/profile-load.ts`, not declared yet) |
| ADMIN | `api` | `dist/src/handlers/api.handler` | httpApi per route of `ALL_ROUTES` | `Router` over `ALL_ROUTES` |
| ADMIN | `k1Relay` | `dist/src/handlers/relay.handler` | `schedule: rate(1 minute)` | `publishPending(deps, batchSize)` via `runRelayCommand` logic |
| TENANT_ADMIN | `api` | `dist/src/handlers/api.handler` | httpApi per route of `ALL_ROUTES` | `Router` over `ALL_ROUTES` |
| TENANT_ADMIN | `k3Relay` | `dist/src/handlers/relay.handler` | `schedule: rate(1 minute)` | `publishPending` of `src/events/relay.ts` |
| TENANT_ADMIN | `k1Consumer` | `dist/src/handlers/k1-consumer.handler` | `sqs` with `ReportBatchItemFailures` | `handleK1Batch` (already shaped as an SQS partial-batch handler) |
| TENANT_ADMIN | `enrolmentCleanup` | `dist/src/handlers/enrolment-cleanup.handler` | `schedule: rate(1 day)` | `cleanup` of `src/terminals/enrolment/cleanup.ts` |

Not deployed as functions, kept as operator commands: `bootstrap-platform-user` (ADMIN, needs an
interactive secret), `k3:replay` (TENANT_ADMIN, operator tool with a range), `seed:units` and `profile:load`
(MAESTRA CLI; `profile:load` is also the `profileLoad` function), `consume:local` and `simulate`
(MAESTRA, local only). Schedules are working values (OQ-SA5). A relay handler returns the batch counts and
does not throw on an empty batch. ADMIN's mailbox, key store and event publisher are ports with local adapters
only (see D9).

Handler files are thin: they build the runtime once (module state), call the existing function and map the
result. The existing command classes (`runRelayCommand`, `runCleanupCommand`) are reused so the Lambda and the
CLI print and count the same way.

### D5. Parameters and the local stage

```yaml
# shape only; the builder writes the real file per repo
service: cc-suit-tenant-admin
frameworkVersion: '3'
provider:
  name: aws
  runtime: nodejs22.x
  region: ${opt:region, 'us-east-1'}
  stage: ${opt:stage, 'dev'}
  timeout: 15            # HTTP API integration limit is 30 s (working value, OQ-SA5)
  memorySize: 512        # working value
  httpApi:
    cors: { allowedOrigins: ${param:corsAllowedOrigins}, allowedMethods: [...], allowedHeaders: [...], maxAge: 600 }
  environment:
    DB_HOST: ${param:dbHost}
params:
  local:
    dbHost: 127.0.0.1
    dbPassword: local-placeholder        # not a secret: the local compose database
    corsAllowedOrigins: ['http://localhost:4200']   # per repo, see the table below
  dev:
    dbPassword: ${ssm:/cc-suit/tenant-admin/dev/db-app-password}
  default:
    corsAllowedOrigins: []               # a real stage must set its console origin, see test
```

Local console origins per repo (the consoles are `pos-tenant-admin-console-web` on 4200, `pos-admin-console-web` on 4201, `pos-master-catalogue-web` on 4202):

| Repo | `params.local.corsAllowedOrigins` | Why |
|---|---|---|
| MAESTRA | `http://localhost:4202` | The catalogue console calls the master |
| ADMIN | `http://localhost:4200`, `http://localhost:4201`, `http://localhost:4202` | The platform console calls it, and the tenant and catalogue consoles sign in and refresh against it |
| TENANT_ADMIN | `http://localhost:4200` | The tenant console |

Rules checked by the config test:

- No `${ssm:` and no `${aws:` (account id lookups need credentials) anywhere except in `params.<stage>` of
  a stage that is not `local`.
- The `local` stage defines every parameter the file references (`${param:x}` for every `x`), so the local
  package run cannot ask for a missing value.
- Placeholders in `params.local` are the same values as `.env.example` (no real secret in the file; the
  repo's `check:secrets` script keeps passing).
- A stage other than `local` that leaves `corsAllowedOrigins` empty is allowed to package but the test
  `cors origins are explicit` fails if any stage contains `'*'` together with `Authorization` in
  `allowedHeaders`.

### D6. Build output: keep `tsc`, do not add esbuild

The repos already build with `tsc -p tsconfig.build.json` into `dist/` (rootDir `.`, so handlers land in
`dist/src/handlers/`; MAESTRA's handler paths already assume it). Compare:

| Option | For | Against |
|---|---|---|
| `tsc` to `dist/` (chosen) | Zero new dependency; handler paths already used; same output the local `dev` script runs; source maps off | Larger artifact because `node_modules` production dependencies ship unbundled (`pg`, `zod` only, small) |
| `serverless-esbuild` plugin | Smaller, faster cold start, tree-shaking | A plugin pinned to v3, a second compiler config, path rewrites, and the handler path no longer points at the tested `dist` |

Revisit only if the cold start measured on AWS is a problem (OQ-SA3). The handler path is
`dist/src/handlers/<file>.<export>`. The check `npm run check:package` (D8) builds and verifies every handler
path against `dist`.

### D7. Package contents

`package.patterns` keeps the artifact small and free of secrets: include `dist/src/**` and `dist/package.json`
if present, exclude `**/*.test.js`, `web/**`, `.local/**`, `db/**`, `docs/**`, `reports/**`, `.env*`, `src/**`,
`tests/**`, `test-support/**`. Production `node_modules` are added by the framework (`excludeDevDependencies`
default). Because include and exclude order in v3 is subtle, the package-content test **opens the produced
zip** (`.serverless/<service>.zip`) and asserts: the handler files are present, `node_modules/pg` and
`node_modules/zod` are present, and none of `web/`, `.env`, `.local/`, `src/*.ts`, a `*.test.js` is present.
The artifact is never committed (`.serverless/` is in `.gitignore`; the build task adds it if missing).

### D8. The tests (in order of cost)

1. **Config test** `src/handlers/serverless-config.test.ts` (extends the MAESTRA one; new in ADMIN and
   TENANT_ADMIN). Parses `serverless.yml` with the `yaml` devDependency and reads `package.json`:
   `frameworkVersion === '3'`; `devDependencies.serverless === '^3.40.0'`; `provider.runtime ===
   'nodejs22.x'`; route parity both ways (set equality of `METHOD /path` after converting `{id}` to `:id`,
   with duplicates reported); no `DELETE` route unless the router has one (ADMIN's type allows it); every
   `functions.*.handler` maps to `src/<path>.ts` that exports the named function; no function other than
   `api` has an `httpApi` event; every SQS event has `ReportBatchItemFailures`; no `${ssm:` outside non-local
   `params`; the local stage defines every `${param:}` used.
2. **Adapter unit test** `src/handlers/http-api-adapter.test.ts` (D3).
3. **Handler tests** with fakes: the `api` handler through a fake router, the memoised-start retry, each
   relay and consumer handler with fake ports.
4. **Build check** `scripts/check-handlers-built.mjs`, run as `npm run check:package` after `npm run build`:
   every handler path resolves to `dist/<file>.js` and `require()` of it exposes the named function without
   running the runtime (handlers build the runtime lazily, so requiring them needs no database).
5. **Package test** (D7), run by the same script after `npx serverless package --stage local`.
6. **Parity guard for future routes**: when `pos-tenant-admin-fleet-dashboard` adds routes, test 1 fails
   until the `httpApi` events are added. That is the intended behaviour and is written in each repo's
   `CLAUDE.md` by the documentation task.

How the `httpApi` list is written: **checked, with a generator for the first draft**. A script
`scripts/print-http-api-events.ts` prints the YAML block for a route table; the builder uses it once and
the test enforces it afterwards. A permanently generated file would need a build step before every
`serverless` command and hides the file the reviewers read.

### D9. Deployable is not deployed (what stays local)

The runtimes of ADMIN and TENANT_ADMIN use local adapters (`FileKeyStore`, `FileMailboxSender`,
`JsonLinesEventPublisher`, `StaticServiceCallerAuthenticator`, `DevCredentialIssuer`, files for the K1/K3
event streams). A Lambda on the file system cannot keep a key or an event log. This change declares and
tests the Lambda functions and keeps the composition behind one function per repo
(`composeLambdaRuntime(env)` in `src/handlers/runtime.ts`) that today returns the local adapters when
`ADAPTERS=local` and **throws a clear configuration error otherwise** (fail closed, no silent fallback to
files on AWS). The AWS adapters (KMS or Secrets Manager key store, SES mail, SNS or SQS publisher and
consumer wiring, device credential issuer) are the later "AWS adapters" change named in
`pos-admin-tenant-lifecycle` D1. Without them `serverless package` and `serverless invoke local` work, and
`serverless deploy` is not expected to produce a working system (OQ-SA1).

### D10. The `node:http` server as a harness

`src/http/server.ts` stays, documented as a development harness. Its handler builds an
`APIGatewayProxyEventV2` from the `IncomingMessage` (path, query, headers, base64 for a non-UTF-8 body,
`requestContext.http.method` and `sourceIp`) and calls the same exported `handler` of `src/handlers/api.ts`
through a small function. `createHttpServer(handler)` is the new signature. MAESTRA's `server.ts` is
changed the same way (it currently has its own mapping). A test proves the harness and the handler answer a
fixed request set identically (status, headers, body), so the two cannot drift. `npm run dev` keeps working.
The `scripts/dev-server.ts` of each repo imports the handler instead of the router.

### D11. Mandatory steps adapted

This change has HTTP behaviour but no UI. Step "Manual endpoint testing with curl" is applicable and the agent
executes it against the harness, plus `npx serverless invoke local -f api --path <event.json> --stage local`
for events (no AWS needed). E2E with Playwright is N/A (no UI). The `serverless package --stage local` run is
a task of its own and its output is recorded in the report. Reports go in
`openspec/changes/pos-serverless-v3-alignment/reports/`.

### D12. Parallel work

Task groups M (MAESTRA), A (ADMIN) and T (TENANT_ADMIN) touch only their repo and share no file. Each group
is self-contained, in the same order, and ends with its own mandatory steps. The only cross-repo work is the
final group X (record and validation), done after the three groups finish.

## Relation to other changes and to legacy changes

- `pos-master-tenant-store-registry` D1 and `pos-master-catalog-core` set `frameworkVersion: '4'`. This
  change replaces that value and nothing else in the file's intent.
- `pos-admin-tenant-lifecycle` D1 and `pos-tenant-admin-store-registry` D1 and OQ-S9 deferred serverless
  packaging; this change is that packaging, minus the AWS adapters (D9).
- `pos-tenant-admin-fleet-dashboard` adds `/k9/v1/*` and `/v1/fleet/*` routes (branch `factory/014-...`, not
  merged to `main` on 2026-12-03). When it merges, the parity test requires their events. Merge order is free
  because the test only compares what exists on the branch.
- Legacy changes (`tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`,
  `pos-punto-de-venta`) are archived (round 4). This change shares nothing with the old suite's
  `16-CC_SUITE_SERVICES` monorepo layers. Whether the new units later adopt its shared layers is OQ-SA6.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Serverless v3 resolves `${ssm:}` for stages other than `local` at package time | The package task records the real run; fallback in D1 (one params file per stage) |
| Serverless 3.40 and Node 22 tooling warnings | Record them; the runtime `nodejs22.x` is a Lambda setting, not the CLI's Node |
| Route list drifts from `httpApi` events | Two-way parity test in `npm run test:unit` |
| Moving body parsing out of `server.ts` changes status codes | Existing server tests must pass unchanged, new adapter tests assert 400/413 |
| Awaiting `deferred` changes timing of the enrolment route | OQ-SA2, rate limits, security review |
| Memoised runtime keeps a stale key set | The runtimes already cache with TTL (`jwksMaxAgeSeconds`); no new cache |
| CORS misconfigured allows any origin | Origins are a parameter per stage, a test rejects `*` with `Authorization` |
| Lambda concurrency exhausts PostgreSQL connections | Pool size 1 to 2 per container is a configuration value; RDS Proxy is infrastructure (OQ-SA1) |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-SA1 | Infrastructure (queues, topics, VPC, RDS Proxy, IAM, domains): which change and which tool (Serverless `resources`, Terraform, CDK)? | Not in this change. The SQS ARN and the DB settings are parameters |
| OQ-SA2 | Await `deferred` before returning on Lambda (default) or move the expired-PIN audit to a queue to keep timing parity? | Await it. Security reviewer decides |
| OQ-SA3 | `tsc` unbundled or `serverless-esbuild` once cold starts are measured | `tsc` |
| OQ-SA4 | Split ADMIN's `api` by database role (platform staff, tenant, service) | One function |
| OQ-SA5 | Timeout, memory and schedule values | 15 s, 512 MB, relay every minute, cleanup daily. Working values |
| OQ-SA6 | Adopt the old suite's shared Lambda layers? | No (built from zero) |
| OQ-SA7 | Should `k3:replay` become an invoke-only function? | No, operator CLI |
| OQ-SA8 | Does `serverless package --stage local` stay free of AWS calls on v3.40.x with `params`? | To be proven by tasks M8.3, A8.3, T8.3; the fallback is in D1 |
| OQ-SA9 | The user said "one Lambda per API". Is one Lambda per repo the intended granularity, or one per route group? | One per repo, as MAESTRA already is |
| OQ-SA10 | Keep `provider.runtime: nodejs22.x` although Serverless 3.40 prints a schema warning that omits it? | Yes, keep `nodejs22.x` and accept the warning (decided in `pos-phase1-closeout` D3, 2026-12-09). Reason: packaging succeeds, the rendered template holds `nodejs22.x`, and every Phase 2 service is specified on Node.js 22. UNCONFIRMED: that AWS Lambda supports Node.js 22 (no source id in `sources.md`). Revisit when a sandbox `serverless deploy` of one service runs, which must happen before any non-local stage |
