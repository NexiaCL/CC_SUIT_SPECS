# Capability: provisioning-api

`services/fiscal-config/openapi/provisioning.v1.yaml` (21 operations: 11 console, 10 instance- or service-facing). Branch-server provisioning code, claim, sealed delivery of the certificate and numbering authorizations, lease request and return, instances, signing environment, certificate rotation, the cloud instance provisioning bundle with its acknowledgement (S-1 amendment A-16) the ledger feed from the outbox (A-17) and the issuer read for instances and services (A-24). Normative text: `design.md` D5 and D8. Doc 3 section 7.10 is the source of the flow. Hardware attestation and the issuer's terms for certificate copies are UNCONFIRMED (OQ-6 of doc 3); the user's round 3 statement is that the customer supplies the certificate.

## ADDED Requirements

### Requirement: Provisioning codes
The file SHALL define `createProvisioningCode`, `listProvisioningCodes`, `revokeProvisioningCode`. `createProvisioningCode` SHALL take `instanceKind` (`local` or `standby`) and `ttlSeconds` (300 to 86,400, default 3,600), SHALL answer 201 with the code text once (`x-secret-response: true`), 16 characters from the alphabet `ABCDEFGHJKMNPQRSTUVWXYZ23456789` in four hyphen-separated groups of four, and SHALL be refused with `STORE_NOT_BOUND` when the store has no active legal entity. `listProvisioningCodes` SHALL never return the code text. A code SHALL have state `active`, `used`, `expired`, `revoked` or `locked`, and SHALL become `locked` after 5 failed claims.

#### Scenario: Code shape
- **WHEN** the example `createProvisioningCode.success` is validated
- **THEN** `code` SHALL match `^[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{4}(-[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{4}){3}$`, `expiresAt` SHALL be after `createdAt`, and the response header `Cache-Control` SHALL be `no-store`

#### Scenario: Alphabet and entropy are recomputed
- **WHEN** the test counts the alphabet and computes `16 * log2(size)`
- **THEN** the size SHALL be 31 and the result SHALL round to 79.3 bits

#### Scenario: Code text is never listed
- **WHEN** the test reads the `ProvisioningCode` schema used by `listProvisioningCodes`
- **THEN** it SHALL have no property named `code` and SHALL have `state`, `expiresAt`, `usedAt`, `usedByInstanceId`

#### Scenario: Unbound store
- **WHEN** the test reads `createProvisioningCode` error codes
- **THEN** `STORE_NOT_BOUND` and `LEGAL_ENTITY_INACTIVE` SHALL be listed

#### Scenario: Revoke is idempotent
- **WHEN** the test reads `revokeProvisioningCode`
- **THEN** it SHALL answer 200 for an `active` and for an already `revoked` code and `PROVISIONING_CODE_NOT_ACTIVE` for `used`, `expired` or `locked`

#### Scenario: Lifetime bounds
- **WHEN** the test reads the request schema
- **THEN** `ttlSeconds` SHALL have `minimum: 300`, `maximum: 86400`

### Requirement: Claim by one-time code
The file SHALL define `claimProvisioning` with `security: []` and `x-credential: provisioningCode` (the one-time code in the body is its credential, so the operation is classified with the `provisioningCode` family although it has no scheme). The request SHALL carry `code`, `deviceKey`, `encryptionKey`, `softwareVersion` and `attestation`. `deviceKey` SHALL be an EC P-256 JWK with exactly `kty`, `crv`, `x`, `y`. `encryptionKey` SHALL be an EC P-256 JWK (algorithm `ECDH-ES+A256KW`) or an RSA JWK of at least 3,072 bits (`RSA-OAEP-256`). A private member in either key SHALL be refused. The response SHALL be 201 `Claim` with `instanceId`, `tenantId`, `storeId`, `legalEntityId`, `instanceKind`, `environment`, `credential` (`{ credential, generation, cnf: { jkt }, expiresAt }`), `deliveries`, `attestationVerified` (always `false` in v1) and `leaseRequired: true`. Any invalid, unknown, used, expired, locked or revoked code SHALL answer `PROVISIONING_CODE_INVALID` with one status and one message. When the identity unit cannot issue the instance credential the answer SHALL be 503 `CREDENTIAL_ISSUER_UNAVAILABLE` and the code SHALL stay `active`.

