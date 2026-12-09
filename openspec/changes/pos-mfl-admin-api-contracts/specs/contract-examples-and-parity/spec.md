# Capability: contract-examples-and-parity

Examples that prove each schema can be satisfied, tests that keep the five files equal to the design tables, and the parity checks with the fiscal port (E7), the instance ports (E6) and the device credential claims (E1). Normative text: `design.md` D3 and D10. All tests live in `tests/openapi/` of `../CC_SUIT_MFL` and run in `npm run test:unit` (step 13 of `verify`); `npm run check:openapi` (step 6) runs the lint of change `pos-mfl-scaffold` over the six YAML files.

## ADDED Requirements

### Requirement: One success example per operation, one example per error code
`services/*/openapi/examples/<operationId>.success.json` SHALL exist for each of the 74 operations (more cases allowed with other suffixes), and `services/fiscal-config/openapi/examples/errors/<CODE>.json` SHALL exist for each of the 60 codes of the catalogue. Request examples SHALL be in a `request` member and response examples in a `response` member with `status` and optional `headers`. Every example SHALL validate against the schema of its operation and status with Ajv 2020 (formats on), and no example SHALL contain a real tax identifier, a real name, a key, a certificate or a secret: tax ids, names and codes are obvious placeholders, and fingerprints and tokens are generated at test time from fixed seeds.

#### Scenario: Example coverage
- **WHEN** the test lists the example files
- **THEN** it SHALL find an `.success.json` for each of the 74 operation ids and an error file for each of the 60 codes, and no file for an unknown id or code

#### Scenario: Examples validate
- **WHEN** the test validates every example against its schema
- **THEN** all SHALL pass, and a mutated example (a required property removed) SHALL fail

#### Scenario: No sensitive content
- **WHEN** the secret scan (`scripts/check-secrets.sh`) and the key marker scan (`scripts/lib/scan-artifacts.mjs`) run over `services/*/openapi/`
- **THEN** both SHALL exit 0

#### Scenario: Case variants of an error code
- **WHEN** the test lists `examples/errors/<CODE>.<case>.json`
- **THEN** each SHALL have a catalogue code as prefix and validate like the base example, and `VALIDATION_FAILED.issuer_data_missing.json` SHALL exist (A-18)

#### Scenario: Error examples match the catalogue
- **WHEN** the test reads each error example
- **THEN** its `status` SHALL equal the catalogue status of its code, its envelope SHALL validate against `ErrorEnvelope`, and its `message` SHALL be at most 200 characters

### Requirement: The files equal the design tables
The inventory test SHALL hold a fixture derived from `design.md` D4 to D7 (operation id, method, path, security family, permission or node types, `x-error-codes` specifics, markers `x-terminal-facing` and `x-secret-response`, `Idem` and `If-Match` flags) and SHALL fail on any difference between the fixture and the files.

#### Scenario: Fixture row count
- **WHEN** the test loads the fixture
- **THEN** it SHALL have 74 rows: 26, 21, 18, 7 and 2 per file

#### Scenario: A renamed path is caught
- **WHEN** a temporary copy changes a path or a method
- **THEN** the inventory test SHALL fail naming the operation id

#### Scenario: A missing marker is caught
- **WHEN** a temporary copy removes `x-terminal-facing` from `fetchDocumentBySigningKey`
- **THEN** the test SHALL fail, and the set of `x-terminal-facing` operations SHALL otherwise be exactly the 7 of design D7 and D6

### Requirement: Shared schemas are equal where they are copied
`components.v1.yaml` SHALL define the 14 shared schemas of design D3 and `Lease` (15 in all); only the 14 are copied to other services. `outbox.v1.yaml` and the two `instance.v1.yaml` files SHALL contain copies of those they use, and a parity test SHALL assert deep equality with the canonical text for each copied schema. `fiscal-config.v1.yaml` and `provisioning.v1.yaml` SHALL reference them by relative `$ref`.

#### Scenario: Canonical set
- **WHEN** the test lists the schemas of `components.v1.yaml`
- **THEN** it SHALL find the 14 names of design D3 and `Lease`

#### Scenario: Copy drift
- **WHEN** a temporary copy changes the `SigningKey` pattern in `outbox.v1.yaml`
- **THEN** the parity test SHALL fail naming `SigningKey` and the file

#### Scenario: Same-service references
- **WHEN** the test reads `fiscal-config.v1.yaml` and `provisioning.v1.yaml`
- **THEN** every use of a shared schema SHALL be a `$ref` into `components.v1.yaml` and none SHALL redefine it

