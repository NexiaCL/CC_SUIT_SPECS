# Capability: throttle-retention

Removal of expired `signin_throttle` rows. Rationale in `design.md` D2.

## ADDED Requirements

### Requirement: Expired, unlocked rows are deleted in bounded batches
A cleanup function SHALL delete every row of `signin_throttle` whose `updated_at` is older than `SIGNIN_THROTTLE_RETENTION_SECONDS` (default 604,800) and whose `locked_until` is null or in the past, in batches of at most 1,000 rows, at most 100 batches per run, using parameterized statements, and SHALL return the number deleted. It SHALL NOT delete a row with an active lock or a row touched inside the retention period.

#### Scenario: Old unlocked row is deleted
- **WHEN** a row has `updated_at` 8 days ago and `locked_until` null and the cleanup runs
- **THEN** the row SHALL be deleted and the run SHALL report `deleted: 1`

#### Scenario: Active lock survives
- **WHEN** a row has `updated_at` 8 days ago and `locked_until` one hour in the future
- **THEN** the row SHALL remain

#### Scenario: Expired lock does not protect an old row
- **WHEN** a row has `updated_at` 8 days ago and `locked_until` 7 days ago
- **THEN** the row SHALL be deleted

#### Scenario: Recent row survives
- **WHEN** a row has `updated_at` 6 days ago
- **THEN** the row SHALL remain

#### Scenario: Batching
- **WHEN** 2,500 old unlocked rows exist
- **THEN** the run SHALL delete all 2,500 in 3 statements (1,000, 1,000, 500) and report `deleted: 2500`

#### Scenario: Run cap
- **WHEN** 150,000 old unlocked rows exist and the batch cap is 100 batches of 1,000
- **THEN** one run SHALL delete exactly 100,000 and the next run SHALL delete the rest

#### Scenario: Lock level is not lost early
- **WHEN** a key reached lock level 3 and was last touched 2 days ago
- **THEN** the cleanup SHALL keep the row (2 days is under the 7-day retention), and the next sign-in failure SHALL see lock level 3 or the lock decay rule, not 0

### Requirement: Retention cannot be shorter than the longest lock plus a window
At start-up `SIGNIN_THROTTLE_RETENTION_SECONDS` SHALL be at least `SIGNIN_LOCK_MAX_SECONDS + SIGNIN_WINDOW_SECONDS` (87,300 with defaults); a smaller value SHALL stop the start-up naming the variable.

#### Scenario: Too short
- **WHEN** `SIGNIN_THROTTLE_RETENTION_SECONDS=3600` with default lock and window
- **THEN** config loading SHALL fail with a message naming `SIGNIN_THROTTLE_RETENTION_SECONDS`

### Requirement: A scheduled Lambda with a minimal environment
`serverless.yml` SHALL define function `throttleCleanup` with handler `dist/src/handlers/cleanup.handler`, schedule `rate(1 day)` with `enabled: ${param:schedulesEnabled}`, and an environment of exactly `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_PLATFORM_USER`, `DB_PLATFORM_PASSWORD`, `ADAPTERS`, `SIGNIN_THROTTLE_RETENTION_SECONDS`, `SIGNIN_WINDOW_SECONDS`, `SIGNIN_LOCK_MAX_SECONDS`. It SHALL NOT receive the tenant database password, `K1_SERVICE_KEY` or `SIGNIN_THROTTLE_KEY`. The handler SHALL log the deleted count only, SHALL raise a run error when the database cannot be reached, and SHALL refuse to run outside the `local` adapters like the other handlers.

#### Scenario: Environment is minimal
- **WHEN** the config test reads `functions.throttleCleanup.environment` of `serverless.yml`
- **THEN** the key set SHALL equal the nine names above and no `${ssm:` SHALL appear in `serverless.yml`

#### Scenario: Not scheduled on the local stage
- **WHEN** the test resolves `schedulesEnabled` for stage `local`
- **THEN** it SHALL be false, and for stage `dev` it SHALL be true

#### Scenario: Runtime needs only its variables
- **WHEN** `loadCleanupConfig` is called with only the nine variables
- **THEN** it SHALL succeed, and with `DB_PLATFORM_PASSWORD` missing it SHALL fail naming that variable

#### Scenario: Log line carries no key
- **WHEN** a run deletes 3 rows with a captured logger
- **THEN** the log SHALL contain the number 3 and no 64-character hex string

#### Scenario: Database down
- **WHEN** the pool cannot connect
- **THEN** the handler SHALL throw a run error whose message names the error type only

#### Scenario: Package contains the handler
- **WHEN** `check-handlers-built` runs after `npm run build`
- **THEN** it SHALL find `dist/src/handlers/cleanup.js` and the packaged zip allow-list `dist/src/**` SHALL include it

### Requirement: Local command
`npm run throttle:cleanup` SHALL run the same function against the configured database and print `deleted: <n>`.

#### Scenario: Command prints the count
- **WHEN** the command runs against a database with 2 old rows
- **THEN** it SHALL exit 0 and print `deleted: 2`
