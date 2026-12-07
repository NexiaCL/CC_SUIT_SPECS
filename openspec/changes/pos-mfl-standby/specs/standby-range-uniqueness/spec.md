# Capability: standby-range-uniqueness

`services/local-instance/tests/standby-run/` (lane L13). Detail in `design.md` D7. Risk R-1 guard (d) at 10,000 requests; the 50,000-request run is P23. Whether the SII accepts a CAF split between instances is a user statement and UNCONFIRMED (OQ-3); the fallback is one CAF per instance.

## ADDED Requirements

### Requirement: No duplicate and every number inside its own range across primary, promoted standby and cloud
In a run of 10,000 requests with 8 concurrent terminals, a hard stop of the primary at request 4,000 and a promotion, all committed numbers of the three instances SHALL be pairwise distinct, each SHALL lie inside the range of the instance that issued it, and no number issued by the standby SHALL lie in the primary's range.

#### Scenario: Run
- **WHEN** the run executes with primary 1 to 20,000, standby 20,001 to 40,000 and cloud 40,001 to 60,000 and 10 percent of the traffic going to the cloud
- **THEN** the union of numbers SHALL have no duplicate, the standby's first number SHALL be 20,001, and the totals per instance SHALL be recorded in the report

#### Scenario: Seeds
- **WHEN** the run repeats with seeds 1, 2 and 3 for the timing of the kill
- **THEN** each run SHALL satisfy the same assertions

#### Scenario: Overlap is refused
- **WHEN** the standby's reserved lease starts at 19,000
- **THEN** promotion SHALL refuse with `LEASE_OVERLAP`, and a build that skips the check SHALL fail the run on a duplicate number (the test asserts both outcomes)

#### Scenario: Signing resumes
- **WHEN** the time from the `standby:promote` call to the first successful sign on the standby is measured
- **THEN** it SHALL be recorded in seconds in the report (a labelled placeholder, no threshold)

### Requirement: Memory budget of the lane
The lane SHALL run with two PostgreSQL containers capped at 256 MB each and SHALL leave no container or volume of its project after teardown.

#### Scenario: Budget
- **WHEN** `docker stats --no-stream` is sampled during the run
- **THEN** each PostgreSQL container SHALL stay below its limit and the peak total SHALL be recorded

#### Scenario: Teardown
- **WHEN** `docker compose -p 027-cc-suit-mfl-standby down -v` has run
- **THEN** `docker ps -a` and `docker volume ls` SHALL list nothing of the project