#### Scenario: Claim answer
- **WHEN** the example `claimProvisioning.success` is validated
- **THEN** `instanceKind` SHALL be `local`, `credential.generation` SHALL be at least 1, `credential.cnf.jkt` SHALL match the `Jkt` pattern, `attestationVerified` SHALL be `false`, and the response header `Cache-Control` SHALL be `no-store`

#### Scenario: Key members are exact
- **WHEN** the test reads the `deviceKey` schema
- **THEN** it SHALL be closed with required `kty`, `crv`, `x`, `y`, `kty` const `EC`, `crv` const `P-256`, and `x` and `y` of the 43-character base64url pattern

#### Scenario: Private member refused
- **WHEN** a request example adds `d` to `deviceKey`
- **THEN** validation SHALL fail, and the operation SHALL list `DEVICE_KEY_REJECTED` (422)

#### Scenario: Two keys, two purposes
- **WHEN** the test reads the description of `encryptionKey`
- **THEN** it SHALL say that the key is not the device key and is used only to seal deliveries

#### Scenario: Uniform refusal
- **WHEN** the examples of `PROVISIONING_CODE_INVALID` for unknown, used, expired and locked codes are compared
- **THEN** status, `code` and `message` SHALL be identical in all four

#### Scenario: Issuer down
- **WHEN** the example `CREDENTIAL_ISSUER_UNAVAILABLE` is read
- **THEN** it SHALL be 503 and the description of `claimProvisioning` SHALL say that the code stays `active`

#### Scenario: Claim limits
- **WHEN** the test reads `claimProvisioning`
- **THEN** it SHALL declare a 429 response with `Retry-After`, and `attestation.statement` SHALL have `maxLength: 16384`

#### Scenario: Cloud instance is not claimed
- **WHEN** the test reads the `instanceKind` enum of `Claim`
- **THEN** it SHALL be `local` and `standby` only

### Requirement: Instances
The file SHALL define `listInstances`, `getInstance`, `revokeInstance`. `Instance.kind` SHALL be `local`, `standby` or `cloud`, `state` SHALL be `provisioning`, `active`, `revoked` or `decommissioned`. `revokeInstance` SHALL take `reason` (`decommissioned`, `suspected_compromise`, `replaced`) and `note`, SHALL be idempotent, and SHALL answer the `Instance` with `state: "revoked"` or `"decommissioned"`. Its description SHALL list the effects: the instance credential is revoked through the issuer, pending deliveries are cancelled, active leases are revoked, and for `suspected_compromise` a critical alert is opened and the issuer-side certificate revocation is stated to be a separate act.

#### Scenario: Revoke answer
- **WHEN** the example `revokeInstance.compromise` is validated
- **THEN** `state` SHALL be `revoked` and `revokeReason` SHALL be `suspected_compromise`

#### Scenario: Repeat answers the same
- **WHEN** the test reads `revokeInstance`
- **THEN** it SHALL declare no `Idempotency-Key` and its description SHALL say that a repeat answers 200 with the same resource

#### Scenario: Attestation is shown honestly
- **WHEN** the test reads the `Instance` schema
- **THEN** `attestation` SHALL be `{ format, verified }` or null and `verified` SHALL be a boolean that is always `false` in v1

### Requirement: Sealed delivery is the key-bearing exit of the branch server
The file SHALL define `listInstanceDeliveries`, `getDeliveryContent`, `acknowledgeDelivery`, each with `deviceAccessToken` of `node_type` `branch_server` and `sub` equal to the path `instanceId`. `getDeliveryContent` SHALL answer a `SealedDelivery` (`alg`, `enc` `A256GCM`, `kid`, `ciphertext` as JWE compact serialization, `manifestSha256`). `acknowledgeDelivery` SHALL take `outcome` `installed` with the fingerprints of the installed items, each equal to a manifest item, or `failed` with a `failureCode`. After `installed` the content SHALL no longer be available (`DELIVERY_ALREADY_ACKNOWLEDGED`, 410). A cancelled delivery SHALL answer `DELIVERY_CANCELLED` (410). A delivery of kind `certificate_revocation` SHALL list items of type `revocation` with fingerprints only. The cloud instance SHALL receive no delivery; it reads the cloud provisioning bundle instead (next requirement).

