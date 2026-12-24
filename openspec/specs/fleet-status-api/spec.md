# fleet-status-api Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-fleet-dashboard. Update Purpose after archive.
## Requirements
### Requirement: HTTP client of the master feed head
The unit SHALL read the feed head and commit times of the master through an HTTP adapter of `MasterFeedHead`, with the service key header, an https base URL, a timeout and a response size cap.

#### Scenario: Head of a store
- **WHEN** the master answers `{ "latestSeq": 42, "committedAt": "2026-12-03T10:00:00.000Z" }` for the head route
- **THEN** `getHead` SHALL return `latestSeq` 42 and `committedAtMs` of that time, and the request SHALL carry `X-Service-Key`

#### Scenario: No entry
- **WHEN** the master answers 404, or `committedAt` is null
- **THEN** `getHead` SHALL return `null`

#### Scenario: Commit time of an entry
- **WHEN** the master answers `{ "seq": 7, "committedAt": "..." }`, or 404 `SEQ_NOT_FOUND`
- **THEN** `getCommitTime` SHALL return the time in ms, or `null`

#### Scenario: Master unavailable or hostile
- **WHEN** the master answers 500, a redirect, an invalid body, a body above the cap, or does not answer within the timeout
- **THEN** the call SHALL reject without leaking the key, and an `http` URL outside local SHALL be refused at configuration

