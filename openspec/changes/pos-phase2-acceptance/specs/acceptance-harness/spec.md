# Capability: acceptance-harness

The stack, the preconditions, the order, the determinism and the safety rules of the acceptance run. Rationale in `design.md` D1 to D3, D9, D10.

## ADDED Requirements

### Requirement: The run starts only from a verified baseline
Before any criterion runs, the stack script SHALL check and record: every change of the job merged into `factory/027-phase2-pos-and-signing` of the five repositories (P22 may be absent); `npm run verify` green in each repository, one database at a time; `bash scripts/check-shared-drift.sh --require-all` exit 0 in the three Phase 1 repositories; the vendor drift check of POS green; release tags `fiscal-port-v1.0.0` and `k2-device-v1.0.0` present; `docker ps` and `docker volume ls` free of resources named `027-*`; the five commit ids. Any failure SHALL stop the run with a message naming the check.

#### Scenario: All checks pass
- **WHEN** `node scripts/acceptance/stack.mjs up --check-only` runs on the integrated branches
- **THEN** it SHALL print the five commit ids and `baseline ok` and exit 0

#### Scenario: A sibling is missing
- **WHEN** `../CC_SUIT_MFL` does not exist
- **THEN** the script SHALL exit 1 naming `required sibling not found: ../CC_SUIT_MFL`

#### Scenario: Leftover container
- **WHEN** a container of project `027-wave-5` still exists
- **THEN** the script SHALL exit 1 naming the container

#### Scenario: The drift gate uses the flag
- **WHEN** a test greps `scripts/acceptance/stack.mjs`
- **THEN** it SHALL contain `--require-all`

### Requirement: One environment, one teardown, a measured budget
`stack.mjs up` SHALL start the five PostgreSQL containers, the services and the container instances on the ports of `parallel-plan.md` section 1, bound to `127.0.0.1`, one compose project per repository with the prefix `027-acc`, and `stack.mjs down` SHALL remove every container, volume and network of the prefix and every temporary folder it created. `docker stats` SHALL be sampled every 5 seconds into `reports/<date>-resources.csv`. A sample above 5.0 GB resident SHALL mark the run LIMITED in every report written afterwards.

#### Scenario: Ports on loopback
- **WHEN** `stack.mjs status` runs after `up`
- **THEN** every published port SHALL show host IP `127.0.0.1` and none of the plan's ports SHALL be reported in conflict

#### Scenario: Teardown leaves nothing
- **WHEN** `stack.mjs down` finishes
- **THEN** `docker ps -a`, `docker volume ls` and `docker network ls` SHALL show no resource with the prefix `027-acc` and the temporary folder SHALL not exist

#### Scenario: Resource sampling
- **WHEN** a run lasts 10 minutes
- **THEN** the CSV SHALL hold at least 100 sampling instants (about 120), each with one row per running container holding timestamp, container name and memory

#### Scenario: Budget exceeded
- **WHEN** a sample shows 5.2 GB
- **THEN** the next report SHALL carry the label LIMITED and the run SHALL not start another heavy criterion

#### Scenario: Port already in use
- **WHEN** port 3300 is held by another process
- **THEN** `up` SHALL exit 1 naming the port and start nothing

### Requirement: Criteria run in a fixed order and are independent
The order SHALL be: P-1, P-2, P-3, P-4, P-5, P-6, P-7, P-9, P-10, P-12, P-13, S-2, S-3, S-4, S-5, S-6, S-7, S-8, S-9, S-10, then P-11 and S-1, then the skew matrix, then the web suites; P-8 is measured during P-1. Each criterion SHALL start from a freshly seeded data set, SHALL write its own report when it ends and SHALL be repeatable alone with `run.mjs <id>`.

#### Scenario: Order printed
- **WHEN** `node scripts/acceptance/run.mjs --dry-run all` runs
- **THEN** it SHALL print the 23 criteria, the skew matrix and the web suites in the order above with their seeds and targets, and start nothing

#### Scenario: One criterion alone
- **WHEN** `run.mjs P-4` runs on a started stack
- **THEN** it SHALL run only P-4 and write only its report

