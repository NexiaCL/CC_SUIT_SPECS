# Capability: console-fake-api-and-e2e

`web/e2e/` (own package, owned path). Written here, **not run** in this lane (no lane runs Playwright in parallel, `parallel-plan.md` section 1); run by P23 in wave 6. Detail in `design.md` D5.

## ADDED Requirements

### Requirement: The fake API is built from the contract and checks the client
`fake-api/server.mjs` SHALL serve the operations of the five OpenAPI files on the two service ports, answer from `examples/<operationId>.success.json` with the first 2xx status, validate request bodies against the schemas (a bad body answers `VALIDATION_FAILED`), emit `ETag` from the example `version`, require `If-Match` where the contract says so, replay `Idempotency-Key`, answer `X-Fake-Error: <CODE>` from `examples/errors/<CODE>.json` with the catalogue status, and honour `X-Fake-Delay`.

#### Scenario: Operation coverage
- **WHEN** the fake's route table is compared with the 74 operations of the five contracts
- **THEN** all 74 SHALL be routed and each success example SHALL validate against its response schema

#### Scenario: Bad body
- **WHEN** a request body has an unknown property
- **THEN** the fake SHALL answer 422 `VALIDATION_FAILED` with a pointer

#### Scenario: Concurrency and replay
- **WHEN** an `If-Match` write is sent with a stale value, then without a header, then a create is repeated with the same key and body and then with another body
- **THEN** the answers SHALL be 412, 428, a replay with `Idempotency-Replayed: true` and 409 `IDEMPOTENCY_KEY_REUSED`

#### Scenario: Error switch
- **WHEN** `X-Fake-Error: TENANT_SUSPENDED` is sent
- **THEN** the answer SHALL be 403 with the catalogue envelope

#### Scenario: No secret in examples
- **WHEN** every success example and every error example is scanned for PEM markers, `RSASK`, `passphrase` values and the PKCS#12 prefix
- **THEN** none SHALL be found outside the two request examples of the import operations, which hold obviously fake placeholder text

#### Scenario: Binding
- **WHEN** the server starts
- **THEN** it SHALL bind `127.0.0.1` only, on ports from `FISCAL_CONFIG_PORT` and `OUTBOX_PORT` (defaults 3400 and 3403), and refuse to start if a port is in use

### Requirement: 24 Playwright spec files are written and lint clean
`web/e2e/` SHALL contain the 24 spec files listed in `design.md` D5, using the fake API, with `trace`, `video` and `screenshot` off, one worker and no retries, and a helper that sets `X-Fake-Error` per test. They SHALL type-check and list (`playwright test --list`) without running.

#### Scenario: List
- **WHEN** `npx playwright test --list` runs in `web/e2e`
- **THEN** it SHALL list 24 files and at least 26 tests, and no test SHALL be skipped or marked `fixme` without a reason comment

#### Scenario: Credentials in specs
- **WHEN** the specs are scanned for token-like strings, PEM markers and passphrases
- **THEN** only generated test values built at run time SHALL appear

#### Scenario: Config
- **WHEN** `playwright.config.ts` is read
- **THEN** `trace`, `video` and `screenshot` SHALL be `off`, `workers` 1 and `retries` 0

### Requirement: Accessibility and resilience specs
One file SHALL run axe on each of the nine areas and fail on serious or critical violations, and SHALL cover keyboard-only completion of three flows (create entity, acknowledge alert, resolve in-doubt), focus return after dialogs and visible focus. Another group in the same file SHALL cover a network error with retry, a 5xx, and the `TENANT_SUSPENDED` banner.

#### Scenario: Axe coverage
- **WHEN** the file is read
- **THEN** it SHALL visit all 9 routes and assert zero violations of impact `serious` or `critical`

#### Scenario: Keyboard
- **WHEN** the three flows are scripted with keyboard events only
- **THEN** each SHALL reach its success state and dialogs SHALL trap focus and return it to the trigger

#### Scenario: Resilience
- **WHEN** the fake is told to fail the next list call with a network error, then with 503
- **THEN** the error panel SHALL show a retry control and the retry SHALL recover

### Requirement: Component and unit tests run without Playwright
Vitest tests SHALL cover the client, the stores, each screen with a fake `HttpClient` answering from the examples, the i18n coverage, the permission matrix and the secret scans, and SHALL run in `npm run web:test`. Checks that read the OpenAPI files through Node (generated-type hashes, operation inventory, i18n coverage, the fake API) run as `node --test` in `web/e2e` (`npm run test:fake` there), because the Angular unit runner has no Node types; wiring that command into `web:test` is a request to the owner of `web/package.json`.

#### Scenario: Test run
- **WHEN** `npm run web:test` runs
- **THEN** all tests of this change SHALL pass in under 5 minutes on the reference machine (a labelled placeholder, recorded) and `check:i18n` SHALL pass
