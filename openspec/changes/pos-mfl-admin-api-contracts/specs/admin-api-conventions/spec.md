# Capability: admin-api-conventions

Files, versions, security, permissions, errors, pagination, concurrency, idempotency, limits and the no-export rule of the MFL admin APIs. Normative tables are in `design.md` D1 to D3, D8, D9 and D11. Files live under `services/*/openapi/` of `../CC_SUIT_MFL`; this change writes them from the design and tests them; no server code exists.

## ADDED Requirements

### Requirement: Five operation files, one components file, one catalogue
The repository SHALL contain `services/fiscal-config/openapi/components.v1.yaml` (no paths), `fiscal-config.v1.yaml`, `provisioning.v1.yaml`, `services/outbox/openapi/outbox.v1.yaml`, `services/local-instance/openapi/instance.v1.yaml`, `services/cloud-instance/openapi/instance.v1.yaml` and `services/fiscal-config/openapi/error-codes.v1.json`. Each YAML file SHALL be OpenAPI `3.1.0`, valid according to `@apidevtools/swagger-parser`, with `info.version` `1.0.0` and `info.x-contract` `pos-mfl-admin-api`. The five operation files SHALL define 26, 21, 18, 7 and 2 operations (74 in all), each with a unique `operationId`, the ids of design D4 to D7.

#### Scenario: Operation counts and ids
- **WHEN** the inventory test loads the five operation files
- **THEN** it SHALL find 26, 21, 18, 7 and 2 operations, 74 unique `operationId` values, and the sets of ids, methods and paths of the design tables, with no extra and no missing operation

#### Scenario: Files validate
- **WHEN** `npm run check:openapi` runs over the six YAML files
- **THEN** it SHALL exit 0 and print `6 files checked`

#### Scenario: A path outside the designed set
- **WHEN** a test adds an operation `exportCertificate` to a temporary copy of `fiscal-config.v1.yaml`
- **THEN** the inventory test SHALL fail naming the operation id

#### Scenario: Paths use only the designed prefixes
- **WHEN** the test lists the paths of all files
- **THEN** every path SHALL start with `/v1/` or `/instance/v1/`, and none SHALL start with `/fiscal/v1/`

### Requirement: Requests are closed, responses are open
Every request body schema SHALL have `additionalProperties: false`. Every response schema SHALL NOT set `additionalProperties: false`. A query or path parameter SHALL be validated by type and pattern.

#### Scenario: Closed requests
- **WHEN** the test walks every `requestBody` schema, following references
- **THEN** each object schema SHALL have `additionalProperties: false`

#### Scenario: Open responses
- **WHEN** the test walks every response schema
- **THEN** none SHALL set `additionalProperties: false`

#### Scenario: Unknown request field in an example
- **WHEN** a test adds an unknown property to a request example and validates it
- **THEN** validation SHALL fail

### Requirement: Tenant and scope come from the credential
No request body, query or path parameter SHALL be named `tenantId` or `tenant_id`. Operations of `userToken` SHALL state a permission in `x-permission` from the 13 names of design D2. Operations of `deviceAccessToken` SHALL state the accepted node types in `x-node-types` and, where a path id is the caller's own identity, `x-sub-must-equal` naming the path parameter. Operations of `instanceCredential` SHALL state `x-audience` (`mfl-outbox` or `mfl-fiscal-config`) and, where it applies, `x-instance-kind: cloud` or `x-subject-kind` (`outbox`, `cloud`).

#### Scenario: No tenant in requests
- **WHEN** the test scans every parameter and request property name
- **THEN** it SHALL find no `tenantId` and no `tenant_id`

#### Scenario: Every console operation names a permission
- **WHEN** the test lists operations whose security includes `userToken`
- **THEN** each SHALL have `x-permission` in the set of 13 names, and the set of names used SHALL be exactly those 13

#### Scenario: Device operations name node types
- **WHEN** the test lists operations whose security includes `deviceAccessToken`
- **THEN** each SHALL have `x-node-types` that is a non-empty subset of `terminal`, `branch_server`, and the instance-facing provisioning operations SHALL have `x-sub-must-equal: instanceId`