#### Scenario: Sealed content shape
- **WHEN** the example `getDeliveryContent.success` is validated
- **THEN** `alg` SHALL be one of the two algorithms, `enc` SHALL be `A256GCM`, `kid` SHALL match `Jkt`, and `ciphertext` SHALL have five dot-separated base64url parts for `RSA-OAEP-256` or `ECDH-ES+A256KW` compact form

#### Scenario: Wrong instance
- **WHEN** the token's `sub` differs from the path `instanceId`
- **THEN** the documented answer SHALL be 403 `SCOPE_VIOLATION` and the message SHALL not name another instance

#### Scenario: Fingerprint mismatch
- **WHEN** the example `DELIVERY_FINGERPRINT_MISMATCH` is read
- **THEN** it SHALL be 422 and `acknowledgeDelivery` SHALL list it

#### Scenario: Content gone after acknowledgement
- **WHEN** the test reads `getDeliveryContent`
- **THEN** it SHALL list `DELIVERY_ALREADY_ACKNOWLEDGED` and `DELIVERY_CANCELLED` with status 410

#### Scenario: Revocation delivery carries no key
- **WHEN** the example `listInstanceDeliveries.revocation` is validated
- **THEN** its item `type` SHALL be `revocation` and `contentAvailable` SHALL be `false`

#### Scenario: Acknowledgement is idempotent
- **WHEN** the test reads `acknowledgeDelivery`
- **THEN** a repeat of `installed` for an `acknowledged` delivery SHALL answer 200 with the same resource

### Requirement: Cloud provisioning bundle (S-1 amendment A-16)
The file SHALL define `getCloudProvisioningBundle` (`GET /v1/cloud-instances/{instanceId}/bundle`) and `acknowledgeCloudProvisioning` (`POST /v1/cloud-instances/{instanceId}/bundle/acknowledgements`). Both SHALL use `instanceCredential` with `x-audience: mfl-fiscal-config`, `x-instance-kind: cloud` and `x-sub-must-equal: instanceId`, and SHALL list `SCOPE_VIOLATION` and `INSTANCE_REVOKED` (the acknowledgement also `DELIVERY_FINGERPRINT_MISMATCH`). `getCloudProvisioningBundle` SHALL answer `{ items, leases, asOf }` for the one `cloud` instance of the tenant, where `items` are `EnvelopeItem` values and `leases` are `Lease` values. An `EnvelopeItem` SHALL be envelope-encrypted only: its `envelope` SHALL hold `alg` (`AES-256-GCM`), `kmsKeyRef`, `encryptedDataKey`, `iv` and `encryptedPayload` (KMS ciphertext), and SHALL be null for an item of type `revocation`; no schema SHALL have a property that can hold a plaintext key, certificate or CAF, and no operation SHALL export a key (R1 to R5 are unchanged). `acknowledgeCloudProvisioning` SHALL take `asOf`, `outcome` (`installed` or `failed`), `installed` fingerprints (each equal to a bundle item) and `failureCode`, SHALL be idempotent without `Idempotency-Key`, and SHALL answer 200 `CloudProvisioningAcknowledgement` with the affected rotation's `cloud.state` when one is open.

#### Scenario: Bundle shape
- **WHEN** the example `getCloudProvisioningBundle.success` is validated
- **THEN** `items` SHALL hold at least one `EnvelopeItem` with an `envelope` whose five members are present, `leases` SHALL validate against `Lease`, `asOf` SHALL match `IsoDateTime`, and no member SHALL be named like a key, certificate or passphrase

#### Scenario: Revocation item carries no ciphertext
- **WHEN** the example `getCloudProvisioningBundle.revocation` is validated
- **THEN** its item `type` SHALL be `revocation` and `envelope` SHALL be `null`

#### Scenario: Audience and instance kind
- **WHEN** the test reads the security of the two operations
- **THEN** each SHALL require `instanceCredential` and carry `x-audience: mfl-fiscal-config` and `x-instance-kind: cloud`, and neither SHALL include `userToken` or `deviceAccessToken`

#### Scenario: Other instance
- **WHEN** the test reads the description of the two operations
- **THEN** it SHALL say that the credential `sub` must equal the path `instanceId` and that another instance, tenant or audience is refused with `SCOPE_VIOLATION` without naming the owner

