# Capability: cloud-counter-contention

`services/cloud-instance/tests/contention/`. Detail in `design.md` D7. Risk R-1 guard (d, cloud part); acceptance criterion 1 of Phase 2S at this scale. The 50,000-request run across three instances is M08 and P23.

## ADDED Requirements

### Requirement: Concurrent executions never repeat or skip a number
With N simulated execution environments (one connection each) and C concurrent requests, every committed number SHALL be unique, inside the lease, and contiguous, and the document, key, outbox and audit counts SHALL be equal.

#### Scenario: Run A (test plug-in)
- **WHEN** 2,000 distinct keys are signed at concurrency 50 against a lease 1 to 100,000
- **THEN** the numbers SHALL be exactly 1 to 2,000, `used` SHALL be 2,000 and all four counts SHALL be 2,000

#### Scenario: Run B (Chile plug-in)
- **WHEN** the same run uses the Chile plug-in with seeded 1,024-bit keys
- **THEN** the same assertions SHALL hold and p50 and p95 SHALL be recorded in the report

#### Scenario: Run C (replays)
- **WHEN** 1,000 requests carry 200 distinct keys five times each at concurrency 20
- **THEN** exactly 200 documents SHALL exist with numbers 1 to 200 and 800 answers SHALL be `replayed`

#### Scenario: Run D (three tenants)
- **WHEN** 3 tenants each send 500 requests at concurrency 30 in total
- **THEN** each tenant's numbers SHALL be 1 to 500 and no tenant SHALL see another's row

#### Scenario: Run E (exhaustion)
- **WHEN** 300 requests hit a lease of 100 at concurrency 20
- **THEN** exactly 100 SHALL succeed with numbers 1 to 100 and 200 SHALL answer `LEASE_EXHAUSTED`

#### Scenario: Run F (killed executions)
- **WHEN** 20 times a backend is terminated with `pg_terminate_backend` after the number was taken, during 200 requests
- **THEN** no number SHALL be duplicated, none skipped, and every retried key SHALL end with one document

#### Scenario: Overlapping lease fails the test
- **WHEN** the harness is given a deliberately overlapping second lease
- **THEN** installation SHALL fail with `LeaseOverlapError` and a run that bypasses it by raw SQL SHALL fail on the exclusion constraint (the test asserts both)

### Requirement: Database-backed limiter
The cloud limiter SHALL count per tenant, terminal and minute in `rate_window` with one atomic statement.

#### Scenario: Limit
- **WHEN** `maxPerMinute` is 5 and 8 concurrent requests arrive from one terminal in one minute
- **THEN** exactly 5 SHALL pass and 3 SHALL answer `RATE_LIMITED` with `retryAfterSeconds` between 1 and 60

#### Scenario: Boundary behaviour documented
- **WHEN** 5 requests arrive in the last second of a minute and 5 in the first second of the next
- **THEN** all 10 SHALL pass (fixed window) and the test SHALL name this behaviour as accepted

#### Scenario: Cleanup
- **WHEN** 1,000 requests run
- **THEN** rows older than 10 minutes SHALL be deleted opportunistically and the table SHALL not grow without bound
