# Capability: fiscal-port-conformance

The suite every implementation of the port must pass (roadmap 2.9: "the port contract test suite that Phase 2S
must also pass"). Package `packages/fiscal-port/conformance`. Case table in `design.md` D10.

## ADDED Requirements

### Requirement: Runner-neutral suite with capability tags
The suite SHALL export `listCases()`, `registerConformance(target, { describe, it })` and
`runPluginConformance(plugin, support)`, SHALL import no test runner and no assertion library of a runner, and
SHALL tag every case with the capabilities it requires from the set `base`, `lease`, `clock`, `limits`, `scope`,
`revocation`, `registry-check`, `outbox-control`, `http-binding`, `deterministic`. `listCases()` SHALL return
63 port cases with the ids FP-S01 to FP-S28, FP-C01 to FP-C05, FP-F01 to FP-F06, FP-R01 to FP-R09, FP-U01 to
FP-U08 and FP-X01 to FP-X07, and the count by capability of design D10.3.

#### Scenario: Case inventory
- **WHEN** a unit test calls `listCases()`
- **THEN** it SHALL return 63 cases with unique ids matching the ranges above and the capability counts base 33, lease 8, clock 1, limits 3, scope 3, revocation 1, registry-check 5, outbox-control 5, http-binding 3, deterministic 1

#### Scenario: Runs under Jest and under Vitest
- **WHEN** the suite is registered with the `describe` and `it` of Jest in MFL and of Vitest in a fixture project
- **THEN** both SHALL run the same case ids

### Requirement: Targets and required capabilities
A `ConformanceTarget` SHALL provide `name`, `kind`, a `port`, a `control`, a capability set containing `base`,
`reset()` and `close()`, and an `httpHandler` when it declares `http-binding`. The harness SHALL wrap the port so
that every request and response is validated against the schemas. A case whose capabilities are not all declared
SHALL be reported skipped with the missing capability; a skipped case that design D10.3 requires for that target
SHALL make the registration fail. The test signer SHALL pass all 63 cases in process and through its HTTP handler.
MFL local SHALL pass all cases requiring only base, lease, clock, limits, scope, revocation, outbox-control and
http-binding. MFL cloud SHALL additionally pass the `registry-check` cases once M10 delivers the registry.

#### Scenario: Test signer, in process
- **WHEN** the suite runs on the in-process test signer, which declares every capability except `http-binding`
- **THEN** 60 cases SHALL pass and FP-X03, FP-X04 and FP-X06 SHALL be reported skipped for the missing `http-binding`, which design D10.3 does not require of this target

#### Scenario: Test signer, through HTTP
- **WHEN** the suite runs on `test-signer-http`
- **THEN** all 63 cases SHALL pass

#### Scenario: Required case skipped
- **WHEN** a target of name `mfl-local` omits the capability `lease`
- **THEN** `registerConformance` SHALL fail with the list of required cases that were skipped

### Requirement: Control hooks are test-only
`ConformanceControl` SHALL be a test-build interface (`setClock`, `advanceClock`, `setLease`, `expireLease`,
`exhaustLease`, `renewLease`, `setLowThreshold`, `setLimits`, `revokeInstance`, `useCredential`, `seedRegistry`,
`setRegistry`, `setFailClosed`, `seedOtherTerminalDocument`, `advanceSubmission`). A target SHALL declare a
capability only if it implements all hooks of that capability. The hooks SHALL NOT be reachable through any
production route of an instance.

#### Scenario: Hook not implemented
- **WHEN** a target declares `lease` but `control.expireLease` is missing
- **THEN** the harness SHALL fail the registration naming the hook

#### Scenario: Control not exposed over HTTP
- **WHEN** the `http-binding` cases run against the handler of the test signer
- **THEN** no request SHALL reach a control function and `/fiscal/v1/control` SHALL answer 404

### Requirement: Cases assert exact behaviours
Each case SHALL assert the behaviour in its row of design D10.3 including, where the row says so, that no number
was consumed (by reading `folioStatus` before and after). FP-X01 SHALL validate every response of every other
case against the schemas and the catalogue (HTTP status and `retryHint` per code) and SHALL assert that no error
message or detail contains the receiver name or tax id used by the cases. FP-X02 SHALL scan every response for
the markers `PRIVATE KEY`, `BEGIN CERTIFICATE`, `<RSASK>`, `<CAF` and `password` (case-insensitive).

#### Scenario: Error catalogue enforcement
- **WHEN** a target answers `LEASE_EXPIRED` with HTTP 409
- **THEN** FP-X01 SHALL fail naming the code, the expected 503 and the received status

#### Scenario: No number consumed on rejection
- **WHEN** FP-S07 sends a request without `document.lines`
- **THEN** the case SHALL compare `folioStatus.used` before and after and fail if they differ

### Requirement: Plug-in conformance
`runPluginConformance` SHALL run 13 cases FP-P01 to FP-P13 of design D10.4 against any `CountryPlugin`, given a
`PluginSupport` with sample drafts for every kind, a deterministic `KeyAccess` factory and a `sha256Hex`. FP-P05
SHALL run 1,000 seeded random non-overlapping lease sets with a fixed seed and SHALL include a mutation case in
which one overlap is introduced and `checkLeaseSet` must report it. The Chile plug-in (M02) SHALL pass the same
cases.

#### Scenario: Seeded property
- **WHEN** FP-P05 runs twice
- **THEN** both runs SHALL generate the same 1,000 sets (fixed seed in the case file) and the same result

#### Scenario: Standard reason codes (FP-P13)
- **WHEN** FP-P13 runs on a plug-in whose `correctionPolicy.reasonCodes` includes the five codes of `STANDARD_CREDIT_NOTE_REASON_CODES`, and then on one that omits `PRICE_ERROR`
- **THEN** it SHALL pass for the first and fail for the second, naming `PRICE_ERROR`

#### Scenario: Overlap mutation
- **WHEN** one lease set contains two overlapping ranges
- **THEN** `checkLeaseSet` SHALL return a violation and the case SHALL treat a missing violation as a failure

### Requirement: Mutants prove the suite has teeth
`packages/test-signer/mutants/` SHALL export 10 mutated signers: `duplicate-number-concurrent`,
`replay-advances-counter`, `ignore-payload-mismatch`, `consume-number-on-validation-error`,
`ignore-lease-expiry`, `wrong-payload-hash`, `leak-key-marker`, `wall-clock-timestamp`,
`reconcile-other-terminal` and `number-outside-lease`. A test SHALL run the suite on each mutant and assert that
the case named in design D10.5 fails for it, and that the same case passes on the unmutated signer.

#### Scenario: Duplicate numbers caught
- **WHEN** the suite runs on `duplicate-number-concurrent`
- **THEN** FP-S06 SHALL fail

#### Scenario: Wall clock caught
- **WHEN** the suite runs on `wall-clock-timestamp` with the `deterministic` capability
- **THEN** FP-X05 SHALL fail

#### Scenario: Unmutated passes
- **WHEN** the same ten cases run on the unmutated signer
- **THEN** all ten SHALL pass

### Requirement: Failure report
A failing case SHALL print its id, title, the request and response with every `document.signed.data`,
`receiver` and `representation` value replaced by `[redacted]`, and the expected and received values. A report
SHALL NOT contain a credential.

#### Scenario: Redaction
- **WHEN** FP-S04 fails
- **THEN** the printed report SHALL contain `[redacted]` in place of the receiver and the signed data