#### Scenario: Acknowledgement is idempotent
- **WHEN** the test reads `acknowledgeCloudProvisioning` and its examples `acknowledgeCloudProvisioning.success` and `acknowledgeCloudProvisioning.failed`
- **THEN** it SHALL declare no `Idempotency-Key`, a repeat of the same `asOf` and `outcome` SHALL answer 200 with the same resource, `installed` SHALL be required for `installed` and `failureCode` for `failed`, and the request schema SHALL be closed

#### Scenario: Fingerprint mismatch on the cloud path
- **WHEN** the test reads the codes of `acknowledgeCloudProvisioning`
- **THEN** `DELIVERY_FINGERPRINT_MISMATCH` (422) SHALL be listed, and the catalogue SHALL still hold 60 codes

#### Scenario: One cloud exit
- **WHEN** the inventory test finds the schemas with a property named `encryptedPayload`
- **THEN** exactly one schema (`EnvelopeItem`) SHALL be found, referenced by exactly one response (`getCloudProvisioningBundle`)

### Requirement: Ledger feed from the outbox (S-1 amendment A-17)
The file SHALL define `applyLedgerEvents` (`POST /v1/ledger/events`) with `instanceCredential`, `x-audience: mfl-fiscal-config` and `x-subject-kind: outbox`. The request SHALL be closed with `events` (1 to 200 items) of `{ eventId, type, legalEntityId, typeCode, series, number, at, data }` where `type` is `NumberAssigned`, `SubmissionChanged`, `OrphanDetected`, `NumberSkipped` or `AlertRaised`. The operation SHALL be idempotent per `eventId` (a repeat answers `duplicate` and changes nothing) and SHALL answer 200 with one result per event in order (`applied`, `duplicate` or `rejected` with the item code `INVALID_ITEM` or `SCOPE_VIOLATION`). The outbox alert types `outbox_oldest_unsent` and `duplicate_number_rejected` SHALL travel as `AlertRaised`.

#### Scenario: Request bounds
- **WHEN** the test reads the request schema
- **THEN** `events` SHALL have `minItems: 1` and `maxItems: 200`, `type` SHALL be exactly the five values, `series` SHALL be nullable, `number` SHALL be an int64 with `minimum: 1`, and the schema SHALL be closed

#### Scenario: Idempotent per event
- **WHEN** the example `applyLedgerEvents.success` is validated
- **THEN** its results SHALL include `applied`, `duplicate` and `rejected` in request order, the rejected one SHALL have `code` `INVALID_ITEM`, and the description SHALL say that an applied `eventId` is never applied twice

#### Scenario: Alerts travel as events
- **WHEN** the example `applyLedgerEvents.alert_raised` is validated
- **THEN** `type` SHALL be `AlertRaised` and `data.alertType` SHALL be `outbox_oldest_unsent` or `duplicate_number_rejected`

#### Scenario: Only the outbox may call it
- **WHEN** the test reads the description and security of `applyLedgerEvents`
- **THEN** it SHALL require `instanceCredential` of audience `mfl-fiscal-config` and subject kind `outbox`, SHALL not include `userToken`, and SHALL list `SCOPE_VIOLATION`

#### Scenario: No new catalogue code
- **WHEN** the test reads the catalogue after this requirement
- **THEN** it SHALL still hold 60 codes in the groups 15, 18, 14, 9, 4

### Requirement: Lease request and return by the instance
The file SHALL define `requestLease` and `returnLease` with the credential of the sealed delivery operations. `requestLease` SHALL take `typeCode`, `series`, `desiredSize` (1 to 100,000 or null) and `consumption` (`{ leaseId, lastNumberUsed, usedCount }` or null), SHALL answer 201 with `{ lease, delivery }`, and SHALL list `NO_NUMBERING_CAPACITY`, `LEASE_CONFLICT`, `CAF_EXPIRED`, `INSTANCE_REVOKED`. `returnLease` SHALL take `lastNumberUsed`, `usedCount`, `skippedNumbers` (0 to 1,000) and `reason` (`expired`, `decommissioned`, `replaced`), SHALL be idempotent and SHALL answer `{ lease, unusedRange, annulmentPending }`.

#### Scenario: Request answer
- **WHEN** the example `requestLease.success` is validated
- **THEN** `delivery.kind` SHALL be `numbering_authorization` and `lease.state` SHALL be `active`

