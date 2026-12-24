# Capability: in-doubt-resolution

`packages/fiscal-client` (`failover.ts`, `resolution.ts`). Design D3 to D5. ADR-007 layers 2, 3 (terminal half), 4 and 7. Risk R-2.

## ADDED Requirements

### Requirement: The resend carries the in-doubt flag
`sign` SHALL set `inDoubt` true when the caller set it, when `suspect(signingKey)` holds, or when the journal entry for the key has the stored state `IN_DOUBT` (S-1 amendment A-6), so the flag survives a restart with no age rule, and SHALL call `markInDoubt` with reason `UNKNOWN_OUTCOME` when a call ends in an unknown outcome.

#### Scenario: After an unknown outcome
- **WHEN** the local timed out, consult found nothing reachable and the call is repeated
- **THEN** the request to the next instance SHALL carry `inDoubt` true

#### Scenario: After a restart
- **WHEN** the journal entry has state `IN_DOUBT` and `sign` is called in a fresh process
- **THEN** the request SHALL carry `inDoubt` true

#### Scenario: Old but not marked
- **WHEN** the journal entry is `REQUESTED`, 60 s old, and no suspect exists
- **THEN** `inDoubt` SHALL be false (the flag never depends on age; P24 marks the entry at the expiry of the bounded wait)

#### Scenario: Unknown outcome marks the entry
- **WHEN** the local answers `REQUEST_TIMEOUT` and the loop stops
- **THEN** the journal entry SHALL be `IN_DOUBT` with `inDoubtReason` `UNKNOWN_OUTCOME` and a second unknown outcome SHALL leave it unchanged

#### Scenario: First reason wins
- **WHEN** P24 marked the entry `IN_DOUBT` with reason `WAIT_EXPIRED` and later the local answers `REQUEST_TIMEOUT` so the gateway calls `markInDoubt` with reason `UNKNOWN_OUTCOME` (and the reverse order in a second case)
- **THEN** the second call SHALL be a no-op, `get(key)` SHALL keep the first `inDoubtAt` and `inDoubtReason` (`WAIT_EXPIRED` in the first case, `UNKNOWN_OUTCOME` in the second), no error SHALL be raised and the request SHALL still carry `inDoubt` true (E4 amendment A-6)

#### Scenario: Fresh request
- **WHEN** the journal entry is `REQUESTED`, 2 s old and no suspect exists
- **THEN** `inDoubt` SHALL be false

#### Scenario: Definite error does not make it in doubt
- **WHEN** the local answers `LEASE_EXPIRED` and the standby is asked
- **THEN** the request to the standby SHALL carry `inDoubt` false

### Requirement: Query by key across instances
`consult` SHALL ask the instance of the unknown attempt first with the full bounded query (3 attempts, at most 11,000 ms) and each other instance once (3,000 ms), for a worst case of 17,000 ms, and SHALL aggregate as in design D4.

#### Scenario: Timing
- **WHEN** every instance fails by timeout
- **THEN** the elapsed fake time SHALL be at most 17,000 ms and the result SHALL be an error `NO_INSTANCE`

#### Scenario: Signed on the primary
- **WHEN** the local answers `signed` on the second attempt
- **THEN** the other instances SHALL not be asked and `SIGN_RESOLVED` `via` `CONSULT` SHALL be written

#### Scenario: Not found everywhere
- **WHEN** all three answer `not_found`
- **THEN** the result SHALL be `ok` `not_found` and `suspect` SHALL be cleared

#### Scenario: Not found where reachable
- **WHEN** the local is unreachable and the standby and cloud answer `not_found`
- **THEN** the result SHALL be `ok` `not_found` and `suspect` SHALL be kept so the next `sign` carries `inDoubt` true

#### Scenario: Payload hash differs
- **WHEN** an instance answers `signed` with another payload hash
- **THEN** the result SHALL be returned for P10 to refuse with `PAYLOAD_HASH_DIFFERS` and `SIGN_RECONCILE_DIFFERENCE` SHALL be written

#### Scenario: Two instances signed
- **WHEN** the instance asked first does not answer `signed` (unreachable or `not_found`) and two others both answer `signed` for the key (a `signed` from the instance asked first is returned at once, so the others are not asked)
- **THEN** the central active document SHALL be fetched and returned, or, with the central unreachable, the first in order, and `SIGN_PAIR_SUSPECTED` SHALL be written

### Requirement: Signed elsewhere is resolved to the surviving document
On `KEY_SIGNED_ELSEWHERE` or a `known_elsewhere` consult the terminal SHALL consult the named instance kind when configured and ready, else fetch the central document, SHALL return a synthetic `sign` response (`result` `replayed`, `registryCheck` `checked`, `resolvedVia`), and SHALL write `SIGN_RESOLVED` with `via` and, for `pair_open`, `SIGN_PAIR_SUSPECTED`.

#### Scenario: Consult the named instance
- **WHEN** the standby answers `known_elsewhere` naming the local and the local is reachable and answers `signed`
- **THEN** the local's document SHALL be returned with `resolvedVia` `CONSULT` and 0 new numbers SHALL be consumed anywhere

#### Scenario: Central fetch
- **WHEN** the local is unreachable and the central fetch returns the local's document
- **THEN** the synthetic response SHALL carry that document, `resolvedVia` `FETCH`, and P10 SHALL complete the sale and print from it

#### Scenario: Pair open
- **WHEN** the fetched `registryState` is `pair_open`
- **THEN** `SIGN_PAIR_SUSPECTED` SHALL be written

#### Scenario: Cannot resolve
- **WHEN** the named instance is unreachable and the central fetch fails
- **THEN** the original error SHALL be returned, P10 SHALL treat it as retryable, and a later retry SHALL succeed once either path works

#### Scenario: Hash check
- **WHEN** the fetched document's payload hash differs from the journalled request's
- **THEN** `PAYLOAD_HASH_DIFFERS` SHALL be raised and no sale SHALL complete

### Requirement: Registry unreachable
When the instance answers `REGISTRY_UNREACHABLE` the loop SHALL stop and return it (the tenant option fail-closed, enforced by the instance); when the instance signs with `registryCheck` `unchecked` after an in-doubt resend the terminal SHALL write `SIGN_UNCHECKED` and count it.

#### Scenario: Fail closed
- **WHEN** the standby answers `REGISTRY_UNREACHABLE` to an in-doubt resend
- **THEN** no other instance SHALL be asked, no document SHALL exist anywhere, P10 SHALL show a retrying state, and when the registry returns the retry SHALL produce exactly 1 document

#### Scenario: Availability default
- **WHEN** the standby signs with `registryCheck` `unchecked` after an in-doubt resend
- **THEN** the sale SHALL complete, `SIGN_UNCHECKED` SHALL be written once and the counter SHALL read 1

#### Scenario: Not in doubt, unchecked
- **WHEN** a first, non-doubtful request is signed unchecked
- **THEN** no `SIGN_UNCHECKED` event SHALL be written

### Requirement: No instance means no document
When no instance can be reached, `sign` and `consult` SHALL return `NO_INSTANCE`, nothing SHALL be resent, `SIGN_BLOCKED` SHALL be written, and the sale SHALL stay blocked and suspendable.

#### Scenario: All stopped
- **WHEN** local, standby and cloud are stopped
- **THEN** the P10 outcome SHALL be `RETRYABLE` `NO_INSTANCE` or `IN_DOUBT_UNRESOLVED`, 0 documents SHALL exist, and the sale SHALL be suspendable through P08

#### Scenario: Restored
- **WHEN** an instance returns
- **THEN** the retry SHALL complete the sale with one document
