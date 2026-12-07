# Capability: fiscal-config-api

`services/fiscal-config/openapi/fiscal-config.v1.yaml` (26 operations, console, `userToken`) and the shared schemas of `components.v1.yaml`. Tables and schema fields are in `design.md` D4. All tax and SII statements are data of the country profile and UNCONFIRMED unless a source id of `docs/pos-platform/sources.md` is cited; the user's round 3 statements (local signing allowed, regularisation within about one month, a CAF can be split between instances) are user statements and appear only as the existence of sub-range leases.

## ADDED Requirements

### Requirement: Legal entities and the dated store binding
The file SHALL define `listLegalEntities`, `createLegalEntity`, `getLegalEntity`, `updateLegalEntity`, `getStoreLegalEntity`, `bindStoreToLegalEntity`, `listStoreLegalEntityHistory`. A legal entity SHALL have the fields of design D4, including the six issuer fields `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate` (S-1 amendment A-18), and its `environment` SHALL be read-only here. `createLegalEntity` and `updateLegalEntity` SHALL accept the six issuer fields, all optional. `bindStoreToLegalEntity` SHALL answer 422 `VALIDATION_FAILED` with `details.missing` when the entity lacks one of `giro`, `comuna`, `resolutionNumber`, `resolutionDate` (the Chile profile rule); the catalogue SHALL stay at 60 codes. A store SHALL have at most one active binding; `bindStoreToLegalEntity` SHALL take `legalEntityId`, `effectiveFrom` and `reason`, SHALL require `If-Match`, and SHALL refuse an `effectiveFrom` earlier than the current binding's with `STORE_BINDING_CONFLICT`.

#### Scenario: Create and read
- **WHEN** the example `createLegalEntity.success` is validated against its request and response schemas
- **THEN** the response SHALL have `status: "active"`, `version: 1`, an `environment` and `createdAt`, and the request SHALL have no `environment` property

#### Scenario: Issuer fields in the schemas
- **WHEN** the test reads `LegalEntity`, `CreateLegalEntityRequest` and `UpdateLegalEntityRequest`
- **THEN** each SHALL have `giro` (`maxLength` 80 or null), `acteco` (`maxItems` 4, items `^[0-9]{6}$`), `comuna` (`maxLength` 100 or null), `branchCode` (`maxLength` 9 or null), `resolutionNumber` (integer, `minimum` 0, or null) and `resolutionDate` (`format: date` or null), and none of them SHALL be in `required` of either request schema

#### Scenario: Issuer fields in the examples
- **WHEN** the examples `createLegalEntity.success`, `getLegalEntity.success` and the `updateLegalEntity` example are validated
- **THEN** the response examples SHALL carry the six fields (placeholders only, no real tax data) and the request examples SHALL use the optional members

#### Scenario: Binding refused without issuer data
- **WHEN** the example `errors/VALIDATION_FAILED.issuer_data_missing.json` is read
- **THEN** it SHALL be 422 with `code` `VALIDATION_FAILED`, `details.missing` a non-empty array drawn from `giro`, `comuna`, `resolutionNumber`, `resolutionDate`, and `bindStoreToLegalEntity` SHALL declare the 422 response and describe the rule as UNCONFIRMED against the SII, with the fallback that `IssuerDirectory` refuses a missing field at signing time with the port error `VALIDATION_ERROR`

#### Scenario: Unknown issuer field on update
- **WHEN** a request example for `updateLegalEntity` adds an unknown member next to `giro`
- **THEN** validation SHALL fail

#### Scenario: Duplicate tax id
- **WHEN** the example `LEGAL_ENTITY_TAX_ID_EXISTS` is read
- **THEN** its status SHALL be 409 and the operation `createLegalEntity` SHALL list the code

#### Scenario: Unbound store
- **WHEN** the example `getStoreLegalEntity.unbound` is read
- **THEN** it SHALL have `legalEntityId: null` and `version: 0`, and the response header `ETag` SHALL be `"0"`

#### Scenario: Binding needs If-Match
- **WHEN** the test reads `bindStoreToLegalEntity`
- **THEN** it SHALL declare an `If-Match` header parameter, responses 412 and 428, and the code `STORE_BINDING_CONFLICT`

#### Scenario: History order
- **WHEN** the test reads `listStoreLegalEntityHistory`
- **THEN** its description SHALL say newest first, and the items SHALL have `effectiveFrom`, `boundBy`, `boundAt`

#### Scenario: Inactive entity cannot receive a binding
- **WHEN** the test reads `bindStoreToLegalEntity` error codes
- **THEN** `LEGAL_ENTITY_INACTIVE` SHALL be listed