#### Scenario: A failure does not stop the others
- **WHEN** P-6 ends NOT MET
- **THEN** P-7 SHALL still run and the summary SHALL list P-6 as NOT MET

### Requirement: Seeds, targets and oracles are fixed and visible
Every random choice SHALL take its seed from `tests/acceptance/seeds.json`; every undecided number SHALL be read from `tests/acceptance/targets.json` with `status` `DECIDED` or `PLACEHOLDER` and a `source`; values a criterion checks (totals, base quantities, number ranges, rounding) SHALL be computed by an oracle in `tests/acceptance/oracle/` that imports neither the domain library nor `numbering` nor the fiscal port. A dependency test SHALL fail when the oracle imports any of them.

#### Scenario: Targets file content
- **WHEN** the test reads `targets.json`
- **THEN** it SHALL hold scan-to-line 150 ms PLACEHOLDER, signing p95 500 ms (local) and 1,500 ms (cloud) PLACEHOLDER, propagation 20,000 ms DECIDED (round 5), reference sizing 24 terminals PLACEHOLDER, each with a `source`

#### Scenario: Seed reproduces
- **WHEN** a criterion runs twice with the same seed on a fresh data set
- **THEN** the generated inputs (sale scripts, baskets, kill instants, price changes) SHALL be byte-identical

#### Scenario: Oracle is independent
- **WHEN** the dependency test lists the imports of `tests/acceptance/oracle/**`
- **THEN** none SHALL resolve to `vendor/pos-domain`, `packages/numbering`, `packages/fiscal-port` or `packages/test-signer`

### Requirement: Safety rules hold for the whole run
The environment of every signing and dispatch call SHALL be `certification` and explicit. The stack script SHALL refuse to start when any environment variable or configuration file names a production authority endpoint, a production certificate path or the value `PRODUCTION`. Certificates and numbering authorizations SHALL be generated at run time into a temporary folder and removed by `down`. No call SHALL reach the real authority or the real bridge. At the end the harness SHALL scan all logs and reports for private key markers (`-----BEGIN`, `<RSASK>`), 13 to 19 digit Luhn-valid runs, 10-digit enrolment PINs issued during the run, bearer tokens and refresh tokens, and any hit SHALL fail the run.

#### Scenario: Production value refused
- **WHEN** `SII_ENVIRONMENT=PRODUCTION` is set and `up` runs
- **THEN** it SHALL exit 1 naming the variable and start nothing

#### Scenario: Explicit environment
- **WHEN** a signing request without an environment is sent through the harness helper
- **THEN** the helper SHALL refuse it (no default)

#### Scenario: Production request refused by the instance
- **WHEN** one signing request with environment `production` is sent to the local instance
- **THEN** the answer SHALL be a refusal with the M12 guard code and no number SHALL be consumed (the counter before and after are equal)

#### Scenario: Log scan finds a planted secret
- **WHEN** a control log line holding a PEM header is added to the scanned folder
- **THEN** the scan SHALL report 1 hit (proves the scan works) and the real logs SHALL report 0

#### Scenario: Bridge double is the contract
- **WHEN** the stack self-test compares the operations of the bridge double with `../DTE-SII-BRIDGE/docs/api-spec.yml`
- **THEN** every operation the outbox uses SHALL exist in both with the same required fields, or the run SHALL stop with a spec update against M09

### Requirement: Product code is not edited to pass
P23 SHALL write only under its owned paths. A criterion that fails SHALL produce a finding (criterion, seed, command, observed value, expected value, owning change) and no file outside `tests/acceptance`, `tests/skew`, `scripts/acceptance`, `docs/acceptance.md` and the reports SHALL change. `scripts/check-lane-ownership.mjs` SHALL pass for the P23 lane (it needs the P23 row of OQ-P23-6).

#### Scenario: Lane check
- **WHEN** the lane check runs after the criteria
- **THEN** it SHALL exit 0, and a test commit touching `packages/pos-core/src/sale/index.ts` SHALL make it exit 1

#### Scenario: No import from product to acceptance
- **WHEN** the boundary test scans `apps/`, `packages/` and `services/`
- **THEN** none SHALL import from `tests/acceptance` or `tests/skew`
