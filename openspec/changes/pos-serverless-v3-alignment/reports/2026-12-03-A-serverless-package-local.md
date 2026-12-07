# Part A (CC_SUIT_ADMIN) - `serverless package --stage local`

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (tasks A8.1 to A8.6)
- Agent: cc-admin-agent (factory job 018-serverless-v3-admin)
- Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/018-serverless-v3-admin/CC_SUIT_ADMIN`, branch `factory/018-serverless-v3-admin`

## Environment

- Node v22.22.3. `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`, `AWS_PROFILE` unset (`env -u ...`), `SLS_TELEMETRY_DISABLED=1`.
- The machine has a `~/.aws/credentials` and `~/.aws/config` (a stale default profile). The first run below leaves them in place. The second run points `AWS_SHARED_CREDENTIALS_FILE` and `AWS_CONFIG_FILE` at `/dev/null`. Both exit 0.
- Framework line: `Framework Core: 3.40.0 (local)`, `Plugin: 7.2.3`, `SDK: 4.5.1` (`npx serverless --version`; the run banner says `framework 3.40.0 (local)`).

## Run 1 (A8.1, A8.2): the command of the task, complete output

```
+ env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE SLS_TELEMETRY_DISABLED=1 bash -c 'npm run build && npx serverless package --stage local'

> cc-suit-admin@0.1.0 build
> tsc -p tsconfig.build.json


Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation

Packaging cc-suit-admin for stage local (us-east-1)

✔ Service packaged (15s)

1 deprecation found: run 'serverless doctor' for more details
+ echo 'exit code: 0'
exit code: 0
```

Exit code: 0.

## Run 2: no credential files at all

```
+ AWS_SHARED_CREDENTIALS_FILE=/dev/null
+ AWS_CONFIG_FILE=/dev/null
+ npx serverless package --stage local

Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation

Packaging cc-suit-admin for stage local (us-east-1)

✔ Service packaged (13s)

1 deprecation found: run 'serverless doctor' for more details
+ echo 'exit code: 0'
exit code: 0
```

Exit code: 0.

## Artifact

- `.serverless/cc-suit-admin.zip`: 2,116,259 bytes, 1,038 entries (7,146,216 bytes uncompressed). Also `cloudformation-template-create-stack.json`, `cloudformation-template-update-stack.json`, `serverless-state.json`. The folder is gitignored.
- Contents: 69 files of `dist/src/` (7 handler files: `api.js`, `relay.js`, `runtime.js`, `http-api-adapter.js`, `http-api-event.js`, `http-api-events.js`, `once.js`) and production `node_modules` (`zod` 840 files, `pg`, `pg-pool`, `pg-protocol`, `pg-types` and their small dependencies). No `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/`, `test-support/`, `.env*`, `*.test.js`.
- Rendered template: 23 `AWS::ApiGatewayV2::Route` (one per route), 2 `AWS::Lambda::Function`, 1 `AWS::Events::Rule` (the relay schedule, disabled on `local`), and the HTTP API `CorsConfiguration`: origins `http://localhost:4200`, `4201`, `4202`; methods GET, POST, PUT, OPTIONS; headers authorization, content-type, if-match, x-correlation-id; exposed etag, x-correlation-id; max age 600.
- `npm run check:package` (A8.4): `check-handlers-built: api -> dist/src/handlers/api.handler ok`, `check-handlers-built: k1Relay -> dist/src/handlers/relay.handler ok`, exit 0.
- `tests/scaffold/package-contents.test.ts` against the zip (A8.4): 4 passed (handlers present, `pg` and `zod` present, no forbidden path, no test file under `dist/`).
- First attempt of the package task had no `node_modules` in the zip because `package.patterns` started with `!**`. Fixed with the pattern `node_modules/**` (the framework drops devDependencies from it). The content test caught the class of defect; the zip above is the fixed one.

## Function list and event count (A8.5)

`npx serverless print --stage local` (exit 0): functions `api` (handler `dist/src/handlers/api.handler`, 23 `httpApi` events) and `k1Relay` (handler `dist/src/handlers/relay.handler`, one `schedule` event `rate(1 minute)`, `enabled: false`). `ALL_ROUTES` has 23 entries, so the event count equals the router table size.

## `--stage dev` (documented behaviour, not a defect)

```
+ AWS_SHARED_CREDENTIALS_FILE=/dev/null
+ AWS_CONFIG_FILE=/dev/null
+ npx serverless package --stage dev
Environment: darwin, node 22.22.3, framework 3.40.0 (local), plugin 7.2.3, SDK 4.5.1
Docs:        docs.serverless.com
Support:     forum.serverless.com
Bugs:        github.com/serverless/serverless/issues

Error:
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "provider.environment.DB_HOST": The security token included in the request is invalid.,
  - Cannot resolve variable at "provider.environment.DB_PASSWORD": The security token included in the request is invalid.,
  - Cannot resolve variable at "provider.environment.DB_PLATFORM_PASSWORD": The security token included in the request is invalid.,
  - Cannot resolve variable at "provider.environment.K1_SERVICE_KEY": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.dbHost": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.dbAppPassword": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.dbPlatformPassword": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.k1ServiceKey": The security token included in the request is invalid.
+ echo 'exit code: 1'
exit code: 1
```

The `dev` stage resolves `${ssm:}` and needs credentials, as the spec allows.

## Framework warnings (recorded, not fixed)

- Every command prints `Warning: Invalid configuration encountered at 'provider.runtime': must be equal to one of the allowed values [... nodejs20.x, ...]`. The 3.40.0 schema does not list `nodejs22.x`. The runtime is still written to the template as `nodejs22.x` (verified in `cloudformation-template-update-stack.json`: `"Runtime": "nodejs22.x"`) and `invoke local` runs. It is a warning only.
- That warning produces `1 deprecation found: run 'serverless doctor' for more details`. `serverless doctor` says:

```
1 deprecation triggered in the last command:

Starting with the next major, Serverless will throw on configuration errors by default. Adapt to this behavior now by adding "configValidationMode: error" to the service configuration
More info: https://serverless.com/framework/docs/deprecations/#CONFIG_VALIDATION_MODE_DEFAULT_V3
```

Setting `configValidationMode: error` would turn the nodejs22.x warning into a failure, so it is not set.

## OQ-SA8 finding (A8.3)

The design assumption was wrong. Serverless 3.40.0 resolves the `${ssm:}` values under `params.dev` even for `--stage local`. First attempt, with all `params` stages in `serverless.yml`, failed with:

```
Cannot resolve serverless.yml: Variables resolution errored with:
  - Cannot resolve variable at "params.dev.dbHost": The security token included in the request is invalid.,
  - Cannot resolve variable at "params.dev.dbAppPassword": ...
```

The fallback of design D1 was applied: `params: ${file(./serverless/params.${opt:stage, 'dev'}.yml), file(./serverless/params.default.yml)}`, one file per stage (`serverless/params.default.yml`, `params.local.yml`, `params.dev.yml`). Only `params.dev.yml` holds `${ssm:}`. The config test now reads the files and fails if `${ssm:`, `${aws:`, `${s3:` or `${cf:` appears in `serverless.yml`, in the default file or in the local file. OQ-SA8 closed: stage `local` packages without AWS credentials on 3.40.0 only with the per-stage files.