### Requirement: Certificates are metadata only
The file SHALL define `importCertificate`, `listCertificates`, `getCertificate`, `retireCertificate`, `revokeCertificate`. `importCertificate` SHALL accept `label`, `environment`, `pkcs12Base64` and `passphrase`, SHALL answer 201 with a `Certificate` in state `pending`, and SHALL NOT echo any request field except `label` and `environment`. No operation SHALL return the certificate file, its private key or a derivative of the private key. An `active` certificate SHALL NOT be retired by `retireCertificate`; `revokeCertificate` SHALL apply to `active` and `retired` certificates and SHALL queue revocation deliveries (provisioning-api).

#### Scenario: Import answer is metadata
- **WHEN** the example `importCertificate.success` is validated
- **THEN** its properties SHALL be a subset of the 20 of `Certificate`, `state` SHALL be `pending`, and `fingerprintSha256` SHALL match `^[0-9a-f]{64}$`

#### Scenario: Wrong passphrase is generic
- **WHEN** the example `CERTIFICATE_INVALID.wrong_passphrase` is read
- **THEN** `details.reason` SHALL be `wrong_passphrase` and neither `message` nor `details` SHALL contain the word `passphrase` followed by a value

#### Scenario: Expired file
- **WHEN** the example for `CERTIFICATE_EXPIRED` is read
- **THEN** its status SHALL be 422 and `importCertificate` SHALL list it

#### Scenario: Active certificate cannot be retired alone
- **WHEN** the example `CERTIFICATE_STATE_CONFLICT.active_retire` is read
- **THEN** it SHALL be 409 with `details.reason` `would_leave_entity_without_certificate`

#### Scenario: Same file twice
- **WHEN** the example `CERTIFICATE_ALREADY_IMPORTED` is read
- **THEN** it SHALL be 409 with `details.certificateId`

#### Scenario: Import is rate limited and bounded
- **WHEN** the test reads `importCertificate`
- **THEN** it SHALL declare `x-max-body-bytes: 262144`, a 413 response, a 429 response with `Retry-After`, and `maxLength` bounds that cap the decoded file at 65,536 bytes

#### Scenario: Revocation reasons
- **WHEN** the test reads the `revokeCertificate` request schema
- **THEN** `reason` SHALL be one of `compromise_suspected`, `superseded`, `other`

### Requirement: CAF import and metadata
The file SHALL define `importCaf`, `listCafs`, `getCaf`. `importCaf` SHALL accept `environment` and `cafXmlBase64`, SHALL answer 201 with a `Caf` and SHALL NOT echo the file or any content of it. A `Caf` SHALL have the 15 properties of design D4, with `counts` as `{ total, leased, available, used, annulled, skipped, orphan }`. Import SHALL refuse a range that overlaps another CAF of the same legal entity and type with `CAF_RANGE_OVERLAP`, a file already imported with `CAF_ALREADY_IMPORTED`, an unreadable or badly signed file with `CAF_INVALID` and an expired one with `CAF_EXPIRED`.

#### Scenario: Import answer is metadata
- **WHEN** the example `importCaf.success` is validated
- **THEN** it SHALL have `rangeFirst`, `rangeLast`, `state: "stored"`, `counts.available` equal to `rangeLast - rangeFirst + 1`, and no property holding file content

#### Scenario: Counts add up
- **WHEN** the example `getCaf.partially_leased` is validated
- **THEN** `counts.available + counts.leased + counts.used + counts.annulled + counts.skipped + counts.orphan` SHALL equal `counts.total`

#### Scenario: Overlap
- **WHEN** the example `CAF_RANGE_OVERLAP` is read
- **THEN** it SHALL be 409 with `details.cafId`

#### Scenario: Filters
- **WHEN** the test reads `listCafs`
- **THEN** it SHALL accept `legalEntityId`, `typeCode`, `state`, `environment`, `limit`, `cursor`

### Requirement: Leases, console side
The file SHALL define `listLeases`, `getLease`, `grantLease`, `revokeLease`. A `Lease` SHALL have the fields of design D4, including `leaseId`, `series`, `first`, `last` and `expiresAt` with the same names and types as the fiscal-port `Lease`. `grantLease` SHALL take `instanceId`, `typeCode`, `series`, `size` (1 to 100,000), `expiresAt` and optional `cafId`, SHALL answer 201 and SHALL be idempotent by `Idempotency-Key`. Two active leases SHALL never overlap in `[first, last]` for one CAF. `revokeLease` SHALL apply to `active` leases only.

