# Capability: certificate-rotation-and-revocation

`services/fiscal-config/src/provisioning/rotation/`, changelog `0204`, `0205`, and the instance and cloud extensions. Operations `startCertificateRotation`, `listCertificateRotations`, `getCertificateRotation`, `getCloudProvisioningBundle`, `acknowledgeCloudProvisioning` (S-1 amendment A-16); `revokeCertificate` deliveries (M04 operation). Detail in `design.md` D4, D6. The certificate issuer is not contacted by revocation (a separate act). The 72-hour failure rule is a placeholder.

## ADDED Requirements

### Requirement: A rotation targets every active instance and the cloud, and completes only when all have the new certificate
`startCertificateRotation` SHALL create a rotation and one `certificate_rotation` delivery per `active` local and standby instance of the entity plus the cloud item, SHALL allow one open rotation per entity, and SHALL complete (new certificate `active`, old `retired`) only when every target acknowledged and the cloud state is `updated`.

#### Scenario: Start
- **WHEN** an entity has 2 local instances, 1 standby and the cloud, a pending certificate and `effectiveFrom` one hour ahead
- **THEN** the answer SHALL be 202 with `deliveries` 3, `cloud.state` `pending`, `counts.total` 3 and the rotation `in_progress`

#### Scenario: Completion
- **WHEN** the 3 instances acknowledge and the cloud acknowledges
- **THEN** the rotation SHALL be `completed`, the new certificate `active` and the old `retired`, all in one transaction

#### Scenario: One instance behind
- **WHEN** 2 of 3 instances and the cloud acknowledge
- **THEN** the rotation SHALL stay `in_progress`, the old certificate SHALL stay `active`, and `counts` SHALL read total 3, acknowledged 2, failed 0

#### Scenario: Failed acknowledgement
- **WHEN** one instance acknowledges `failed` with `custody_locked`
- **THEN** `counts.failed` SHALL be 1 and the rotation SHALL stay `in_progress`

#### Scenario: Conflicts and refusals
- **WHEN** a second rotation starts for the entity, the target certificate is not `pending`, or is expired
- **THEN** the answers SHALL be 409 `ROTATION_CONFLICT`, 409 `CERTIFICATE_STATE_CONFLICT` and 422 `CERTIFICATE_EXPIRED`

#### Scenario: Time limit
- **WHEN** the rotation is incomplete at `effectiveFrom` + 72 hours
- **THEN** it SHALL become `failed`, outstanding deliveries SHALL expire with ciphertext deleted, a critical alert SHALL name the instances behind, and the old certificate SHALL still be `active`

#### Scenario: First activation
- **WHEN** `fromCertificateId` is null
- **THEN** the rotation SHALL complete with the new certificate `active` and nothing retired

### Requirement: Instances keep both certificates until the effective time
The instance SHALL sign with the old certificate before `effectiveFrom` and with the new one from `effectiveFrom`, and SHALL never leave a moment with no usable certificate.

#### Scenario: Switch moment
- **WHEN** documents are signed at `effectiveFrom` minus 1 second and at `effectiveFrom`
- **THEN** the first SHALL verify with the old certificate and the second with the new one, with continuous numbering

#### Scenario: Cloud
- **WHEN** the cloud instance reads the bundle with its `mfl-fiscal-config` credential, finds the rotation item and acknowledges it with `outcome` `installed`
- **THEN** `cloud.state` SHALL become `updated`, the acknowledgement answer SHALL carry that rotation, and the cloud custody SHALL use the new item from `effectiveFrom`

### Requirement: The cloud instance reads one bundle and acknowledges it (S-1 amendment A-16)
`getCloudProvisioningBundle` SHALL answer `{ items, leases, asOf }` for the one `cloud` instance of the tenant, with `EnvelopeItem` values that carry KMS ciphertext only (`envelope` null for `type` `revocation`) and the active leases of that instance, and SHALL accept only `instanceCredential` of audience `mfl-fiscal-config` and `instance_kind` `cloud` whose `sub` equals the path `instanceId` (A-23). `acknowledgeCloudProvisioning` SHALL be idempotent on the same `asOf` and `outcome`, SHALL refuse an `installed` entry that is not in the bundle with 422 `DELIVERY_FINGERPRINT_MISMATCH` and SHALL move `cloud.state` of the open rotation.

#### Scenario: Bundle content
- **WHEN** the cloud instance of a tenant has one certificate, one CAF and a lease 1 to 10,800
- **THEN** the bundle SHALL hold two `EnvelopeItem` values whose `envelope` has the five members and one `Lease`, and a scan of the response and logs for PEM markers, `RSASK` and the passphrase SHALL find nothing

#### Scenario: Credential checks
- **WHEN** the bundle is requested with a credential of audience `mfl-outbox`, with a credential of audience `mfl-fiscal-config` and `subject_kind` `outbox`, with a credential whose `sub` is another instance, and with a user token
- **THEN** the answers SHALL be 401 `UNAUTHENTICATED`, 403 `SCOPE_VIOLATION`, 403 `SCOPE_VIOLATION` and 401 `UNAUTHENTICATED`, and the third SHALL not name the owner of the instance

#### Scenario: Revoked instance
- **WHEN** the cloud instance is revoked
- **THEN** both operations SHALL answer 403 `INSTANCE_REVOKED`

#### Scenario: Acknowledgement idempotent and checked
- **WHEN** the same acknowledgement is sent twice, and then one with a fingerprint that is not in the bundle
- **THEN** the repeat SHALL answer 200 with the same body, and the second call SHALL answer 422 `DELIVERY_FINGERPRINT_MISMATCH` and change nothing

#### Scenario: Revocation item
- **WHEN** a certificate held by the cloud is revoked
- **THEN** the next bundle SHALL hold an item of `type` `revocation` with `envelope` null and the fingerprint, until the cloud acknowledges it

#### Scenario: Cloud adapter end to end
- **WHEN** the cloud extension runs its real `HttpFiscalConfigInvoker` against the fiscal-config handlers in process
- **THEN** items and leases SHALL reach the M07 custody and lease installer, the acknowledgement SHALL carry the installed fingerprints and `asOf`, and a second poll SHALL not offer the acknowledged items again

### Requirement: Certificate revocation reaches every holder
`revokeCertificate` SHALL schedule one `certificate_revocation` delivery per instance that holds the certificate (fingerprint only) and the cloud removal, and SHALL not contact the certificate issuer.

#### Scenario: Deliveries
- **WHEN** a certificate held by 3 instances and the cloud is revoked
- **THEN** 3 revocation deliveries SHALL exist with manifests holding the fingerprint and no secret, and a `revocation` item for the cloud SHALL be queued in the bundle

#### Scenario: Effect
- **WHEN** the instances acknowledge
- **THEN** none SHALL be able to open the revoked certificate, and signing SHALL answer `CERTIFICATE_ERROR` until a new certificate is delivered

### Requirement: Rotation tables follow the template
`certificate_rotation` and `rotation_target` SHALL have forced RLS, be registered in the harness and enforce one open rotation per entity by a partial unique index.

#### Scenario: Index
- **WHEN** raw SQL inserts a second `scheduled` rotation for one entity
- **THEN** it SHALL fail with SQLSTATE 23505

#### Scenario: Harness
- **WHEN** the isolation suite runs
- **THEN** both tables SHALL pass
