# Capability: fiscal-readiness-and-level

`packages/fiscal-client` (`probe.ts`, `readiness.ts`) and the signing status slot. Design D4, D8. Phase 2S criterion 7 (no instance reachable: no document, sale blocked), `FiscalGateway.readiness`.

## ADDED Requirements

### Requirement: Readiness follows the last probe and its age
`readiness()` SHALL be `ready` only when the last probe answered `status: ok` with `"1"` in `supportedApiVersions` and is at most 30,000 ms old, and SHALL otherwise carry the reason and detail of the table in design D4.

#### Scenario: Healthy
- **WHEN** the last probe is `ok` with `supportedApiVersions` `["1"]` 5 s ago
- **THEN** `ready` SHALL be true, `reason` `OK`, `detail` null and the level `N0`

#### Scenario: Unavailable
- **WHEN** the last probe is `unavailable`, or timed out, or HTTP 503
- **THEN** `ready` SHALL be false and `reason` `NO_INSTANCE`

#### Scenario: Degraded with a lease blocker
- **WHEN** the probe is `degraded` and the status call lists the blocker `lease_expired`
- **THEN** `reason` SHALL be `LEASE_EXPIRED` and `detail` `lease_expired`

#### Scenario: Degraded with another blocker
- **WHEN** the blocker is `custody_locked`
- **THEN** `reason` SHALL be `UNKNOWN` and `detail` `custody_locked`

#### Scenario: Unsupported version
- **WHEN** the probe is `ok` with `supportedApiVersions` `["2"]`
- **THEN** `ready` SHALL be false, `updateRequired` true and `detail` `API_VERSION`

#### Scenario: Stale
- **WHEN** the last probe is 31 s old, or none exists
- **THEN** `ready` SHALL be false with `reason` `UNKNOWN` and `detail` `STALE`

#### Scenario: Boundary
- **WHEN** the probe is exactly 30,000 ms old, then 30,001 ms
- **THEN** `ready` SHALL be true and then false

### Requirement: Probing cadence and on-demand probe
The terminal provider SHALL probe every 10,000 ms while the checkout or pay screen is open, SHALL probe at once when the pay screen opens or when a `sign` answers with `retryHint` `other_instance`, and the pay screen SHALL wait for that probe for at most 2,000 ms before deciding.

#### Scenario: Cadence
- **WHEN** a fake timer advances 60 s with the checkout open
- **THEN** 6 probes SHALL have run (plus the first at once)

#### Scenario: Screen closed
- **WHEN** neither screen is open
- **THEN** no timer probe SHALL run

#### Scenario: Pay screen opens with a stale probe
- **WHEN** the pay screen opens 40 s after the last probe
- **THEN** one probe SHALL run before the readiness is read

#### Scenario: Rate limit
- **WHEN** the health route answers 429
- **THEN** the previous state SHALL be kept and the next probe time SHALL not move earlier

### Requirement: No instance means no document and the sale is blocked
With `readiness().ready` false the first tender SHALL be refused (P10), a sale already in `AWAITING_DOCUMENT` SHALL stay blocked, and nothing SHALL create a document or complete a sale; the cart SHALL remain suspendable.

#### Scenario: Instance stopped
- **WHEN** the test signer handler is stopped and a sale reaches the pay screen
- **THEN** the pre-flight SHALL refuse with `NO_SIGNING_SERVICE` `NO_INSTANCE`, the store SHALL hold 0 tenders, and the sale, taken back to the cart, SHALL be suspendable (`F6` of the cart)

#### Scenario: Instance stops after the tender
- **WHEN** the handler stops after the cash tender (the connection fails, so the outcome of the `sign` is unknown, design D2)
- **THEN** `requestDocument` SHALL return `IN_DOUBT_UNRESOLVED` with reason `TRANSPORT_ERROR` after the bounded query by key also fails (`RETRYABLE` `NO_INSTANCE` is what it returns when the instance or its relay answers `NO_INSTANCE`), the sale SHALL stay `AWAITING_DOCUMENT`, no `SALE` queue entry SHALL exist, and once the instance is back the same request SHALL complete the sale with one number

#### Scenario: No contingency level
- **WHEN** no instance is reachable
- **THEN** no document SHALL be issued by any path and no value `N2` SHALL be shown or emitted

### Requirement: The status slot
The signing status slot SHALL show, with icon and text, `N0` and the instance kind when ready, "no signing service" when not ready, "update required" when `updateRequired`, and SHALL announce a change in a polite live region.

#### Scenario: Three states
- **WHEN** the slot renders ready, not ready and update required
- **THEN** each SHALL show its text and a distinct icon and never colour alone

#### Scenario: Announcement
- **WHEN** readiness changes from ready to not ready
- **THEN** the live region SHALL announce it once

#### Scenario: Bad slot is isolated
- **WHEN** the slot throws during render
- **THEN** the shell's error marker SHALL show and the other slots SHALL render