#### Scenario: Return answer
- **WHEN** the example `returnLease.success` is validated
- **THEN** `unusedRange` SHALL be a `FolioRange` and `annulmentPending` SHALL be `true` for an expired lease with unused numbers

#### Scenario: Return of nothing unused
- **WHEN** the example `returnLease.exhausted` is validated
- **THEN** `unusedRange` SHALL be `null` and `annulmentPending` SHALL be `false`

#### Scenario: Bounds
- **WHEN** the test reads the schemas
- **THEN** `desiredSize` SHALL have `maximum: 100000` and `skippedNumbers` SHALL have `maxItems: 1000`

### Requirement: Signing environment
The file SHALL define `getSigningEnvironment` and `switchSigningEnvironment`. The switch SHALL take `environment`, `reason` (10 to 200 characters) and `acknowledgeLegalEffect` (which SHALL be `true` for `production`), SHALL require `If-Match`, and SHALL answer `{ legalEntityId, environment, previous, changedAt, changedBy, reason, version }`. Switching to `production` SHALL be refused with `PRODUCTION_BLOCKED` while the platform gate is closed, with `PRODUCTION_PREREQUISITE_MISSING` without an active production certificate and a non-exhausted production CAF, and with `ENVIRONMENT_HAS_ACTIVE_LEASES` when active leases exist. No operation SHALL default the environment.

#### Scenario: Gate closed
- **WHEN** the example `PRODUCTION_BLOCKED` is read
- **THEN** it SHALL be 409 with `details.reason` `gate_not_open`

#### Scenario: Missing prerequisite
- **WHEN** the example `PRODUCTION_PREREQUISITE_MISSING` is read
- **THEN** `details.missing` SHALL be an array of `certificate` and `caf`

#### Scenario: Acknowledgement required
- **WHEN** a request example for `production` has `acknowledgeLegalEffect: false`
- **THEN** the schema (a conditional on `environment`) SHALL reject it

#### Scenario: Reason bounds
- **WHEN** the test reads the request schema
- **THEN** `reason` SHALL have `minLength: 10` and `maxLength: 200`

#### Scenario: Environment is not defaulted
- **WHEN** the test reads every request schema that has an `environment` property
- **THEN** it SHALL be required and have no `default`

### Requirement: Certificate rotation
The file SHALL define `startCertificateRotation`, `listCertificateRotations`, `getCertificateRotation`. A rotation SHALL take `fromCertificateId` (or null), `toCertificateId` (a `pending` certificate of the same entity and environment) and `effectiveFrom`, SHALL be 202, and SHALL be idempotent by `Idempotency-Key`. One rotation SHALL be open per legal entity (`ROTATION_CONFLICT`). A `CertificateRotation` SHALL report per-instance delivery states and the cloud state, and SHALL complete only when every active `local` and `standby` instance acknowledged and the cloud state is `updated`.

#### Scenario: Rotation answer
- **WHEN** the example `startCertificateRotation.success` is validated
- **THEN** `state` SHALL be `scheduled`, `deliveries` SHALL be non-empty, and `cloud.state` SHALL be `pending`

#### Scenario: Open rotation
- **WHEN** the example `ROTATION_CONFLICT` is read
- **THEN** it SHALL be 409 with `details.rotationId`

#### Scenario: Completion rule is written
- **WHEN** the test reads the description of `getCertificateRotation`
- **THEN** it SHALL state the completion rule and that the old certificate stays active until completion

#### Scenario: Counts add up
- **WHEN** the example `getCertificateRotation.in_progress` is validated
- **THEN** `counts.total` SHALL equal the length of `deliveries` and `counts.acknowledged + counts.failed` SHALL not exceed it

### Requirement: Issuer data readable by instances and services (S-1 amendment A-24)
The file SHALL define `getLegalEntityIssuer` (`GET /v1/legal-entities/{legalEntityId}/issuer`) with two credentials: `deviceAccessToken` with `x-node-types: [branch_server]`, valid only for the legal entity bound to the store of the caller's instance, and `instanceCredential` with `x-audience: mfl-fiscal-config` and `x-subject-kind` `outbox` or `cloud`, valid for any legal entity of the tenant. The operation SHALL NOT accept `userToken`. It SHALL answer 200 `IssuerData` with `legalEntityId`, `taxId`, `legalName`, `tradeName`, `address`, `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, `environment` and `version`, and the header `ETag: "<version>"`. The members it shares with `LegalEntity` SHALL carry the same schema text. It SHALL list `SCOPE_VIOLATION`, `INSTANCE_REVOKED` and `NOT_FOUND`, all existing codes. It SHALL carry no key material, change nothing, and take no `Idempotency-Key`.

