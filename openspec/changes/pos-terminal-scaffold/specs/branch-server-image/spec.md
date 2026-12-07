# Capability: branch-server-image

`services/branch-server`: the store-edge relay as a Docker image running Node.js 22 and Express (decision round 7 of `answers.md`). It is not a Lambda and has no `serverless.yml`. Only the shell is built here; the relay is changes P15 and P17.

## ADDED Requirements

### Requirement: Express app that can be built without listening
`services/branch-server/src/server.ts` SHALL export a function that builds the Express app from a typed config without opening a socket, and `src/main.ts` SHALL be the only file that listens. The config loader SHALL read `BRANCH_SERVER_PORT` (default 3303), `BRANCH_SERVER_HOST` (default `127.0.0.1`) and `LOG_LEVEL`, and SHALL fail fast naming the variable when a value is invalid.

#### Scenario: Health route
- **WHEN** a test sends `GET /healthz` to the app built by `server.ts` (no socket)
- **THEN** the response SHALL be status 200 with body `{"status":"ok"}`, a JSON content type, and no tenant or store data

#### Scenario: Unknown route
- **WHEN** a test sends `GET /nope`
- **THEN** the response SHALL be status 404 with a JSON error body and no stack trace

#### Scenario: Invalid port
- **WHEN** the config loader receives `BRANCH_SERVER_PORT=abc` or `70000` or `0`
- **THEN** it SHALL throw an error whose message names `BRANCH_SERVER_PORT` and does not echo any other variable

#### Scenario: Defaults
- **WHEN** the config loader receives an empty environment
- **THEN** the result SHALL be port 3303, host `127.0.0.1`, and SHALL be frozen

### Requirement: Transport-neutral handler adapter
`src/http/neutral.ts` SHALL define the type `NeutralHandler = (request: NeutralRequest) => Promise<NeutralResponse>` (method, path, query, headers, body as `unknown`; status, headers, body) and `toExpressHandler`, so the same handler functions can later be called by a cloud Lambda wrapper. The adapter SHALL NOT log request bodies.

#### Scenario: Adapter maps a response
- **WHEN** a neutral handler returns status 201, header `x-probe: 1` and body `{ "ok": true }`
- **THEN** the Express response SHALL carry status 201, the header, and the JSON body

#### Scenario: Handler throws
- **WHEN** a neutral handler rejects with an `Error`
- **THEN** the response SHALL be status 500 with the body `{"error":"INTERNAL"}` and the log line SHALL contain the error class and no request body

#### Scenario: Body is not logged
- **WHEN** a request with the body `{"secret":"s3cr3t-probe"}` is handled with `LOG_LEVEL=debug`
- **THEN** no captured log line SHALL contain `s3cr3t-probe`

### Requirement: Transport security and caller authentication are not in the shell
The shell SHALL listen on plain HTTP on `BRANCH_SERVER_HOST` and SHALL authenticate nobody: only `GET /healthz` is mounted. Server-only TLS with a pinned certificate, the verifier of the K2 device access token plus `X-Device-Proof`, and the production of `CallerContext` (`tenantId`, `storeId`, `nodeType`, `nodeId`) are built by P15 inside `services/branch-server/**` against `pos-device-credential-k2-extension` design D13 and `pos-sync-upload-contract` design D3. The shell SHALL NOT mount a client-certificate (mutual TLS) option.

#### Scenario: No client certificate option
- **WHEN** the test greps `services/branch-server/src` for `requestCert` and `rejectUnauthorized`
- **THEN** it SHALL find 0 matches

#### Scenario: Only health is open
- **WHEN** the test lists the routes of the app built by `server.ts` with no registrar
- **THEN** it SHALL find only `GET /healthz`

### Requirement: Extension folder for the relay lanes
`src/extensions/index.ts` SHALL export an empty list of route registrars that `server.ts` mounts, so P15 and P17 add behaviour inside `src/extensions/` and never edit `server.ts`.

#### Scenario: Registrar is mounted
- **WHEN** a test registers a probe registrar that adds `GET /probe` in a temporary copy of `src/extensions/index.ts`
- **THEN** `GET /probe` SHALL answer, and `server.ts` SHALL be byte-identical to the original

### Requirement: Reproducible non-root image
`services/branch-server/Dockerfile` SHALL be multi-stage: a build stage that installs with `npm ci` from the root lockfile and compiles with `tsc`, and a runtime stage on the Node 22 Alpine image that contains only compiled output and production dependencies, runs as user id 10001, declares `EXPOSE` of the port, and declares a `HEALTHCHECK` that calls `/healthz`. A `.dockerignore` SHALL exclude `.git`, `node_modules`, `vendor`, `**/*.test.ts`, `.env*`.

#### Scenario: Image builds and answers
- **WHEN** `npm run check:image` runs through `scripts/with-docker-slot.sh`
- **THEN** it SHALL build the image, start a container with the host mapping `127.0.0.1:${BRANCH_SERVER_PORT:-3303}:3303`, receive 200 from `/healthz` within 30 seconds, stop and remove the container, and exit 0

#### Scenario: Runs as non-root
- **WHEN** the check runs `docker exec <container> id -u`
- **THEN** the output SHALL be `10001`

#### Scenario: Image content
- **WHEN** the check lists the runtime image file system
- **THEN** it SHALL find no `.ts` source, no `.env` file, no `vendor` directory, and no package named `node-forge`, `xml-crypto` or `signing-cl`

#### Scenario: No secret in layers
- **WHEN** the check scans `docker history --no-trunc` output and the file system for `PRIVATE KEY`, `AKIA` followed by 16 characters, and `password=`
- **THEN** it SHALL find 0 matches

#### Scenario: Port conflict is reported before the run
- **WHEN** `BRANCH_SERVER_PORT` is already bound on `127.0.0.1`
- **THEN** `check:image` SHALL stop before `docker run` with a message naming `BRANCH_SERVER_PORT`

#### Scenario: Cleanup
- **WHEN** the check finishes or fails
- **THEN** no container or image tagged for the check SHALL remain (`docker ps -a` and `docker images` filtered by the check's label list 0)

### Requirement: Dependency boundaries of the branch server
`services/branch-server` SHALL NOT import `cost` code, any signing library or the fiscal port implementation, and SHALL NOT import a database driver outside a future `src/db/` folder.

#### Scenario: Banned import
- **WHEN** a fixture under `services/branch-server/src` imports `pg` outside `src/db/`
- **THEN** `npm run lint` SHALL fail with the restricted-import rule

#### Scenario: No signing dependency
- **WHEN** `npm run check:no-key-deps` runs
- **THEN** `services/branch-server` SHALL be one of the 3 roots checked and SHALL pass