#### Scenario: Instance credential has two audiences
- **WHEN** the test lists operations whose security includes `instanceCredential`
- **THEN** `relayDocuments`, `publishRegistryEntries`, `lookupRegistryKey` and `getSubmissionStatuses` SHALL have `x-audience: mfl-outbox`; `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` SHALL have `x-audience: mfl-fiscal-config` and `x-instance-kind: cloud`; `applyLedgerEvents` SHALL have `x-audience: mfl-fiscal-config` and `x-subject-kind: outbox`; `getLegalEntityIssuer` SHALL have `x-audience: mfl-fiscal-config` and `x-subject-kind` of exactly `outbox` and `cloud`; no other operation SHALL use the scheme, and the scheme description SHALL name both audiences and say that a credential of one audience is refused on an operation of the other

#### Scenario: Token confusion is stated
- **WHEN** the test reads the description of the `userToken` scheme
- **THEN** it SHALL say that a token with a `node_type` claim is refused

### Requirement: Security schemes
Every operation SHALL declare a `security` list that uses only the schemes `userToken`, `deviceAccessToken`, `lanDeviceKey` (an `apiKey` scheme in the header `X-Device-Proof`, the LAN proof of `pos-device-credential-k2-extension` D13), `instanceCredential` and the empty list. `lanDeviceKey` SHALL appear only inside one security requirement object together with `deviceAccessToken` (both are required, a logical AND), and the file SHALL declare no `mutualTLS` scheme. The empty list SHALL appear only on `claimProvisioning`, `getLocalHealth` and `getCloudHealth`.

#### Scenario: LAN scheme is a header proof, never mutual TLS
- **WHEN** the test reads `components.securitySchemes` of `instance.v1.yaml` and every operation that lists `lanDeviceKey`
- **THEN** `lanDeviceKey` SHALL be `type: apiKey`, `in: header`, `name: X-Device-Proof`, no scheme SHALL have `type: mutualTLS`, and each such operation SHALL list it in the same requirement object as `deviceAccessToken`

#### Scenario: No other unauthenticated operation
- **WHEN** the test lists operations with `security: []`
- **THEN** it SHALL find exactly `claimProvisioning` (which also carries `x-credential: provisioningCode`), `getLocalHealth`, `getCloudHealth`

#### Scenario: Scheme set
- **WHEN** the test collects the scheme names used in all files
- **THEN** the set SHALL be a subset of the four named schemes

### Requirement: One error envelope and a catalogue of 60 codes
Every non-2xx response of every operation SHALL reference the `ErrorEnvelope` schema `{ error: { code, message (maximum 200 characters), correlationId, details } }` and carry the header `X-Correlation-Id`. `error-codes.v1.json` SHALL list 60 codes with HTTP status, meaning and `details` keys (15 common, 18 fiscal-config, 14 provisioning, 9 outbox and registry, 4 instance companion), a list `implicit` (codes that no operation lists because a rule adds them) and a list `itemCodes` (`NUMBER_CONFLICT`, `INVALID_ITEM`, `SCOPE_VIOLATION` as per-item codes of `relayDocuments`; `INVALID_ITEM` and `SCOPE_VIOLATION` are also per-event codes of `applyLedgerEvents`). Each operation SHALL list its specific codes in `x-error-codes`, and the implied codes of design D2 SHALL be present in its responses.

#### Scenario: Catalogue size and groups
- **WHEN** the test reads the catalogue
- **THEN** it SHALL have 60 distinct codes in the groups 15, 18, 14, 9, 4, each with a status

#### Scenario: Every listed code exists
- **WHEN** the test reads `x-error-codes` of every operation
- **THEN** every code SHALL be in the catalogue and, for each response status, the status SHALL equal the catalogue status of the code

#### Scenario: No orphan code
- **WHEN** the test unions the codes listed by operations, the codes implied by rule and the `implicit` list
- **THEN** every catalogue code SHALL be in that union