#### Scenario: Issuer answer
- **WHEN** the example `getLegalEntityIssuer.success` is validated against `IssuerData`
- **THEN** it SHALL validate, SHALL have exactly the 13 members above, and the response header `ETag` SHALL equal the quoted `version`

#### Scenario: Shared members equal LegalEntity
- **WHEN** the test compares the property schemas of `IssuerData` and `LegalEntity` for `taxId`, `legalName`, `tradeName`, `address`, `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, `environment` and `version`
- **THEN** each pair SHALL be deep equal after `$ref` resolution

#### Scenario: Credentials
- **WHEN** the test reads the security of `getLegalEntityIssuer`
- **THEN** it SHALL be `deviceAccessToken` with `x-node-types` exactly `[branch_server]`, or `instanceCredential` with `x-audience: mfl-fiscal-config` and `x-subject-kind` exactly `outbox` and `cloud`, and it SHALL not include `userToken`

#### Scenario: Branch-server scope rule
- **WHEN** the test reads the description of `getLegalEntityIssuer`
- **THEN** it SHALL state that a `branch_server` token may read only the issuer of the legal entity bound to its store, that any other legal entity answers `SCOPE_VIOLATION`, and that another tenant is also `SCOPE_VIOLATION` without naming the owner

#### Scenario: Error codes
- **WHEN** the test reads `x-error-codes` of `getLegalEntityIssuer`
- **THEN** it SHALL list `SCOPE_VIOLATION`, `INSTANCE_REVOKED` and `NOT_FOUND`, and the catalogue SHALL still hold 60 codes in the groups 15, 18, 14, 9, 4

#### Scenario: Unset members are answered as they are
- **WHEN** the example `getLegalEntityIssuer.unset_members` is validated
- **THEN** `giro`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate` SHALL be `null`, `acteco` SHALL be `[]`, and the status SHALL be 200 (the Chile-profile check belongs to `IssuerDirectory`)

#### Scenario: Environment moves the version
- **WHEN** the test reads the description of `getLegalEntityIssuer`
- **THEN** it SHALL say that `version` increases when any member changes, including `environment`, and that the contract has no conditional request

#### Scenario: Cloud has no lease route
- **WHEN** the inventory test lists the operations whose path starts with `/v1/cloud-instances/`
- **THEN** it SHALL find exactly `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning`, and `requestLease` and `returnLease` SHALL accept only `deviceAccessToken` (accepted limitation, M07 fallback `leaseNeeded`)

### Requirement: Ledger event environment and alert types (S-1 amendment A-24)
`LedgerEvent` SHALL carry `environment` (`Environment`), required for `NumberAssigned`, `SubmissionChanged`, `OrphanDetected` and `NumberSkipped` and optional for `AlertRaised`. `AlertRaised` SHALL be allowed to carry any of the ten alert types of `Alert.type` in `data.alertType`, `clock_anomaly` included. `EnvelopeItem` SHALL carry `legalEntityId` (`Uuid`, required).

#### Scenario: Environment required for number events
- **WHEN** the test removes `environment` from an example event of each of the four number event types, and then from an `AlertRaised` event
- **THEN** the four SHALL fail validation against `LedgerEvent` and the `AlertRaised` one SHALL pass

#### Scenario: Clock anomaly alert
- **WHEN** the example `applyLedgerEvents.clock_anomaly` is validated
- **THEN** `type` SHALL be `AlertRaised`, `data.alertType` SHALL be `clock_anomaly`, and the `data.alertType` description SHALL say any value of `Alert.type` is accepted

#### Scenario: Envelope item names its legal entity
- **WHEN** the example `getCloudProvisioningBundle.success` is validated
- **THEN** every item SHALL have `legalEntityId` matching `Uuid`, and the `EnvelopeItem` schema SHALL list it in `required`
