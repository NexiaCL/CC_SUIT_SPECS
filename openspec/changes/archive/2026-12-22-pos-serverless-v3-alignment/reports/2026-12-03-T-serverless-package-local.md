# T: `serverless package --stage local` (CC_SUIT_TENANT_ADMIN)

Change `pos-serverless-v3-alignment`, group T, tasks T8.1 to T8.6. Run on 2026-12-03 in the worktree
`.factory-worktrees/019-serverless-v3-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/019-serverless-v3-tenant-admin`.

## Commands

```
rm -rf dist .serverless
env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE \
    AWS_SHARED_CREDENTIALS_FILE=/dev/null AWS_CONFIG_FILE=/dev/null SLS_TELEMETRY_DISABLED=1 \
    sh -c 'npm run build && npx serverless package --stage local'
```

`~/.aws/credentials` exists on this machine, so the two `AWS_*_FILE` variables point at `/dev/null` as well as
unsetting the four credential variables. Node 22.22.3 (nvm), no network restriction.

## Output (whole, not edited)

```

> cc-suit-tenant-admin@0.1.0 build
> tsc -p tsconfig.build.json


Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation

Packaging cc-suit-tenant-admin for stage local (us-east-1)

✔ Service packaged (31s)

1 deprecation found: run 'serverless doctor' for more details
```

Exit code: **0**

Framework version line (`npx serverless --version`, same environment):

```
Framework Core: 3.40.0 (local)
Plugin: 7.2.3
SDK: 4.5.1
```

The `Invalid configuration` warning is the CLI's own schema list: Serverless 3.40.0 does not list `nodejs22.x`
among its known runtimes, but it writes `"Runtime": "nodejs22.x"` in the template (4 functions) and exits 0.

## Artifact

- `.serverless/cc-suit-tenant-admin.zip`: 2195371 bytes (2.09 MiB), 1113 files.
- `.serverless/cloudformation-template-create-stack.json`, `cloudformation-template-update-stack.json`, `serverless-state.json` written.
- `.serverless/` is in `.gitignore`; `git status` after the run shows no `.serverless` entry.

`unzip -l` summary (top level and first folder of `dist` and `node_modules`):

```
  840 node_modules/zod
  135 dist/src
   40 node_modules/pg-protocol
   20 node_modules/pg
   13 node_modules/pg-cloudflare
   13 node_modules/pg-types
    7 node_modules/xtend
    6 node_modules/pg-connection-string
    6 node_modules/split2
    5 node_modules/pg-pool
    5 node_modules/postgres-array
    5 node_modules/postgres-interval
    4 node_modules/pg-int8
    4 node_modules/pgpass
...
7325956                     1113 files
```

Handlers in the zip: dist/src/handlers/api.js, dist/src/handlers/enrolment-cleanup.js, dist/src/handlers/http-api-adapter.js, dist/src/handlers/k1-consumer.js, dist/src/handlers/once.js, dist/src/handlers/relay.js, dist/src/handlers/runtime.js.
Nothing under `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/`, `test-support/`, `contracts/`, `events/`,
`serverless/`, `dist/scripts/`; no `.env*`, no `*.test.js`, no key or certificate file, no development dependency.
`src/handlers/package-content.test.ts` ran against this zip: 18 passed.
`npm run check:package`: `check-handlers-built: ok, 4 handler(s) built`.

## Function list and route count (`npx serverless print --stage local`, template inspected)

| Function | Handler | Event |
|---|---|---|
| `api` | `dist/src/handlers/api.handler` | 24 `httpApi` events |
| `k3Relay` | `dist/src/handlers/relay.handler` | schedule `rate(1 minute)`, rule `DISABLED` for `local` |
| `k1Consumer` | `dist/src/handlers/k1-consumer.handler` | SQS, `BatchSize` 10, `FunctionResponseTypes: [ReportBatchItemFailures]` |
| `enrolmentCleanup` | `dist/src/handlers/enrolment-cleanup.handler` | schedule `rate(1 day)`, rule `DISABLED` for `local` |

