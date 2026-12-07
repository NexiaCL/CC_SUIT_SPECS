# Capability: instance-companion-api

`services/local-instance/openapi/instance.v1.yaml` (7 operations) and `services/cloud-instance/openapi/instance.v1.yaml` (2 operations). Routes next to the fiscal port, under `/instance/v1/`: the health and version probe for failover and the "update required" display, the credentialed status, and device registration of terminals to the local instance by one-time code. Normative text: `design.md` D7. Sources: doc 3 sections 7.2, 7.10, 8.1; `architecture.md` D-4; `pos-mfl-fiscal-port` design "Needed but not in an S-1 contract" items 2 and 3; E1 design D3 to D5.

## ADDED Requirements

### Requirement: Routes are outside the fiscal port prefix
Every operation of these two files SHALL have a path that starts with `/instance/v1/`. No path SHALL start with `/fiscal/v1/`, so that the rule of the fiscal port that any other route under `/fiscal/v1/` answers `UNKNOWN_OPERATION` stays true.

#### Scenario: Prefix
- **WHEN** the test lists the paths of both files
- **THEN** all 9 operations SHALL have a path that starts with `/instance/v1/` and none with `/fiscal/v1/`

#### Scenario: Operation ids are unique across files
- **WHEN** the lint runs over both files together
- **THEN** the ids `getLocalHealth`, `getLocalStatus`, `getCloudHealth`, `getCloudStatus` SHALL be four distinct ids

### Requirement: Public health probe that leaks nothing
`getLocalHealth` and `getCloudHealth` SHALL have `security: []`, answer HTTP 200 for `ok` and `degraded` and HTTP 503 for `unavailable` with the same `HealthResponse` body, and be marked `x-terminal-facing: true`. `HealthResponse` SHALL have exactly `status` (`ok`, `degraded`, `unavailable`), `instance` (`{ kind, portVersion }`), `supportedApiVersions` (array of strings), `softwareVersion` (1 to 32 characters) and `time`. It SHALL carry no identifier, tenant, store, terminal, counter, lease or key datum. `ok` SHALL mean that the instance can sign, `degraded` that it answers reads but cannot sign, `unavailable` that a dependency failed. The two files SHALL define `HealthResponse` with identical text.

#### Scenario: Body is minimal
- **WHEN** the test lists the properties of `HealthResponse` (top level and `instance`)
- **THEN** they SHALL be exactly `status`, `instance`, `supportedApiVersions`, `softwareVersion`, `time`, `kind`, `portVersion`

#### Scenario: Statuses
- **WHEN** the test reads the responses of `getLocalHealth`
- **THEN** it SHALL declare 200 and 503 with the same schema and a 429 with `Retry-After`

#### Scenario: Same schema in both files
- **WHEN** the parity test compares `HealthResponse` of the two files
- **THEN** they SHALL be deep-equal

#### Scenario: Meaning of degraded
- **WHEN** the test reads the description of `status`
- **THEN** it SHALL define `ok`, `degraded` and `unavailable` as above

#### Scenario: Supported versions
- **WHEN** the example `getLocalHealth.success` is validated
- **THEN** `supportedApiVersions` SHALL contain `"1"` and `instance.portVersion` SHALL be a semantic version text with major 1

#### Scenario: Container liveness is another route
- **WHEN** the test reads the description of `getLocalHealth`
- **THEN** it SHALL say that the container route `/healthz` is liveness only and is not this probe

### Requirement: Credentialed status
`getLocalStatus` SHALL require `deviceAccessToken` and `lanDeviceKey` together (token plus device-key proof), and `getCloudStatus` SHALL accept `deviceAccessToken` only; both SHALL be marked `x-terminal-facing: true`. `InstanceStatus` SHALL have `instance` (`{ id, kind, portVersion }`), `softwareVersion`, `supportedApiVersions`, `capabilities` (array of strings), `signing` (`{ ready, blockers }`), `registry` (`{ check, lastReachableAt }`), `relay` (`{ backlog, oldestUnrelayedAt }`) and `serverTime`. `signing.blockers` SHALL be an array of `lease_expired`, `lease_exhausted`, `no_lease`, `custody_locked`, `database_unavailable`, `revoked`, `clock_anomaly`, `environment_unset`, and SHALL be empty when `ready` is `true`.

