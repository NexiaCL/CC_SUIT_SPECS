# Capability: sale-key-registry

`services/outbox/src/registry/`, `services/local-instance/src/extensions/registry-client/`, `services/cloud-instance/src/extensions/registry-check/`. Operations `publishRegistryEntries`, `lookupRegistryKey`. Detail in `design.md` D1 to D3, D5, D7. ADR-007 layers 3 and 4.

## ADDED Requirements

### Requirement: Publish records entries and detects a second publisher without erroring
`publishRegistryEntries` SHALL take 1 to 200 entries, SHALL take the instance id from the credential, SHALL answer per entry `recorded`, `duplicate` or `pair_detected` (with `pairId`), and SHALL never answer an error for a second publisher. Its 200 answer SHALL carry `settings` (`InstanceRegistrySettings`, S-1 amendment A-19) with the same value and `version` rule as the `relayDocuments` answer of M09.

#### Scenario: Record and repeat
- **WHEN** an instance publishes 50 entries and then the same 50
- **THEN** the first answer SHALL have 50 `recorded` and the second 50 `duplicate`

#### Scenario: Second instance, same key
- **WHEN** instance A publishes key K with number 17 and instance B publishes K with number 402
- **THEN** B's answer SHALL be `pair_detected` with a `pairId` and the HTTP status SHALL be 200

#### Scenario: Same instance, same key, another number
- **WHEN** one instance publishes K with number 17 and later K with number 18
- **THEN** the second SHALL be `pair_detected`

#### Scenario: Limits and scope
- **WHEN** 201 entries are sent, or a terminal id of another store is used, or a user token calls publish
- **THEN** the answers SHALL be 422 `VALIDATION_FAILED`, an item-level refusal and 401 respectively, and nothing SHALL be recorded for the refused items

### Requirement: Lookup returns the active entry and is uniform when unknown
`lookupRegistryKey` SHALL return the `RegistryRecord` of the active entry with `pairOpen`, and a single 404 body for an unknown key and for a key outside the caller's tenant or store.

#### Scenario: Active is the first
- **WHEN** A and B have published K and the pair is open
- **THEN** the record SHALL be A's with `pairOpen` true

#### Scenario: After resolution
- **WHEN** the pair is resolved keeping B's document
- **THEN** the record SHALL be B's with `pairOpen` false

#### Scenario: Uniform 404
- **WHEN** an unknown key, a key of another store, and a key of another tenant are looked up
- **THEN** all three SHALL answer the same 404 body

### Requirement: The cloud checks, the primary only publishes, the standby checks
The cloud extension SHALL provide `RegistryClient` and the capability `registry-check`. The local extension SHALL run the publisher for every kind and SHALL provide the client and the capability only when the instance kind is `standby`. A timeout or a 5xx SHALL be `unreachable`, a 404 `unknown`, a record `known`; none SHALL throw.

#### Scenario: Four paths through the cloud engine
- **WHEN** the fake outbox answers a record, a 404, a 503 with `inDoubt` false, and a 503 with `inDoubt` true and fail-closed configured
- **THEN** the results SHALL be `KEY_SIGNED_ELSEWHERE`, `checked`, `unchecked` with a signed document, and `REGISTRY_UNREACHABLE` with no number consumed

#### Scenario: Primary does not check
- **WHEN** the local instance of kind `local` signs with the registry down
- **THEN** `registryCheck` SHALL be `not_applicable` and signing SHALL not be delayed

#### Scenario: Publisher never blocks signing
- **WHEN** the registry is down for 10 minutes while 100 documents are signed locally
- **THEN** all 100 SHALL be signed, and after the registry returns all 100 entries SHALL be published exactly once each (duplicates are acknowledged, not errors)

#### Scenario: Timeout bound
- **WHEN** the registry answers after 2,001 ms
- **THEN** the lookup SHALL return `unreachable` at 2,000 ms

#### Scenario: Conformance
- **WHEN** the `mfl-cloud` target runs with the extension
- **THEN** the 5 registry-check cases (FP-S25 to FP-S28, FP-C04) SHALL pass, for 62 passing cases in all

#### Scenario: Unchecked is audited
- **WHEN** a document is signed `unchecked`
- **THEN** the instance audit entry SHALL be `document.signed.unchecked`

### Requirement: Fail-closed is a tenant option read from the answers, off by default (S-1 amendment A-19)
The instance SHALL read `failClosedOnInDoubt` from the `settings` member of the `publishRegistryEntries` and `relayDocuments` 200 answers, SHALL cache the member with the greatest `version`, SHALL use `FAIL_CLOSED_ON_IN_DOUBT` of its configuration (default false) until the first answer, and SHALL NOT call `getOutboxSettings`. The central setting `failClosedOnInDoubt` SHALL default to false.

#### Scenario: Default availability
- **WHEN** nothing is configured and the registry is down with `inDoubt` true
- **THEN** the instance SHALL sign with `registryCheck: "unchecked"`

#### Scenario: Operator value before the first answer
- **WHEN** `FAIL_CLOSED_ON_IN_DOUBT` is true, no answer has arrived and the registry is down with `inDoubt` true
- **THEN** the instance SHALL answer `REGISTRY_UNREACHABLE` and consume no number

#### Scenario: Central value replaces the operator value
- **WHEN** a publish answer carries `settings { failClosedOnInDoubt: false, version: 4 }` and the operator value is true, and the registry then goes down with `inDoubt` true
- **THEN** the instance SHALL sign `unchecked`

#### Scenario: Toggle reaches the instance without a restart
- **WHEN** the tenant sets `failClosedOnInDoubt` to true through `putOutboxSettings` and the next publish answer (within 1 s of the publisher loop) carries `version` 5
- **THEN** the next `inDoubt` request during a registry outage SHALL answer `REGISTRY_UNREACHABLE`

#### Scenario: Older version ignored, failure keeps the cache
- **WHEN** a late answer carries `version` 3 after `version` 5, or a call fails with a transport error
- **THEN** the cached value SHALL stay the one of `version` 5
