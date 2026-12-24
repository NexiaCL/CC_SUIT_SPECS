# Capability: serverless-v3-packaging

Applies to each of `CC_SUIT_MAESTRA`, `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN`. "The repo" means each of the
three. Decision source: decisions round 6 of `factory/jobs/003-pos-platform-discovery/answers.md`.

## ADDED Requirements

### Requirement: Framework version and dependency range
The repo SHALL declare `frameworkVersion: '3'` in `serverless.yml` and the devDependency `serverless` with the
exact range `^3.40.0` in `package.json`, and SHALL NOT declare `frameworkVersion: '4'` or any key that only
Serverless v4 understands (`stages:`).

#### Scenario: MAESTRA is moved from version 4
- **WHEN** the config test reads `CC_SUIT_MAESTRA/serverless.yml` after this change
- **THEN** `frameworkVersion` SHALL be the string `'3'` and not `'4'`

#### Scenario: Range is exact
- **WHEN** the config test reads `package.json`
- **THEN** `devDependencies.serverless` SHALL equal the string `^3.40.0`, and `dependencies` SHALL NOT contain `serverless`

#### Scenario: Installed CLI matches
- **WHEN** `npx serverless --version` runs in the repo after `npm ci`
- **THEN** the output SHALL report Framework Core 3.40.x or a later 3.x and SHALL NOT report 4.x

#### Scenario: v4-only key is refused
- **WHEN** `serverless.yml` contains a top-level `stages` key
- **THEN** the config test SHALL fail

### Requirement: Provider and runtime
The repo SHALL declare provider `aws` with runtime `nodejs22.x`, a region and a stage that default to
`${opt:region, 'us-east-1'}` and `${opt:stage, 'dev'}`, and SHALL NOT declare `org`, `app` or `dashboard`.

#### Scenario: Runtime
- **WHEN** the config test reads `provider.runtime`
- **THEN** it SHALL equal `nodejs22.x`, matching `engines.node` `>=22 <23` of `package.json`

#### Scenario: No dashboard login
- **WHEN** `serverless.yml` contains `org`, `app` or `dashboard`
- **THEN** the config test SHALL fail

### Requirement: Local stage packages without AWS credentials
The repo SHALL define the stage `local` in `params` so that `npx serverless package --stage local` succeeds on a
machine with no AWS credentials and no network access to AWS, and SHALL NOT resolve `${ssm:...}` or
`${aws:...}` for the stage `local`.

#### Scenario: Package with no credentials
- **WHEN** `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_PROFILE` and `AWS_SESSION_TOKEN` are unset and `npx serverless package --stage local` runs
- **THEN** the command SHALL exit 0 and SHALL write `.serverless/<service>.zip` and the CloudFormation template

#### Scenario: Every parameter has a local value
- **WHEN** the config test collects every `${param:name}` used in the file
- **THEN** `params.local` (or `params.default`) SHALL define each `name`

#### Scenario: Secrets only for real stages
- **WHEN** the config test scans the file for `${ssm:` and `${aws:`
- **THEN** every match SHALL sit under `params.<stage>` where `<stage>` is not `local`, and a match anywhere else SHALL fail the test

#### Scenario: Local placeholders are not secrets
- **WHEN** `npm run check:secrets` runs after the change
- **THEN** it SHALL exit 0, and the placeholders in `params.local` SHALL equal the development values of `.env.example`

#### Scenario: Another stage asks for its secrets
- **WHEN** `npx serverless package --stage dev` runs with no AWS credentials
- **THEN** it MAY fail on the unresolved `${ssm:}` value, and that failure SHALL be the documented behaviour (not a defect), because only stage `local` is credential free

### Requirement: Build output referenced by the handler paths
The repo SHALL build with `npm run build` (`tsc -p tsconfig.build.json`) into `dist/`, and every function handler
SHALL be `dist/src/handlers/<file>.<export>` naming a file that the build produces and an exported function.

#### Scenario: Every handler path exists in the build
- **WHEN** `npm run build` then `npm run check:package` run
- **THEN** each `functions.*.handler` SHALL resolve to `dist/src/handlers/<file>.js` that exists and whose export `<export>` is a function, and a missing file or export SHALL fail with the function name

#### Scenario: Handler maps to source
- **WHEN** the config test runs without a build
- **THEN** each handler SHALL map to `src/handlers/<file>.ts` that exists and exports `<export>`

#### Scenario: Requiring a handler does not start the runtime
- **WHEN** the check requires `dist/src/handlers/api.js` with no database variables set
- **THEN** it SHALL not throw and SHALL not open a connection, because the runtime is built on the first invocation

### Requirement: Package contents
The packaged artifact SHALL contain the built handlers and the production dependencies and SHALL NOT contain
secrets, tests, sources, local data, documentation or the `web/` folder.

#### Scenario: Included
- **WHEN** the package test lists `.serverless/<service>.zip` after `--stage local`
- **THEN** it SHALL contain every handler file under `dist/src/handlers/`, `node_modules/pg` and `node_modules/zod`

#### Scenario: Excluded
- **WHEN** the same listing is checked
- **THEN** it SHALL NOT contain any path starting with `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/` or `test-support/`, any file named `.env` or `.env.*`, or any `*.test.js`

#### Scenario: Artifact is not committed
- **WHEN** `git status` runs after the package task
- **THEN** `.serverless/` SHALL be ignored by `.gitignore` and absent from the status

### Requirement: CORS for the browser consoles
The HTTP API SHALL answer browser preflight requests for the origins configured per stage, so that the Angular
consoles served from another origin can call it with an `Authorization` header.

#### Scenario: Allowed origin
- **WHEN** the local stage template is read
- **THEN** the HTTP API CORS configuration SHALL list the local console origins of the repo (MAESTRA `http://localhost:4202`; ADMIN `http://localhost:4200`, `http://localhost:4201` and `http://localhost:4202`, because the three consoles sign in against it; TENANT_ADMIN `http://localhost:4200`) as allowed origins, allow the methods the router table uses, and allow the headers `authorization`, `content-type`, `if-match`, `x-correlation-id`, and expose `etag` and `x-correlation-id`

#### Scenario: No wildcard with credentials headers
- **WHEN** any stage configures `*` as an allowed origin together with `authorization` in the allowed headers
- **THEN** the config test SHALL fail

#### Scenario: Harness parity
- **WHEN** the local harness receives `OPTIONS` with `Origin: http://localhost:4200` and `Access-Control-Request-Method: POST`
- **THEN** it SHALL answer 204 with the same allow-origin, allow-methods and allow-headers values as the stage `local` configuration, read from one shared constant

### Requirement: Config test is the gate
The repo SHALL have a unit test file `src/handlers/serverless-config.test.ts` that runs in `npm run test:unit`
and fails on any breach of the requirements of this capability that can be checked without AWS.

#### Scenario: A breach fails the build
- **WHEN** `frameworkVersion` is changed to `'4'` in a scratch copy of the file
- **THEN** the config test SHALL fail with a message naming `frameworkVersion`

### Requirement: Package run is recorded
Each repo SHALL run `npx serverless package --stage local` as an explicit task and record the command, the
exit code, the framework version line and the artifact listing in a report.

#### Scenario: Recorded output
- **WHEN** the package task is completed
- **THEN** a report under `openspec/changes/pos-serverless-v3-alignment/reports/` SHALL hold the command, the real output, the exit code 0, the size of the zip and the function list
