# Capability: country-plugin-interfaces

The six country plug-in interfaces of Document 3 section 7.11 and roadmap 2S.1, as TypeScript in
`packages/fiscal-port/src/plugin.ts`. The full definitions are in `design.md` D8.

## ADDED Requirements

### Requirement: Six interfaces and one aggregate
The package SHALL export `DocumentBuilder`, `NumberingPolicy`, `DocumentSigner`, `DocumentSubmitter`,
`OfflinePolicy` and `CorrectionPolicy`, and `CountryPlugin` with the members `countryCode`, `profileVersion`,
`documentBuilder`, `numberingPolicy`, `documentSigner`, `documentSubmitter`, `offlinePolicy` and
`correctionPolicy`. The names SHALL NOT collide with `Signer` or `Submitter` of `packages/mfl-core/src/ports/`.
Each interface SHALL answer one question of the table of Document 3 section 7.11.

#### Scenario: Type-level shape
- **WHEN** a type test assigns a literal object with the eight members to `CountryPlugin`
- **THEN** it SHALL compile, and an object missing any member SHALL fail to compile

#### Scenario: No name collision
- **WHEN** a test lists the exported names of `@cc-suit/fiscal-port` and the file names of `packages/mfl-core/src/ports/`
- **THEN** none of the six plug-in names SHALL equal a port name of `mfl-core`

### Requirement: Document builder
`DocumentBuilder` SHALL expose `kinds` (descriptors with `kind`, `typeCode`, `requiresReceiver`,
`requiresReference`, `maxLines` from 1 to 1000), `validate(draft)` returning violations (empty means valid, and
including the five checks of the port) and `build(draft, assignment, issuedAt)` returning an `UnsignedDocument`.
Both methods SHALL be pure and deterministic.

#### Scenario: Deterministic build
- **WHEN** `build` is called twice with the same draft, assignment and time
- **THEN** the two `bytes` SHALL be equal

#### Scenario: Kind rules reach validation
- **WHEN** a descriptor has `requiresReceiver: true` and the draft has `receiver: null`
- **THEN** `validate` SHALL return a violation at `/document/receiver`

### Requirement: Numbering policy
`NumberingPolicy` SHALL expose `model`, `next(state, kind, now)`, `checkLeaseSet(leases)` and
`isLowBalance(state, threshold)`, all pure (no clock, no store). `next` SHALL return the lowest unassigned number
of the lease, SHALL return `LEASE_EXPIRED` at or after `expiresAt` and `LEASE_EXHAUSTED` after `last`, and SHALL
never return a number outside `[first, last]`. `checkLeaseSet` SHALL return a violation for any two leases of one
kind and series whose ranges overlap.

#### Scenario: No duplicate across non-overlapping leases
- **WHEN** 1,000 seeded random sets of non-overlapping leases are driven through `next` until exhaustion
- **THEN** no number SHALL be produced twice and every number SHALL be inside its lease

#### Scenario: Overlap detected
- **WHEN** two leases of one kind and series overlap by one number
- **THEN** `checkLeaseSet` SHALL return a violation naming both lease ids

#### Scenario: Expiry boundary
- **WHEN** `now` equals `expiresAt`
- **THEN** `next` SHALL return `LEASE_EXPIRED`

### Requirement: Document signer holds no key
`DocumentSigner` SHALL expose `profile`, `sign(unsigned, context)` and `verify(signed, expectedAssignment)`.
`SignerContext.keys` SHALL be the opaque `KeyAccess` brand: the package SHALL define no member that reads key
material, and SHALL contain no PEM, certificate, numbering-authorization or password type. `sign` followed by
`verify` SHALL be valid and changing one byte SHALL make `verify` report a failure.

#### Scenario: Tamper detection
- **WHEN** one byte of a signed document is changed
- **THEN** `verify` SHALL return `valid: false` with at least one failure name

#### Scenario: Vendor set scan
- **WHEN** the vendor set is scanned for `PRIVATE KEY`, `BEGIN CERTIFICATE`, `<RSASK>`, `<CAF` and imports of `node-forge` or `xml-crypto`
- **THEN** none SHALL be found in `packages/fiscal-port` or `packages/test-signer` source, except in the strings of the scanner and the conformance case that assert their absence

### Requirement: Document submitter
`DocumentSubmitter` SHALL expose `correlationId(ref)`, `holdWindowSeconds(kind)`, `plan(items)`,
`interpret(result)` and `retry(attempt, outcome, errorCode)`, all pure. `correlationId` SHALL be stable (same
reference, same value on every retry) and SHALL differ for different numbers. `interpret` of an unrecognised
authority result SHALL return outcome `in_doubt`. `retry` SHALL never return `retry: true` for outcome `rejected`.

