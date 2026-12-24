# Capability: failover-fault-matrix

`packages/fiscal-client/src/tests/matrix`. The terminal half of risk R-2 over three test-signer instances and a registry shim. Design D8. The shim simulates the contract of E7 D6.7 and the registry rule of M10; the real registry is exercised by P23 and by the MFL matrix.

## ADDED Requirements

### Requirement: The cases of doc 3 section 7.6.1
The matrix SHALL run P10's `requestDocument` over the failover gateway for cases S1 to S12 of design D8 and assert for each the number of documents issued per instance for the sale key, the final journal state, the events, the level and the outcome.

#### Scenario: S1 primary down before the request
- **WHEN** the local is stopped and a sale is paid
- **THEN** 1 document SHALL exist, on the standby, `inDoubt` false, the level `N1` and the sticky state set

#### Scenario: S2 primary dies mid-request
- **WHEN** the local fails by transport before committing
- **THEN** consult SHALL find the standby and cloud `not_found`, the resend to the standby SHALL carry `inDoubt` true, 1 document SHALL exist and `SIGN_RESENT_IN_DOUBT` SHALL be written

#### Scenario: S3 answer lost, primary still up
- **WHEN** the local commits and drops the answer (`dropResponseAfterCommit`)
- **THEN** consult SHALL find `signed` on the local, the sale SHALL complete with the local's number, no other instance SHALL hold a document and no resend SHALL occur

#### Scenario: S4 answer lost, primary down, publish succeeded
- **WHEN** the local commits, drops the answer, stops, and the shim has the entry
- **THEN** the standby SHALL answer `known_elsewhere`, the document SHALL be fetched centrally, 1 document SHALL exist (the local's) and `SIGN_RESOLVED` `via` `FETCH` SHALL be written

#### Scenario: S5 answer lost, primary down, publish lost
- **WHEN** the shim has no entry
- **THEN** the resend to the standby SHALL carry `inDoubt` true and sign a second document; when the local later publishes, the shim SHALL list the pair, and the terminal's journal SHALL hold the standby's document with `SIGN_IN_DOUBT` and `SIGN_RESENT_IN_DOUBT` written (the residual window the registry closes afterwards)

#### Scenario: S6 primary slow
- **WHEN** the local commits 7,000 ms late
- **THEN** the request SHALL time out at 5,000 ms, consult SHALL find `not_found` everywhere, the resend SHALL be flagged, and the late commit SHALL appear as a pair in the shim

#### Scenario: S7 promoted standby
- **WHEN** the standby serves as the new primary with its own lease
- **THEN** no document number SHALL repeat across instances (the leases are disjoint) and the rest SHALL match S6

#### Scenario: S8 registry unreachable, option off
- **WHEN** the shim is unreachable and fail-closed is off
- **THEN** the standby SHALL sign with `registryCheck` `unchecked`, `SIGN_UNCHECKED` SHALL be written and the counter SHALL read 1

#### Scenario: S9 registry unreachable, option on
- **WHEN** fail-closed is on
- **THEN** `REGISTRY_UNREACHABLE` SHALL be returned, 0 documents SHALL exist, and after the shim recovers the retry SHALL produce exactly 1

#### Scenario: S10 no instance
- **WHEN** all instances are stopped
- **THEN** 0 documents SHALL exist, `SIGN_BLOCKED` SHALL be written, the sale SHALL stay unfinished: before its first tender P10's preflight refuses and the sale is suspended through P08, recalled and completed when an instance returns; after its tender it stays `AWAITING_DOCUMENT` (P08 cannot suspend it) and the retry completes it with one document

#### Scenario: S11 not registered
- **WHEN** the local answers `UNAUTHENTICATED`
- **THEN** the local SHALL be flagged, the cloud or standby SHALL sign, and the local SHALL have stored nothing

#### Scenario: S12 sticky and anti-flapping
- **WHEN** the local alternates ready and down every 30 s for 10 minutes
- **THEN** exactly 1 level change to `N1` SHALL occur and `N0` SHALL return only after 120 s of continuous readiness

### Requirement: Properties over random fault scripts
A seeded run of 500 random scripts (20 sales each, faults drawn from S1 to S6 on random instances) SHALL satisfy: no instance assigns a number twice; no sale completes without an answered journal entry whose totals matched; every sale with two documents has `SIGN_RESENT_IN_DOUBT` and appears in the shim's pair list; every sale with one document and no S2 fault has no resend event; and a sale whose first commit stayed visible to a consult (answer lost with the instance still reachable, or resolved through the registry) ends with exactly one document (a fifth property, added by the build of lane p25: the first four hold for a gateway that resends without consulting).

#### Scenario: Properties hold
- **WHEN** the 500 scripts run with the seed 20261204
- **THEN** all 5 properties SHALL hold in every script and the run SHALL report the number of sales with a pair

#### Scenario: The matrix can fail
- **WHEN** a mutant gateway that resends without consulting first is substituted
- **THEN** at least one property SHALL fail in the run

#### Scenario: Same seed same result
- **WHEN** the run is repeated with the same seed
- **THEN** the outcomes SHALL be identical

### Requirement: The shim is labelled and tested
The registry shim SHALL have its own tests for the behaviours it simulates (known key gives 409 `KEY_SIGNED_ELSEWHERE` with details, consult gives `known_elsewhere`, unreachable with and without fail-closed, pair listing, fetch of the surviving document) and the report SHALL state that it simulates the contract and does not replace the MFL registry.

#### Scenario: Shim behaviours
- **WHEN** the shim tests run
- **THEN** each of the 5 behaviours SHALL pass

#### Scenario: Report text
- **WHEN** the QA report is read
- **THEN** it SHALL say that the real registry is exercised by P23 and by `services/outbox/tests/fault-matrix` of the MFL repository
