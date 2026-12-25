# Capability: console-api-client

`web/src/app/features/_api/`. Detail in `design.md` D1, D2. The console implements 50 of the 74 operations of E7b; the other 24 are instance-facing, service-facing or terminal-facing.

## ADDED Requirements

### Requirement: Types are generated from the contract and detected when stale
`features/_api/generated/` SHALL hold types generated from the five OpenAPI files, each with a header carrying the SHA-256 of its source YAML. A unit test SHALL recompute the hash from `../services/*/openapi/` and fail when it differs.

#### Scenario: Fresh
- **WHEN** the stale test runs with the sibling folders present
- **THEN** all 4 headers SHALL equal the file hashes

#### Scenario: Stale
- **WHEN** a temporary copy of a YAML file differs by one byte
- **THEN** the test SHALL fail naming the generated file

#### Scenario: Absent folder
- **WHEN** the services folder is absent
- **THEN** the test SHALL warn and pass

### Requirement: One typed method per console operation
The client SHALL expose exactly the 50 operations of `design.md` D1, with the HTTP method, path, query, body and response of the contract, and SHALL expose none of the 24 others (including `lookupRegistryKey`, which also accepts instance credentials, and `getCloudProvisioningBundle`, `acknowledgeCloudProvisioning` and `applyLedgerEvents`, which take `instanceCredential`).

#### Scenario: Inventory
- **WHEN** the inventory test compares the client's operation ids with the OpenAPI files filtered to the operations whose only security scheme is `userToken` (`lookupRegistryKey` also accepts `deviceAccessToken` and `instanceCredential`, so it is not a console operation)
- **THEN** the sets SHALL be equal (50), and 26 + 11 + 13 SHALL equal 50

#### Scenario: Base URLs and token scope
- **WHEN** requests are made through the interceptor
- **THEN** fiscal-config operations SHALL go to `fiscalConfigBaseUrl`, outbox operations to `outboxBaseUrl`, the bearer token SHALL be sent only to those two origins, and a request to any other origin SHALL not carry it

#### Scenario: Correlation id
- **WHEN** any call is made
- **THEN** it SHALL carry a fresh `X-Correlation-Id` UUID

### Requirement: Concurrency and idempotency
GET answers SHALL keep `ETag`, writes that the contract marks `If-Match` SHALL send it, a 412 SHALL open the "changed meanwhile" dialog and reload without losing the user's text, and a 428 SHALL never be shown to the user. Create operations marked idempotent SHALL send an `Idempotency-Key` that stays the same for a retry of one submit intent.

#### Scenario: If-Match sent
- **WHEN** `updateLegalEntity`, `bindStoreToLegalEntity`, `putAlertSettings`, `switchSigningEnvironment` and `putOutboxSettings` are called after a read
- **THEN** each SHALL carry `If-Match` equal to the last `ETag`

#### Scenario: Conflict
- **WHEN** the fake answers 412 with `details.currentVersion` 7
- **THEN** the dialog SHALL show the version, the form SHALL still hold the typed values and a reload SHALL fetch the new `ETag`

#### Scenario: Same key on retry
- **WHEN** a create fails with a network error and the user presses retry
- **THEN** the second request SHALL carry the same `Idempotency-Key`, and after a success or an edit the next submit SHALL carry a new one

#### Scenario: Double click
- **WHEN** the submit button is clicked twice within one frame
- **THEN** exactly one request SHALL be sent and the button SHALL be disabled until the answer

### Requirement: Errors are explained in two languages
`ApiError` SHALL be parsed from the envelope, a network failure SHALL be `NETWORK` and a body that is not an envelope `INVALID_RESPONSE`. Every code of `error-codes.v1.json` and the three item codes SHALL have a message in `es-CL` and in `en`. The error panel SHALL show the message, the correlation id with a copy action, and a retry action for `NETWORK`, 5xx, `SERVICE_UNAVAILABLE` and `AUTH_UNAVAILABLE`.

#### Scenario: Catalogue coverage
- **WHEN** the test reads the 60 codes of the catalogue and the item codes
- **THEN** `errors.<CODE>` SHALL exist in both catalogues for all 62 distinct codes (the 60 of the catalogue plus `NUMBER_CONFLICT` and `INVALID_ITEM`; `SCOPE_VIOLATION` is in both lists) and for `NETWORK` and `INVALID_RESPONSE`

#### Scenario: Validation mapping
- **WHEN** `VALIDATION_FAILED` carries violations at `/legalName` and `/address/city`
- **THEN** the matching form fields SHALL show the messages and be linked by `aria-describedby`

#### Scenario: Missing issuer data on bind (A-18)
- **WHEN** `bindStoreToLegalEntity` answers 422 `VALIDATION_FAILED` with `details.missing` `["comuna", "resolutionDate"]`
- **THEN** the client SHALL expose `missing` as a typed list of entity member names, and the binding dialog SHALL show one message per member and keep its inputs

#### Scenario: Suspended tenant
- **WHEN** any call answers `TENANT_SUSPENDED`
- **THEN** a page banner SHALL appear and every write action SHALL be disabled

#### Scenario: Unknown code
- **WHEN** the code is `SOMETHING_NEW` with status 409
- **THEN** the fallback message of the status class SHALL be shown with the correlation id

#### Scenario: Retry
- **WHEN** a list call fails with a network error and "Try again" is pressed
- **THEN** the call SHALL repeat and the list SHALL replace the error

### Requirement: Permissions hide and disable, the server decides
`permissions.ts` SHALL hold the 13 permissions and the three roles of E7b D2 (17 allowed cells of 39). Controls that need a missing permission SHALL be hidden, and a 403 `FORBIDDEN` SHALL be shown with the permission named in `details.permission`.

#### Scenario: Matrix
- **WHEN** the matrix test evaluates 3 roles x 13 permissions
- **THEN** exactly 17 SHALL be true and each operation's `x-permission` in the OpenAPI files SHALL be one of the 13 names

#### Scenario: Auditor
- **WHEN** a user with role `auditor` opens every area
- **THEN** no create, import, grant, revoke, annul, resolve, retry or switch control SHALL be rendered

### Requirement: The console never shows or keeps a secret
The console SHALL send `pkcs12Base64`, `passphrase` and `cafXmlBase64` only in the two import requests, SHALL clear them in `finally`, SHALL keep no secret in `localStorage`, `sessionStorage`, URL, logs, toasts or error text, and SHALL show a provisioning code only once.

#### Scenario: Storage scan
- **WHEN** a certificate and a CAF are imported and the browser storage, URL history and console log of the test are scanned
- **THEN** no passphrase, PKCS#12 or CAF text SHALL be found

#### Scenario: Field hygiene
- **WHEN** the import dialog is inspected
- **THEN** the passphrase input SHALL be `type="password"` with `autocomplete="new-password"` and SHALL be empty after success and after failure

#### Scenario: Size check before sending
- **WHEN** a file whose decoded size is 65,537 bytes is chosen
- **THEN** no request SHALL be sent and a message SHALL state the limit

#### Scenario: Code shown once
- **WHEN** a provisioning code is created, the modal closed, and the list opened
- **THEN** the code text SHALL not appear anywhere in the DOM or in component state