#### Scenario: Stable correlation id
- **WHEN** `correlationId` is called twice for one reference and once for the next number
- **THEN** the first two values SHALL be equal and the third SHALL differ

#### Scenario: Unknown authority answer
- **WHEN** `interpret` receives a body it does not recognise
- **THEN** the outcome SHALL be `in_doubt` and the error code SHALL be `SII_IN_DOUBT` in the Chile profile or a profile code in another

### Requirement: Offline policy
`OfflinePolicy.decide(situation)` SHALL return `issue_now` (with constraints) or `refuse` with one of
`LEASE_EXPIRED`, `LEASE_EXHAUSTED`, `CLOCK_ANOMALY`, `INSTANCE_UNAVAILABLE`. No other mode SHALL exist in v1:
there is no deferral and no N2.

#### Scenario: Expired lease
- **WHEN** the situation has a lease whose `expiresAt` is not after `now`
- **THEN** the decision SHALL be `refuse` with `LEASE_EXPIRED`

#### Scenario: Time before last signature
- **WHEN** `now` is earlier than `lastSignatureAt`
- **THEN** the decision SHALL be `refuse` with `CLOCK_ANOMALY`

### Requirement: Correction policy
`CorrectionPolicy` SHALL expose `reasonCodes`, `options(situation)` and `buildReference(original, option,
reasonCode, reasonText)`. Option ids (for example the Chile `AN-1` and `AN-2` of ADR-007) SHALL be data of the
profile, not types of the port. `options` SHALL NOT offer `withdraw_unsubmitted` when the submission status is
`sent`, `accepted` or `in_doubt`. `buildReference` SHALL return every field of `CorrectionReference`.
`@cc-suit/fiscal-port` SHALL export the constant `STANDARD_CREDIT_NOTE_REASON_CODES` (S-1 amendment A-15), five
entries with `code` and `description`: `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`.
`CorrectionPolicy.reasonCodes` of every plug-in SHALL include all five and MAY add others. The plug-in conformance
suite SHALL fail a plug-in that omits one (case FP-P13).

#### Scenario: Submitted document
- **WHEN** the submission status is `accepted`
- **THEN** `options` SHALL contain no option of kind `withdraw_unsubmitted`

#### Scenario: Standard reason codes exported
- **WHEN** a test imports `STANDARD_CREDIT_NOTE_REASON_CODES` from `@cc-suit/fiscal-port`
- **THEN** it SHALL hold exactly the codes `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER` in that order, each with a non-empty description and a code of 1 to 16 characters, and the array SHALL be frozen

#### Scenario: Plug-in omits a standard code
- **WHEN** `runPluginConformance` runs on a fixture plug-in whose `reasonCodes` lacks `OTHER`
- **THEN** case FP-P13 SHALL fail naming the missing code, and with the code added FP-P13 SHALL pass

#### Scenario: Plug-in adds its own code
- **WHEN** a plug-in lists the five standard codes and one more code `COUNTRY_X`
- **THEN** FP-P13 SHALL pass

#### Scenario: Duplicate never delivered nor submitted
- **WHEN** the cause is `duplicate_for_sale`, the status is `held` and `deliveredToCustomer` is false
- **THEN** `options` SHALL contain one option of kind `withdraw_unsubmitted`

### Requirement: Chile terms stay out of the port
Chile profile terms (CAF, folio, boleta, SII, DTE) SHALL appear in the port package only as example text, in the
operation name `folioStatus` and its route and schema names (kept because Document 3 section 7.2 and the
roadmap name the operation "folio status"), and in the Chile-named codes of the catalogue (`CAF_ERROR`,
`DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`). Interfaces, schemas and field names SHALL be country
neutral. A second country SHALL be addable by writing one `CountryPlugin` and passing `runPluginConformance`.
Mexico code, vectors and screens SHALL NOT be added by this change.

#### Scenario: Term scan
- **WHEN** a test greps `src/**` and `schemas/**` for `CAF`, `folio`, `boleta`, `DTE` and `SII`
- **THEN** the only matches SHALL be the names `folioStatus`, `FolioStatus*` and `folio-status`, the five codes named above, and comments marked `example`

#### Scenario: Test plug-in as second country
- **WHEN** the `ZZ` test plug-in runs `runPluginConformance`
- **THEN** all 13 plug-in cases SHALL pass without any change to the engine-facing interfaces