#### Scenario: Ready means no blockers
- **WHEN** the example `getLocalStatus.ready` is validated
- **THEN** `signing.ready` SHALL be `true` and `signing.blockers` SHALL be `[]`

#### Scenario: Blocked
- **WHEN** the example `getLocalStatus.blocked` is validated
- **THEN** `signing.ready` SHALL be `false` and `blockers` SHALL contain `lease_expired`

#### Scenario: Blockers are an enum of 8
- **WHEN** the test reads the enum
- **THEN** it SHALL have exactly the 8 values

#### Scenario: Credentials
- **WHEN** the test reads the security of the two operations
- **THEN** `getLocalStatus` SHALL list one requirement object with `deviceAccessToken` and `lanDeviceKey` together and `getCloudStatus` SHALL list `deviceAccessToken` only

#### Scenario: Revoked device
- **WHEN** the example `DEVICE_REVOKED` is read
- **THEN** it SHALL be 403 and `getLocalStatus` SHALL list it

### Requirement: Registration code issued on the local instance
`issueRegistrationCode` SHALL take a `userToken` with the permission `fiscal.provisioning.manage`, the body `{ terminalId, ttlSeconds }` (`ttlSeconds` 60 to 3,600, default 900), SHALL answer 201 `{ codeId, code, terminalId, expiresAt }` once (`x-secret-response: true`, `Cache-Control: no-store`), and SHALL answer `AUTH_UNAVAILABLE` (503) when no key set of the issuer is cached and none can be fetched. The code SHALL have 12 characters from the 31-character alphabet of the provisioning code in three hyphen-separated groups of four, SHALL be single use, SHALL be bound to `terminalId`, SHALL be stored only as a hash, and SHALL become `locked` after 5 failed attempts. It SHALL be distinct from the terminal enrolment PIN.

#### Scenario: Code shape and entropy
- **WHEN** the example `issueRegistrationCode.success` is validated and the test computes `12 * log2(31)`
- **THEN** `code` SHALL match three groups of four characters of the alphabet and the entropy SHALL round to 59.5 bits

#### Scenario: Default life
- **WHEN** the test reads the request schema
- **THEN** `ttlSeconds` SHALL have `minimum: 60`, `maximum: 3600`, `default: 900`

#### Scenario: No JWKS
- **WHEN** the example `AUTH_UNAVAILABLE` is read
- **THEN** it SHALL be 503 and `issueRegistrationCode`, `revokeDeviceRegistration`, `listDeviceRegistrations` and `registerDevice` SHALL list it

#### Scenario: Scope of the issuer
- **WHEN** the test reads the description
- **THEN** it SHALL say that the token's tenant and a store scope SHALL match the instance's store, else `SCOPE_VIOLATION`

### Requirement: Device registration binds the terminal's device key and issues no certificate
`registerDevice` SHALL take a `deviceAccessToken` of `node_type` `terminal`, an `X-Device-Proof` signed with the key being registered (proof of possession), and the body `{ code, devicePublicKey }` where `devicePublicKey` is an EC P-256 JWK with exactly `kty`, `crv`, `x`, `y`. It SHALL check, in this order: shape (`VALIDATION_FAILED`), token scope (`SCOPE_VIOLATION` when the token's store differs from the instance's), the code for the token's `sub` (`REGISTRATION_CODE_INVALID`, uniform for unknown, used, expired, locked or another terminal's code), the key (`DEVICE_KEY_REJECTED`), that the `Jkt` of the key equals `cnf.jkt` of the token (`DEVICE_KEY_MISMATCH`) and that the proof verifies with that key (`UNAUTHENTICATED`). It SHALL answer 201 `DeviceRegistration` with `registrationId`, `terminalId`, `keyThumbprint`, `state`, `registeredAt`, `expiresAt`, `renewAfter`, `lastSeenAt`. No response of this change SHALL contain a certificate or a private key; the instance acts as no certificate authority and the terminal authenticates on the LAN with its K2 access token plus a device-key proof whose key `Jkt` the instance has pinned. TLS on the LAN is server-only, with the server certificate pinned by the terminal at enrolment (K2 extension D13).

#### Scenario: Registration answer
- **WHEN** the example `registerDevice.success` is validated
- **THEN** `state` SHALL be `active`, `keyThumbprint` SHALL match `Jkt`, and the response SHALL have no property named like `certificate`, `pem` or `chain`

