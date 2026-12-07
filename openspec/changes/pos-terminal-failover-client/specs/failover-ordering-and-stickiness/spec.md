# Capability: failover-ordering-and-stickiness

`packages/fiscal-client` (`order.ts`, `failover.ts`). Design D1 to D3. ADR-007 layers 2 and 7. Tests use three test-signer instances behind in-memory fetches and a fake clock.

## ADDED Requirements

### Requirement: Instance order and candidates
Targets SHALL be ordered `local`, `standby`, `cloud` whatever the configuration order, a kind configured twice SHALL be a configuration error, the primary SHALL be the first target, and `candidates()` SHALL skip a target whose fresh probe is not ready while keeping it at the end of the list.

#### Scenario: Order
- **WHEN** the targets are configured as cloud, local, standby
- **THEN** the order SHALL be local, standby, cloud

#### Scenario: Duplicate kind
- **WHEN** two `standby` targets are configured
- **THEN** creation SHALL fail with `TARGET_KIND_DUPLICATE`

#### Scenario: Primary down by a fresh probe
- **WHEN** the local probe (10 s old) is not ready
- **THEN** a new request SHALL go to the standby first and the local SHALL be last in the list

#### Scenario: Stale probe
- **WHEN** the local probe is 40 s old and not ready
- **THEN** the local SHALL still be tried first (a stale probe is not a reason to skip)

#### Scenario: No local instance
- **WHEN** only the cloud is configured
- **THEN** the cloud SHALL be the primary and the level `N0` while it is ready

### Requirement: Which errors move to the next instance
An error with `retryHint` `other_instance` SHALL continue with the next candidate with the same `inDoubt` value; `UNAUTHENTICATED` and `DEVICE_REVOKED` from a local or standby target SHALL flag the target and continue; `UNAUTHENTICATED` from the cloud SHALL be returned; `retryHint` `none` SHALL be returned; an unknown outcome SHALL stop the loop and be returned.

#### Scenario: Lease exhausted
- **WHEN** the local answers `LEASE_EXHAUSTED`
- **THEN** the standby SHALL be asked next with `inDoubt` unchanged, and the local SHALL have stored nothing

#### Scenario: Validation error
- **WHEN** the local answers `VALIDATION_ERROR`
- **THEN** it SHALL be returned and no other instance SHALL be asked

#### Scenario: Not registered on the local
- **WHEN** the local answers `UNAUTHENTICATED`
- **THEN** the local SHALL be flagged `NOT_REGISTERED`, the standby or cloud SHALL be asked, and the local SHALL be skipped for signing until registered

#### Scenario: Cloud unauthenticated
- **WHEN** the cloud answers `UNAUTHENTICATED`
- **THEN** the error SHALL be returned and no other instance SHALL be asked

#### Scenario: Unknown outcome
- **WHEN** the local times out
- **THEN** the loop SHALL stop, no second instance SHALL be asked, `suspect(key)` SHALL be `local`, and the error SHALL be returned unchanged

#### Scenario: All fail definitely
- **WHEN** local, standby and cloud each answer an `other_instance` error
- **THEN** the result SHALL be `NO_INSTANCE` with `details.tried` listing the 3 kinds and codes, and the event `SIGN_BLOCKED` SHALL be written once

### Requirement: Sticky failover
After a success on a target that is not the primary the terminal SHALL stay on that target for new requests until the primary's probe has been ready continuously for `stabilitySeconds` (120), any not-ready probe resetting the count.

#### Scenario: Stays on the fallback
- **WHEN** a sale is signed on the standby and the local probes ready for 119 s
- **THEN** the next request SHALL still start on the standby

#### Scenario: Returns after 120 s
- **WHEN** the local has been ready for 120 s continuously
- **THEN** the sticky state SHALL clear and the next request SHALL start on the local

#### Scenario: Probe resets the count
- **WHEN** the local is ready for 100 s, not ready once, then ready for 100 s
- **THEN** the sticky state SHALL remain

#### Scenario: Anti-flapping
- **WHEN** the local alternates ready and not ready every 30 s for 10 minutes while the standby stays ready
- **THEN** exactly 1 transition to `N1` SHALL occur and the level SHALL never return to `N0`

#### Scenario: Restart
- **WHEN** the terminal restarts while sticky
- **THEN** the first request SHALL start from the primary and one failure SHALL move it again

### Requirement: The level and the supervisor warning
`level()` SHALL be `N0` when the instance in use is the primary, `N1` when it is a fallback, and `BLOCKED` when no target is ready, `warnSupervisor` SHALL be true at `N1` and `BLOCKED`, and no value `N2` SHALL exist in the code or in any event.

#### Scenario: Truth table
- **WHEN** the local is ready, then not ready with the standby ready, then all not ready
- **THEN** the levels SHALL be `N0`, `N1` and `BLOCKED` and `warnSupervisor` SHALL be false, true and true

#### Scenario: Status slot
- **WHEN** the slot of P24 renders each level
- **THEN** it SHALL show `N0`, `N1` with the instance kind, and "no signing service", with icon and text

#### Scenario: No N2
- **WHEN** the package source and the event type list are searched for `N2`
- **THEN** none SHALL be found

### Requirement: Counters
`counters(events)` SHALL return counts per event type (`SIGN_IN_DOUBT`, `SIGN_FAILED_OVER`, `SIGN_RESENT_IN_DOUBT`, `SIGN_UNCHECKED`, `SIGN_PAIR_SUSPECTED`, `SIGN_RESOLVED` by `via`, `SIGN_BLOCKED`) and per instance kind, and each event SHALL be written once per signing key and type.

#### Scenario: Repeat passes
- **WHEN** the same in-doubt key is processed 10 times
- **THEN** the counters SHALL show 1 for each event type it triggered

#### Scenario: Payloads
- **WHEN** the events are serialised
- **THEN** they SHALL hold identifiers, kinds and numbers only and no document body or receiver