### Requirement: The terminal-facing operations are extracted for POS
`scripts/extract-terminal-api.mjs` SHALL read the four `openapi/*.v1.yaml` files and write `packages/fiscal-port/terminal-api/terminal-api.v1.json` (the vendor path decided by the S-1 review, shipped by the E7 export). The file SHALL be `{ contract: "pos-mfl-terminal-api", version, operations, schemas }` where `operations` holds exactly the 7 operations marked `x-terminal-facing` (`fetchDocumentBySigningKey`, `getLocalHealth`, `getLocalStatus`, `getCloudHealth`, `getCloudStatus`, `registerDevice`, `renewDeviceRegistration`), each with `operationId`, `method`, `path`, `target` (`central`, `local` or `cloud`), `security` (requirement objects, including the `deviceAccessToken` + `lanDeviceKey` pair), `xNodeTypes`, the request schema, one response schema per status, and `errorCodes`; and `schemas` holds the fully dereferenced component schemas they use, with no `$ref` that leaves the file. `version` SHALL equal `CONTRACT.json.terminalApi.version` of `@cc-suit/fiscal-port`. The script SHALL be deterministic (keys sorted, LF, one final LF), and `--check` SHALL exit 1 when the committed file differs from a fresh run.

#### Scenario: Seven operations
- **WHEN** the extractor runs
- **THEN** `operations` SHALL list exactly the 7 ids above in that order, and no operation without `x-terminal-facing`

#### Scenario: Self-contained
- **WHEN** the test walks the output looking for `$ref`
- **THEN** every `$ref` SHALL point inside `#/schemas/` of the same file, and every pointer SHALL resolve

#### Scenario: Deterministic and checked
- **WHEN** the extractor runs twice and `--check` runs after an edit of a source operation
- **THEN** the two outputs SHALL be byte-identical and `--check` SHALL exit 1 naming the file

#### Scenario: Security carried through
- **WHEN** the entry of `getLocalStatus` is read
- **THEN** its `security` SHALL be one requirement object with `deviceAccessToken` and `lanDeviceKey`, and `fetchDocumentBySigningKey` SHALL list `deviceAccessToken` only

### Requirement: Parity with the fiscal port (after E7)
Tests SHALL compare `SignedDocumentView`, the `submissionStatus` result item, `Authority`, `SubmissionErrorCode` and the `SigningKey` pattern of these files with the schemas of `@cc-suit/fiscal-port` (`packages/fiscal-port/schemas/v1/`), and the names `DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`, `DUPLICATE_SALE_KEY` with `catalogue/errors.v1.json`. Before E7 has released its schemas the tests SHALL be skipped with the reason `fiscal-port schemas not yet released (E7)` and the marker `UNSKIP-IN: pos-mfl-fiscal-port`; a skipped test without a marker SHALL fail a scaffold test. The five operations of the fiscal port and its error envelope SHALL NOT be redefined here.

#### Scenario: Equal after E7
- **WHEN** the tests are un-skipped at the Phase A gate
- **THEN** `SignedDocumentView`, the status item and `Authority` SHALL be deep-equal to the port's (compared after resolving references and ignoring annotations such as `description` and `format`; the status item carries the port's `not_found` conditional and the `maximum` 9007199254740991 of `number` and `attempts`), the only intended difference being `lastError.code`, which the contract narrows from the port pattern to the five `SubmissionErrorCode` names, each matching that pattern, and the five names SHALL be a subset of the port catalogue

#### Scenario: Pending marker
- **WHEN** the test scans for skipped tests before E7
- **THEN** each SHALL carry `UNSKIP-IN: pos-mfl-fiscal-port`

#### Scenario: No second definition of the five operations
- **WHEN** the test lists operation ids and paths
- **THEN** none SHALL be `sign`, `consult`, `folioStatus`, `reconcile` or `submissionStatus` and no path SHALL contain `/fiscal/v1/`

