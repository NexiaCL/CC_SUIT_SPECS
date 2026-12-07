# Capability: mfl-service-stubs

The four service stubs of `../CC_SUIT_MFL`: the Express local instance in a Docker image (decision of round 7 of `answers.md`), the three Serverless v3 stubs, the extension folders and the OpenAPI folders with their lint. No business behaviour is built here.

## ADDED Requirements

### Requirement: Local instance is an Express app that can be built without listening
`services/local-instance/src/server.ts` SHALL export a function that builds the Express app from a typed config without opening a socket, and `src/main.ts` SHALL be the only file that listens. The config loader SHALL read `LOCAL_INSTANCE_PORT` (default 3401), `LOCAL_INSTANCE_HOST` (default `127.0.0.1`) and `LOG_LEVEL`, and SHALL fail fast naming the variable when a value is invalid.

#### Scenario: Liveness route
- **WHEN** a test sends `GET /healthz` to the app built by `server.ts` (no socket)
- **THEN** the response SHALL be status 200 with body `{"status":"ok"}`, a JSON content type, and no tenant, store, version or key data

#### Scenario: Unknown route
- **WHEN** a test sends `GET /nope`
- **THEN** the response SHALL be status 404 with a JSON error body and no stack trace

#### Scenario: Invalid port
- **WHEN** the config loader receives `LOCAL_INSTANCE_PORT=abc`, `70000` or `0`
- **THEN** it SHALL throw an error whose message names `LOCAL_INSTANCE_PORT` and does not echo any other variable

#### Scenario: Defaults
- **WHEN** the config loader receives an empty environment
- **THEN** the result SHALL be port 3401, host `127.0.0.1`, and SHALL be frozen

### Requirement: Transport-neutral adapter
`services/local-instance/src/http/express-adapter.ts` SHALL export `toExpressHandler(handler: NeutralHandler)` that maps a `NeutralResponse` to an Express response. The adapter SHALL NOT log request or response bodies. Each of the three Serverless stubs SHALL export `toLambdaHandler(handler: NeutralHandler)` that maps an API Gateway event to a `NeutralRequest` and a `NeutralResponse` to an API Gateway result.

#### Scenario: Express adapter maps a response
- **WHEN** a neutral handler returns status 201, header `x-probe: 1` and body `{ "ok": true }`
- **THEN** the Express response SHALL carry status 201, the header and the JSON body

#### Scenario: Handler throws
- **WHEN** a neutral handler rejects with an `Error`
- **THEN** the response SHALL be status 500 with body `{"error":"INTERNAL"}` and the log line SHALL contain the error class and no request body

#### Scenario: Body is not logged
- **WHEN** a request with body `{"secret":"s3cr3t-probe"}` is handled with `LOG_LEVEL=debug`
- **THEN** no captured log line SHALL contain `s3cr3t-probe`

#### Scenario: Lambda adapter maps an event
- **WHEN** a test passes an API Gateway proxy event (`POST /probe`, query `a=1`, JSON body) to the Lambda adapter of `services/outbox`
- **THEN** the neutral handler SHALL receive method `POST`, path `/probe`, query `{ a: "1" }` and the parsed body, and the returned result SHALL carry the status and the JSON string body

### Requirement: Extension folders are composed by files that do not change
`services/local-instance/src/extensions/{standby,registry-client,provisioning}/index.ts` and `services/cloud-instance/src/extensions/{registry-check,provisioning}/index.ts` SHALL each export an empty `ExtensionRegistrar`. `src/extensions/index.ts` of each instance SHALL export `registerExtensions(host)` that calls the registrars in the order listed here. `src/server.ts` of the local instance and the handler composition file of the cloud instance SHALL create the host, call `registerExtensions`, and mount the collected routes without naming any extension.

#### Scenario: Registrar is mounted without editing the server
- **WHEN** a test adds a registrar to `extensions/standby/index.ts` in a temporary copy that registers `GET /probe`
- **THEN** `GET /probe` SHALL answer, and `server.ts` and `extensions/index.ts` SHALL be byte-identical to the originals

#### Scenario: Order is fixed
- **WHEN** the test records the order in which the three local registrars of the skeleton run
- **THEN** it SHALL be `standby`, `registry-client`, `provisioning`

#### Scenario: Capability appears on the host
- **WHEN** a probe registrar adds the capability `registry-check`
- **THEN** the composed host SHALL list it, and the composition file SHALL be unchanged

### Requirement: Reproducible non-root image without key material
`services/local-instance/Dockerfile` SHALL be multi-stage: a build stage that installs with `npm ci` from the root lockfile and compiles with `tsc`, and a runtime stage on the Node 22 Alpine image that contains only compiled output and production dependencies, runs as user id 10001, declares `EXPOSE 3401`, and declares a `HEALTHCHECK` that calls `/healthz`. `.dockerignore` SHALL exclude `.git`, `node_modules`, `vendor`, `**/*.test.ts`, `.env*`, `*.pem`, `*.p12`, `*.pfx`, `*.key`.

#### Scenario: Image builds and answers
- **WHEN** `npm run check:image` runs through `scripts/with-docker-slot.sh`
- **THEN** it SHALL build the image, start a container with the host mapping `127.0.0.1:${LOCAL_INSTANCE_PORT:-3401}:3401`, receive 200 from `/healthz` within 30 seconds, stop and remove the container and the image, and exit 0