#### Scenario: Implied codes present
- **WHEN** the test checks an operation with a body, a path id, `If-Match` and `Idempotency-Key` (`updateLegalEntity` and `createLegalEntity`)
- **THEN** their responses SHALL include 401, 403, 404 (where a path id exists), 412 and 428 (where `If-Match`), 409 `IDEMPOTENCY_KEY_REUSED` (where the header), 413, 422 and 500

#### Scenario: Message bound
- **WHEN** the test reads the `message` schema
- **THEN** `maxLength` SHALL be 200

### Requirement: Pagination, concurrency and idempotency are the same everywhere
Every list operation SHALL accept `limit` (integer 1 to 200, default 50) and `cursor` (string, at most 512 characters) and answer `{ items, nextCursor }`, except `listDeviceRegistrations` (at most 500 items, no pagination in v1). Every operation marked "If-Match" in design D4 to D6 SHALL declare an `If-Match` header parameter and answer an `ETag` header. Every operation marked "Idem" SHALL declare an `Idempotency-Key` header parameter (UUID) and a `Idempotency-Replayed` response header on its success response.

#### Scenario: List shape
- **WHEN** the test inspects the success response of every operation whose id starts with `list`
- **THEN** each SHALL have `items` and `nextCursor` (string or null), and `limit` and `cursor` parameters with the stated bounds, with the single exception `listDeviceRegistrations`

#### Scenario: If-Match operations
- **WHEN** the test lists operations with an `If-Match` parameter
- **THEN** the set SHALL be exactly `updateLegalEntity`, `bindStoreToLegalEntity`, `putAlertSettings`, `switchSigningEnvironment`, `putOutboxSettings`, and each SHALL answer 412 and 428

#### Scenario: Idempotent creates
- **WHEN** the test lists operations with an `Idempotency-Key` parameter
- **THEN** the set SHALL be exactly `createLegalEntity`, `importCertificate`, `importCaf`, `grantLease`, `annulNumbers`, `createProvisioningCode`, `startCertificateRotation`, `requestLease`, `resolveInDoubt`, `resolveSaleKeyPair`

#### Scenario: Cache control
- **WHEN** the test reads every success response
- **THEN** each SHALL declare `Cache-Control` with `no-store`, except the success answer of `getLegalEntityIssuer` (S-1 amendment A-24, design D5), which SHALL declare `private, max-age=0, must-revalidate`

### Requirement: The no-export rule is testable
No response schema of any operation SHALL have a property that holds a private key, a certificate, a CAF, a passphrase or a PKCS#12 file. The only response schemas with key-bearing bytes SHALL be `SealedDelivery` and `EnvelopeItem`. `SealedDelivery` SHALL be returned by `getDeliveryContent` alone, whose security SHALL be `deviceAccessToken` with `x-node-types: [branch_server]` and `x-sub-must-equal: instanceId` and SHALL NOT include `userToken`. `EnvelopeItem` (envelope-encrypted under the managed key service, never plaintext) SHALL be returned by `getCloudProvisioningBundle` alone, whose security SHALL be `instanceCredential` with `x-audience: mfl-fiscal-config`, `x-instance-kind: cloud` and `x-sub-must-equal: instanceId` and SHALL NOT include `userToken`. The properties `pkcs12Base64` and `passphrase` SHALL appear only in `ImportCertificateRequest`, and `cafXmlBase64` only in `ImportCafRequest`. `Certificate` SHALL have exactly 20 properties and `Caf` exactly 15, the lists of design D4. No schema SHALL have a key size, a public key, a modulus or a key fingerprint of the signing certificate. The three operations that return a one-time secret (`createProvisioningCode`, `issueRegistrationCode`, `claimProvisioning`) SHALL be marked `x-secret-response: true` and no other.

