# Capability: real-nodes-harness

`web/e2e/support/real-nodes.mjs` and its helpers: start, probe, isolate and stop the real processes of design D1. Unit tests of the helpers run in `web/e2e/support/*.test.mjs` with fake child processes (the pattern of `safety.test.mjs`); the processes themselves run in wave 6 only.

## ADDED Requirements

### Requirement: Loopback only and no production setting
The harness SHALL apply `assertLocal` to every URL it receives or builds, SHALL refuse any host other than `127.0.0.1` and `localhost`, any `https` URL, and any environment variable whose name contains `PROD` or starts with `AWS_`, and SHALL bind every process it starts to `127.0.0.1`.

#### Scenario: Refused inputs
- **WHEN** the harness receives `E2E_REAL_ADMIN_URL=http://10.0.0.5:3110`, `https://admin.example`, and the variable `AWS_ACCESS_KEY_ID`
- **THEN** each SHALL stop the run before any process starts with a message naming the variable and not printing its value

#### Scenario: Binding
- **WHEN** every process of the plan is started in the unit test with a fake spawner
- **THEN** each spawn call SHALL carry a host of `127.0.0.1` in its environment

### Requirement: Free ports and readiness
Before starting, the harness SHALL check that each of the ports of design D1 is free (connection refused), SHALL fail naming the port variable when one is taken, and SHALL start the processes in dependency order (ADMIN, master, TENANT_ADMIN backend, console, CORS proxy, gateway, branch server, terminal server), waiting for a readiness probe of each (HTTP 200 on a health or known route, 60,000 ms timeout, 500 ms interval) before the next.

#### Scenario: Port taken
- **WHEN** port 3303 is already bound
- **THEN** the harness SHALL stop naming `E2E_REAL_BRANCH_PORT` and no process SHALL have been started

#### Scenario: Order and readiness
- **WHEN** the fake spawner records the start order and each fake process becomes ready after 2 simulated seconds
- **THEN** the order SHALL be ADMIN, master, backend, console, proxy, gateway, branch server, terminal server, and no process SHALL start before the previous one was ready

#### Scenario: Readiness timeout
- **WHEN** a process never answers
- **THEN** the harness SHALL stop after 60,000 ms, name the process, stop the ones started and print the last 20 redacted log lines

### Requirement: Ordered teardown
The harness SHALL stop processes in reverse start order by terminating the process group (SIGTERM, then SIGKILL after 10,000 ms), SHALL remove the identity file and generated keys, and SHALL leave no listener on any of its ports. It SHALL run on success, on failure and on interruption.

#### Scenario: Reverse order and kill
- **WHEN** teardown runs with one fake process that ignores SIGTERM
- **THEN** processes SHALL stop in reverse order and the stubborn one SHALL receive SIGKILL after 10,000 ms

#### Scenario: After a failed run
- **WHEN** the spec throws in `beforeAll`
- **THEN** `afterAll` SHALL still stop everything started so far

#### Scenario: Nothing left
- **WHEN** the real run ends
- **THEN** `lsof -i` for each port SHALL list nothing and `docker ps` SHALL list no container whose name starts with `027-`

### Requirement: Secrets are generated and never exposed
Service keys and the branch identity file SHALL be generated per run (24 random bytes as hex for keys) under `.local/real-nodes/` (directory mode 0700, files 0600), passed to children through environment variables, and SHALL NOT appear in any report, trace, screenshot, console output or committed file. Process logs SHALL be redacted before they are written (bearer tokens, JWT-shaped strings, digits after the word `pin`) and deleted at teardown unless `E2E_KEEP_LOGS=1`.

#### Scenario: Permissions
- **WHEN** the harness creates its working directory
- **THEN** the directory SHALL have mode 0700 and each secret file mode 0600

#### Scenario: Redaction
- **WHEN** a fake process prints `Authorization: Bearer eyJhbGciOi...`, a JWT-shaped string and `pin 4829173650`
- **THEN** the written log SHALL contain none of the three values

#### Scenario: Reports are clean
- **WHEN** the Playwright HTML report and the console output of a run are scanned for the generated keys and for `eyJ`
- **THEN** 0 matches SHALL be found

#### Scenario: Config forbids artifacts
- **WHEN** the test reads `playwright.config.ts`
- **THEN** it SHALL find `trace: 'off'`, `screenshot: 'off'` and `video: 'off'` (E1's file, read only)

### Requirement: CORS proxy is path preserving
`cors-proxy.mjs` SHALL forward every request to its configured target (the master or the K9 ingest) with the same method, path, query, headers (minus hop-by-hop ones) and body, SHALL add CORS headers only for the terminal origin, SHALL answer preflights itself, and SHALL never rewrite a path.

#### Scenario: Path preserved
- **WHEN** the proxy receives `GET /v1/stores/S1/changes?cursor=abc` with `X-Feed-Max-Schema-Version: 1`
- **THEN** the target SHALL receive exactly that path, query and header

#### Scenario: Preflight
- **WHEN** an `OPTIONS` request with origin `http://127.0.0.1:4203` asks for headers `authorization, x-feed-max-schema-version`
- **THEN** the proxy SHALL answer 204 with those headers allowed and the origin echoed, and for another origin no CORS header

#### Scenario: Nothing else is proxied
- **WHEN** a request names a path outside the configured prefixes (master feed routes and `/k9/v1/*`)
- **THEN** the proxy SHALL answer 404

### Requirement: Enrolment of real nodes
The harness SHALL create each store and terminal through the TENANT_ADMIN API, SHALL return the terminal PIN only to the process that drives the enrolment screen, SHALL create the branch server credential through the real ADMIN issue route with the harness service key, and SHALL write the identity file with mode 0600. No fake key SHALL be used.

#### Scenario: Branch identity
- **WHEN** the harness provisions the branch server of `R01`
- **THEN** the identity file SHALL hold the tenant, store, node id, generation, credential and a P-256 private key generated by the harness, with mode 0600, and the branch server SHALL start and exchange a token with ADMIN

#### Scenario: PIN is single use and not logged
- **WHEN** a terminal enrols with its PIN
- **THEN** the PIN SHALL not appear in any log or report, and a second enrolment with the same PIN SHALL fail