#### Scenario: Grant answer
- **WHEN** the example `grantLease.success` is validated
- **THEN** `last - first + 1` SHALL equal the request `size`, `state` SHALL be `active`, and `expiresAt` SHALL equal the request value

#### Scenario: No capacity
- **WHEN** the example `NO_NUMBERING_CAPACITY` is read
- **THEN** it SHALL be 409, and `grantLease` and `requestLease` SHALL list it

#### Scenario: Port field names
- **WHEN** the parity test compares `Lease` with the fiscal-port `Lease`
- **THEN** `leaseId`, `series`, `first`, `last`, `expiresAt` SHALL have the same names and types (after E7 lands; skipped with `UNSKIP-IN: pos-mfl-fiscal-port` before)

#### Scenario: Size bound
- **WHEN** the test reads the `GrantLeaseRequest` schema
- **THEN** `size` SHALL have `minimum: 1` and `maximum: 100000`

### Requirement: Ledger
The file SHALL define `getLedgerSummary`, `listLedgerEntries`, `annulNumbers`. `LedgerEntry.state` SHALL be one of seven values (`assigned`, `submitted`, `accepted`, `rejected`, `skipped`, `orphan`, `annulled`); `available` SHALL appear only in `LedgerSummary.byState`, whose values SHALL sum to `total`. `annulNumbers` SHALL accept 1 to 100 ranges with at most 10,000 numbers in all, SHALL change nothing when any number is not in an annullable state (`skipped`, `orphan`, or `available` and in no active lease) and SHALL answer `LEDGER_STATE_CONFLICT` with at most 20 conflicts. It SHALL record the annulment; it SHALL NOT claim to perform it with the authority.

#### Scenario: Summary adds up
- **WHEN** the example `getLedgerSummary.success` is validated
- **THEN** the sum of the 8 `byState` values SHALL equal `total`

#### Scenario: Entries have seven states
- **WHEN** the test reads the `LedgerEntry.state` enum
- **THEN** it SHALL have exactly 7 values and not contain `available`

#### Scenario: All or nothing
- **WHEN** the example `LEDGER_STATE_CONFLICT` is read
- **THEN** `details.conflicts` SHALL have at most 20 items of `{ number, state }`, and the description of `annulNumbers` SHALL say that nothing is changed on conflict

#### Scenario: Reasons
- **WHEN** the test reads the `AnnulNumbersRequest` schema
- **THEN** `reason` SHALL be one of `unused_at_expiry`, `gap`, `duplicate_sale_key`, `other`, `ranges` SHALL have `maxItems: 100`, and `linkedSigningKeys` `maxItems: 2`

#### Scenario: Entries filters and order
- **WHEN** the test reads `listLedgerEntries`
- **THEN** it SHALL accept `cafId`, `typeCode`, `state`, `instanceId`, `numberFrom`, `numberTo` and its description SHALL say ascending by number

### Requirement: Alerts and thresholds
The file SHALL define `listAlerts`, `acknowledgeAlert`, `getAlertSettings`, `putAlertSettings`. `Alert.type` SHALL have exactly 10 values (the 8 alerts of doc 3 section 7.4 and `certificate_expiring` and `outbox_oldest_unsent`), `severity` 3, `state` 3. The console SHALL only acknowledge alerts; opening and resolving SHALL be the service's. `AlertSettings` thresholds SHALL be nullable integers (null means the country profile default, not a value of this contract) and `criticalRemaining` SHALL NOT exceed `warnRemaining`.

#### Scenario: Ten alert types
- **WHEN** the test reads the `Alert.type` enum
- **THEN** it SHALL contain the 10 values of design D4

#### Scenario: Acknowledge is idempotent
- **WHEN** the test reads `acknowledgeAlert`
- **THEN** it SHALL answer 200 on a first and a repeated call for an `acknowledged` alert, and `ALERT_STATE_CONFLICT` for a `resolved` one

#### Scenario: Settings use If-Match
- **WHEN** the test reads `putAlertSettings`
- **THEN** it SHALL declare `If-Match` and 412 and 428, and the schema SHALL declare `overrides` with `maxItems: 200`

#### Scenario: Null means profile default
- **WHEN** the example `getAlertSettings.defaults` is validated
- **THEN** every threshold SHALL be `null` and `version` SHALL be 1

#### Scenario: Thresholds order
- **WHEN** the test reads the description of `lowBalance`
- **THEN** it SHALL state that `criticalRemaining` is not greater than `warnRemaining`