#### Scenario: Lease numbers are recomputed
- **WHEN** the test computes `7 * 86400` and `0.8 * 604800`
- **THEN** the example SHALL have `expiresAt - registeredAt` equal to 604,800 seconds and `renewAfter - registeredAt` equal to 483,840 seconds

#### Scenario: Order of checks
- **WHEN** the test reads the description of `registerDevice`
- **THEN** it SHALL list the six checks in the order given

#### Scenario: Uniform refusal
- **WHEN** the examples of `REGISTRATION_CODE_INVALID` for unknown, used, expired, locked and foreign-terminal codes are compared
- **THEN** status, `code` and `message` SHALL be identical

#### Scenario: Key mismatch
- **WHEN** the example `DEVICE_KEY_MISMATCH` is read
- **THEN** it SHALL be 422 and its description SHALL say the LAN key is the key the K2 credential is bound to

#### Scenario: LAN key source model is stated (S-1 amendment A-1)
- **WHEN** the test reads the description of `registerDevice`
- **THEN** it SHALL state that the body member is `devicePublicKey`, that the branch server route `PUT /lan/v1/device-keys/self` of P15 uses the same member name and the same code `DEVICE_KEY_MISMATCH` (E1 D13 item 6), that a LAN server without a key for `cnf.jkt` answers the uniform 401, and that the `/lan/v1/device-keys/self` route is not an operation of this contract

#### Scenario: The branch server route is not an operation here
- **WHEN** the inventory test lists every path of the five files
- **THEN** no path SHALL start with `/lan/v1/`

#### Scenario: Pinning is stated
- **WHEN** the test reads the description of `DeviceRegistration`
- **THEN** it SHALL state that the instance accepts a request only if the `Jkt` of the key of its `X-Device-Proof` equals `keyThumbprint`, equals `cnf.jkt` of the token, and the registration is `active`, and that no certificate is issued and no client certificate is used

#### Scenario: Re-registration replaces
- **WHEN** the test reads the description of `registerDevice`
- **THEN** it SHALL say that registering a terminal again replaces its previous registration, which becomes `revoked`

#### Scenario: Rate limit
- **WHEN** the test reads `registerDevice`
- **THEN** it SHALL declare a 429 response with `Retry-After`

### Requirement: Renewal, revocation and listing
`renewDeviceRegistration` SHALL authenticate with `deviceAccessToken` and `lanDeviceKey` together (the token may be expired within the LAN grace of K2 extension D13), require the path `terminalId` to equal the pinned terminal, extend `expiresAt` by one lease from the moment of the call and answer the `DeviceRegistration`; an `expired` registration SHALL answer `DEVICE_REVOKED` and require a new code. `revokeDeviceRegistration` SHALL take a `userToken` with `fiscal.provisioning.manage`, be idempotent and answer the registration with `state: "revoked"`; it SHALL take effect immediately on the LAN. `listDeviceRegistrations` SHALL take `fiscal.read`, answer at most 500 items and have no pagination parameters.

#### Scenario: Renewal answer
- **WHEN** the example `renewDeviceRegistration.success` is validated
- **THEN** `expiresAt` SHALL equal the example's renewal time plus 604,800 seconds, `renewAfter` SHALL be 483,840 seconds after that time, and `state` SHALL be `active`

#### Scenario: Expired needs a new code
- **WHEN** the description of `renewDeviceRegistration` is read
- **THEN** it SHALL say that an expired registration cannot be renewed

#### Scenario: Revocation is immediate on the LAN
- **WHEN** the description of `revokeDeviceRegistration` is read
- **THEN** it SHALL say that revocation is immediate on the LAN and that K2 access tokens keep their lifetime

#### Scenario: Listing has no cursor
- **WHEN** the test reads `listDeviceRegistrations`
- **THEN** it SHALL declare no `limit` and no `cursor` parameter and `maxItems: 500`

### Requirement: The cloud instance has no device registration
`services/cloud-instance/openapi/instance.v1.yaml` SHALL define only `getCloudHealth` and `getCloudStatus`. The cloud instance SHALL authenticate callers by `deviceAccessToken` only.

#### Scenario: Two operations
- **WHEN** the inventory test counts operations in the cloud file
- **THEN** it SHALL find 2, and no path containing `devices` or `registration-codes`