#### Scenario: Runs as non-root
- **WHEN** the check runs `docker exec <container> id -u`
- **THEN** the output SHALL be `10001`

#### Scenario: Image holds no key material
- **WHEN** the check lists and scans the runtime image file system and `docker history`
- **THEN** it SHALL find no file named `*.pem`, `*.p12`, `*.pfx`, `*.key`, `*.jks`, `.env*`, no text `-----BEGIN`, no `RSASK`, no `AKIA`, and no `vendor/` folder

#### Scenario: No leftovers
- **WHEN** `check:image` runs twice in a row
- **THEN** `docker ps -a` and `docker images` SHALL list no container or image of the check afterwards

#### Scenario: Port in use is reported first
- **WHEN** a test server holds `127.0.0.1:3401` and `check:image` starts
- **THEN** it SHALL exit non-zero before building, naming `LOCAL_INSTANCE_PORT`

### Requirement: Cloud service stubs follow the Serverless v3 rules
`services/fiscal-config`, `services/cloud-instance` and `services/outbox` SHALL each have a `serverless.yml` with `frameworkVersion: '3'`, `provider.runtime: nodejs22.x`, `serverless` `^3.40.0` as devDependency, stage parameters in `params/<stage>.yml` loaded only for the selected stage (no `${ssm:}` reference in the main file), `package.patterns` allow-listing `dist/src/**`, CORS with `exposedResponseHeaders` and one `health` function (`GET /health`) whose handler returns 200 with `{"status":"ok"}`. No file SHALL contain a secret.

#### Scenario: Package runs without credentials
- **WHEN** `npx serverless package --stage local` runs in each of the 3 services with no AWS credentials in the environment
- **THEN** it SHALL exit 0 and the artifact SHALL contain `dist/src/` files and `package.json` only

#### Scenario: Framework version
- **WHEN** the stub test reads each `serverless.yml`
- **THEN** `frameworkVersion` SHALL be `'3'` and the runtime `nodejs22.x`

#### Scenario: SSM only in stage files
- **WHEN** the test greps the 3 `serverless.yml` files for `${ssm:`
- **THEN** it SHALL find 0 matches

#### Scenario: Artifacts hold no key material
- **WHEN** the test unpacks the 3 packaged artifacts and scans them
- **THEN** it SHALL find no file named like a key or certificate and no `-----BEGIN` or `RSASK` text

#### Scenario: Health handler
- **WHEN** the unit test calls the `health` handler of each service
- **THEN** it SHALL return status 200 with the body `{"status":"ok"}`

### Requirement: OpenAPI folders and a generic lint script
Each of the four services SHALL have `openapi/.gitkeep`. `scripts/lint-openapi.mjs <file...>` SHALL validate each file as OpenAPI 3.0 with `@apidevtools/swagger-parser`, and SHALL fail with the file and the rule when: an operation has no `operationId` or an `operationId` repeats across the files given; an operation that does not declare `security: []` has no `401` or `403` response; any schema property name matches `privateKey|private_key|secretKey|pkcs12|pfx|p12|passphrase|password|rsask|keyPem|certificatePem` (case-insensitive) and the pair (schema, property) is not listed in `scripts/openapi-keyword-allowlist.json` (entries are `{ schema, property, direction, reason }` with `direction` `request`; a `request` entry is refused when its schema is reachable from any response); any response uses `format: binary`, or the media type `application/x-pkcs12`, `application/x-pem-file` or `application/pkix-cert`. `npm run check:openapi` SHALL run it over every `services/*/openapi/*.yaml` and SHALL pass when there is none. The allow list SHALL be empty at the end of this change, and each entry added later SHALL carry a `reason` of at least 20 characters.

#### Scenario: Valid minimal document passes
- **WHEN** the lint runs over a fixture with one operation that has an `operationId`, a `200` and a `401` response
- **THEN** it SHALL exit 0

#### Scenario: Invalid OpenAPI is rejected
- **WHEN** the fixture lacks the `info` object
- **THEN** it SHALL exit 1 and print the validator's message

#### Scenario: Missing operationId
- **WHEN** an operation has no `operationId`
- **THEN** it SHALL exit 1 naming the path and method

#### Scenario: Duplicate operationId across files
- **WHEN** two files given in one run define the same `operationId`
- **THEN** it SHALL exit 1 naming both files

#### Scenario: Key-bearing property name
- **WHEN** a response schema has a property `privateKey` (or `Passphrase`)
- **THEN** it SHALL exit 1 naming the schema and the property

#### Scenario: Allow-listed property
- **WHEN** the same property of a request-body-only schema is listed in the allow list with `direction: "request"` and a reason of at least 20 characters
- **THEN** the lint SHALL pass that property, and an entry with a short reason SHALL be rejected

#### Scenario: Allow-listed property reachable from a response
- **WHEN** a schema listed with `direction: "request"` is also referenced by a response
- **THEN** the lint SHALL exit 1 naming the schema and the operation whose response reaches it

#### Scenario: Binary or key media type
- **WHEN** a response declares `application/x-pkcs12`
- **THEN** it SHALL exit 1

#### Scenario: No file is a pass
- **WHEN** `npm run check:openapi` runs with only `.gitkeep` files in the four folders
- **THEN** it SHALL exit 0 and print `0 files checked`