### Requirement: Parity with the instance ports of E6
Type-level and shape tests SHALL compare `RelayBatch.items` with the E6 type `RelayItem` (13 fields; `legalEntityRef` is `legalEntityId`, `terminalRef` is `terminalId`), `RegistryEntryBatch.entries` with `RegistryEntry` (6 fields; `terminalRef` is `terminalId`), `RegistryRecord` with the `known` arm of `RegistryAnswer` (`instanceId`, `instanceKind`, `kind`, `series`, `number`), `SealedDelivery` with `SealedPackage` (`deliveryId`, `ciphertext`, and the manifest fingerprints), and the submission-status item with the data an instance returns for `submissionStatus`, and `InstanceRegistrySettings` with the E6 type of the same name (`failClosedOnInDoubt`, `holdWindowSeconds`, `version`), which S-1 amendment A-19 adds to `pos-mfl-scaffold` design D3 together with the `settings()` accessor of `Submitter` and `RegistryClient`. A difference SHALL be fixed by a spec update of the change that is wrong, in the same lane, and SHALL NOT be fixed by editing a frozen file in a lane.

#### Scenario: Relay item
- **WHEN** the test maps the property names of `RelayBatch.items` through the rename table and compares them with `RelayItem`
- **THEN** the two sets SHALL be equal (13 each)

#### Scenario: Registry entry
- **WHEN** the same is done for `RegistryEntryBatch.entries` and `RegistryEntry`
- **THEN** the two sets SHALL be equal (6 each)

#### Scenario: Unreachable is not an HTTP answer here
- **WHEN** the test reads `lookupRegistryKey`
- **THEN** it SHALL have no response that represents `unreachable`; the instance maps a transport failure, a timeout or a 5xx to `RegistryAnswer.status: "unreachable"` itself, and the description SHALL say so

#### Scenario: Instance registry settings
- **WHEN** the test maps the properties of `InstanceRegistrySettings` and those of the E6 type of the same name returned by `Submitter.settings()` and `RegistryClient.settings()`
- **THEN** the sets SHALL be equal (3 each)

#### Scenario: Sealed package
- **WHEN** the test compares `SealedDelivery` with `SealedPackage`
- **THEN** `deliveryId` and `ciphertext` SHALL exist in both and the manifest of `SealedPackage` SHALL be derivable from `Delivery.items` (type and `fingerprintSha256`)

### Requirement: Parity with the device credential claims (E1)
A test SHALL assert that the claims named by the `x-node-types` rule (`node_type`, `sub`, `store_id`, `cnf.jkt`) exist in the golden device tokens of `pos-device-credential-k2-extension` once the orchestrator copy commit of E6 (S-1 amendment A-20, end of wave 0, after E1 merges) has populated `vendor/k2/`; the mechanism is E6's, not M03's. Before that to `vendor/k2/`; before that the test is skipped with the marker `UNSKIP-IN: pos-mfl-tenancy-and-auth`. The `deviceKey` JWK schema SHALL equal the schema of the issue request's `device_public_key` in the E1 contract files (`contracts/k2/`).

#### Scenario: Device key schema equals E1's
- **WHEN** the E1 fixtures are present
- **THEN** the `deviceKey` schema of `claimProvisioning` and the `devicePublicKey` schema of `registerDevice` SHALL be deep-equal to the E1 JWK schema

#### Scenario: Skipped with a marker before
- **WHEN** the fixtures are absent
- **THEN** the test SHALL be skipped with the marker and SHALL not fail

### Requirement: Fakes can be made from the files
The examples and schemas SHALL be sufficient to build a fake server of every console operation without reading any other file: a test SHALL start an in-process fake generated from `fiscal-config.v1.yaml` and `provisioning.v1.yaml` (route, validation of the request against the schema, answer of the `success` example) and call 5 operations through it (`createLegalEntity`, `listCafs`, `grantLease`, `createProvisioningCode`, `startCertificateRotation`).

#### Scenario: Fake answers the success examples
- **WHEN** the test calls the 5 operations with their request examples
- **THEN** each SHALL answer the status and body of its success example

#### Scenario: Fake refuses a bad request
- **WHEN** the test sends an unknown property to `createLegalEntity`
- **THEN** the fake SHALL answer 422 with a `VALIDATION_FAILED` envelope

### Requirement: Documentation of the contract
`services/fiscal-config/openapi/README.md` SHALL list the six files, the 74 operation ids by file, the permission and role tables, the error catalogue groups, the reading order for a consumer and the no-export rules R1 to R5, and SHALL state the UNCONFIRMED items. The README is owned by this change.

#### Scenario: README lists every operation
- **WHEN** the test reads the README
- **THEN** every `operationId` of the five files SHALL appear in it

#### Scenario: README states the unconfirmed items
- **WHEN** the test reads the README
- **THEN** it SHALL contain the words `UNCONFIRMED` and the names of the open questions OQ-AP-1 to OQ-AP-11