- Router table size (`ALL_ROUTES`): **24**. `print` shows 24 `httpApi` event entries under `functions.api`, and the CloudFormation
  template holds 24 `AWS::ApiGatewayV2::Route` resources. They include `POST /device/v1/enrolments`, the four `/k3/*`
  routes, `/k9/v1/heartbeats`, `/k9/v1/heartbeats:batch` and the `/v1/fleet/*` routes (merged from
  `factory/014-pos-tenant-admin-fleet-dashboard`). No `DELETE` event. One `PUT` event (`PUT /v1/fleet/settings`) because the router has that route.
- CORS in the template: `AllowOrigins ["http://localhost:4200"]`, `AllowMethods [GET, POST, PATCH, PUT]`,
  `AllowHeaders [authorization, content-type, if-match, x-correlation-id]`, `ExposeHeaders [etag, x-correlation-id]`, `MaxAge 600`.

## OQ-SA8 finding: v3.40.0 does resolve `${ssm:}` for other stages

The first layout kept `params.default`, `params.local` and `params.dev` in `serverless.yml`, with the dev secrets as
`${ssm:/cc-suit/tenant-admin/dev/...}` under `params.dev`. `npx serverless package --stage local` then failed (exit 1):

```
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "params.dev.dbHost": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.dbAppPassword": The security token included in the request is invalid.,
  ... (11 entries, all under params.dev)
```

So the assumption of design D1 is **false**: Serverless 3.40.0 resolves every `params` entry it loads, whatever the selected stage.
**The D1 fallback was needed**: `params: ${file(./serverless/params.${sls:stage}.yml)}` with one file per stage
(`serverless/params.default.yml`, `params.local.yml`, `params.dev.yml`). Only `params.dev.yml` holds `ssm` lookups, so stage `local`
never reads them. The config test was updated (it reads the three files as one `params` map and also asserts the file include, and
that `serverless.yml`, `params.default.yml` and `params.local.yml` contain no `ssm` or `aws` lookup). The run above is the second run.

Stage `dev` without credentials (`npx serverless package --stage dev`, same clean environment) fails as the spec allows
(documented behaviour, not a defect). Exit code 1, first lines:

```
Environment: darwin, node 22.22.3, framework 3.40.0 (local), plugin 7.2.3, SDK 4.5.1
Docs:        docs.serverless.com
Support:     forum.serverless.com
Bugs:        github.com/serverless/serverless/issues

Error:
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "functions.api.environment.DB_HOST": The security token included in the request is invalid.,
  - Cannot resolve variable at "functions.api.environment.DB_PASSWORD": The security token included in the request is invalid.,
  - Cannot resolve variable at "functions.api.environment.ENROL_DB_PASSWORD": The security token included in the request is invalid.,
  - Cannot resolve variable at "functions.api.environment.PIN_HASH_KEY_ID": The security token included in the request is invalid.,
  - Cannot resolve variable at "functions.api.environment.PIN_HASH_KEY": The security token included in the request is invalid.,
```

## Other findings of this run (spec corrections)

- `functions.k1Consumer.events[].sqs.functionResponseTypes` (spec) is **not a Serverless v3 property**: v3 warns
  `unrecognized property 'functionResponseTypes'` and writes no `FunctionResponseTypes`, which would turn partial batch reporting off
  without notice. The v3 name is the singular `functionResponseType: ReportBatchItemFailures`. The template now holds
  `FunctionResponseTypes: ["ReportBatchItemFailures"]`.
- `provider.httpApi.cors.exposedHeaders` is not a v3 property either: v3 uses `exposedResponseHeaders`. The template now holds `ExposeHeaders`.
- Both are recorded in the spec and tasks text of the change (see the summary at the end of the step 10 report).