#### Scenario: Lint passes with two allow-list entries
- **WHEN** `scripts/lint-openapi.mjs` runs over the files with `scripts/openapi-keyword-allowlist.json` of 2 entries
- **THEN** it SHALL exit 0, and with the allow list emptied it SHALL exit 1 naming `ImportCertificateRequest.pkcs12Base64` and `ImportCertificateRequest.passphrase`

#### Scenario: Sealed exits are unique
- **WHEN** the inventory test finds the schemas with a property named `ciphertext` and those with a property named `encryptedPayload`
- **THEN** exactly one schema each (`SealedDelivery`, `EnvelopeItem`) SHALL be found, each referenced by exactly one response (`getDeliveryContent`, `getCloudProvisioningBundle`)

#### Scenario: Sealed exits are not reachable from the console
- **WHEN** the test reads the security of `getDeliveryContent` and `getCloudProvisioningBundle`
- **THEN** neither SHALL include `userToken`, and each path SHALL contain `{instanceId}`

#### Scenario: The cloud bundle holds no plaintext key material
- **WHEN** the test lists the property names of `EnvelopeItem` and `CloudProvisioningBundle`
- **THEN** none SHALL match the E6 deny list, the only property that can hold secret bytes SHALL be `envelope.encryptedPayload` (with `encryptedDataKey` wrapped by the KMS), and no `format: binary` SHALL appear

#### Scenario: Metadata lists
- **WHEN** the test lists the property names of `Certificate` and `Caf`
- **THEN** they SHALL equal the 20 and 15 names of design D4

#### Scenario: Secret-returning operations
- **WHEN** the test collects `x-secret-response`
- **THEN** it SHALL be exactly the three operations named

#### Scenario: Mutants are caught
- **WHEN** a temporary copy adds `privateKey` to `Certificate`, then adds `ciphertext` to `Claim`, then adds `userToken` to `getDeliveryContent`, then adds `application/x-pkcs12` to a response, then adds `privateKey` to `EnvelopeItem`, then adds `userToken` to `getCloudProvisioningBundle`
- **THEN** the checks SHALL fail each time with a different message

### Requirement: No operation hides a state change in a read
Every operation with method `GET` SHALL be safe: its description SHALL not state a side effect, and no `GET` SHALL declare a request body. State changes SHALL be `POST`, `PUT` or `PATCH`.

#### Scenario: GET has no body
- **WHEN** the test walks every `GET` operation
- **THEN** none SHALL have a `requestBody`

### Requirement: Limits are declared
The import operations SHALL declare a request body limit of 262,144 bytes and `relayDocuments` 4,194,304 bytes in the description and `x-max-body-bytes`; the other operations declare 1,048,576. Batch sizes (`relayDocuments` 1 to 100, `publishRegistryEntries` 1 to 200, `getSubmissionStatuses` 1 to 100, annulment ranges 1 to 100) SHALL be `minItems` and `maxItems`.

#### Scenario: Limits match the table
- **WHEN** the test reads `x-max-body-bytes` and the array bounds
- **THEN** they SHALL equal the values of design D11

### Requirement: Uniform refusals
`PROVISIONING_CODE_INVALID` and `REGISTRATION_CODE_INVALID` SHALL be the only responses of their operation for an unknown, used, expired, locked or foreign code, with one message. `NOT_FOUND` SHALL be the response for an unknown resource and for a resource outside the caller's tenant or scope.

#### Scenario: One answer for every invalid code
- **WHEN** the test reads the response examples of `claimProvisioning` and `registerDevice` for each invalid-code case (unknown, used, expired, locked)
- **THEN** all examples of one operation SHALL have the same status, code and message

### Requirement: Versioning
Adding an optional response field, an optional request field, an operation, an error code or a response enum value SHALL be a MINOR change of `info.version`; any other change SHALL be MAJOR with a new path prefix. Consumers SHALL ignore unknown response properties and treat an unknown error code by its HTTP status class.

#### Scenario: Rule is written
- **WHEN** the test reads `info.description` of each operation file
- **THEN** it SHALL contain the MINOR and MAJOR rules and the consumer rules
