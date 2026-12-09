# Design: MFL admin API contracts (E7b)

## Context

The Signing Module has five kinds of HTTP surface. One is frozen already: the terminal-facing fiscal port v1 under `/fiscal/v1/` (change E7). The other four are written here, as OpenAPI, before any lane builds them:

1. **Fiscal administration** (console to `fiscal-config`): legal entities, certificates (metadata only), CAF import, leases, ledger, alerts. Doc 3 sections 3.2, 7.4.
2. **Provisioning** (console and branch server to `fiscal-config`): one-time provisioning code, sealed delivery of the certificate and numbering authorizations, rotation, revocation, environment switch. Doc 3 section 7.10.
3. **Outbox and registry** (console and instances to `outbox`): status, retries, the SII_IN_DOUBT queue, sale-key pairs, central document fetch. Doc 3 sections 7.6.3, 7.7.
4. **Instance companion routes** (terminal and admin to an instance, under `/instance/v1/`): health, status, device registration by one-time code.

All are HTTP+JSON, tenant-scoped through K2 tokens, and have no server code in this change. The tables below are the normative text; the YAML files of "D1" are written from them in the build tasks and every table row is checked by an inventory test (D10).

## Goals / Non-Goals

**Goals**
- One surface per consumer with stable operation ids, so M13 can build a console and fakes from the files before the services exist.
- Answer the four gaps reported by the E7 writer.
- Make "no operation exports a key or certificate" a property that tests check on the files, not a sentence.
- Uniform, non-leaking answers for invalid codes and keys.

**Non-Goals**
- No handler, database table, Liquibase changeset, queue or cron. Table names in this document do not exist.
- No change to the fiscal port. `packages/fiscal-port/**` is not touched.
- No audit read API (OQ-AP-7), no export of ledger or outbox data (CSV, files), no bulk document download.
- No Mexico profile. Country-profile data (document type codes, validity rules, correction options) is read from the plug-in by the services; this contract carries them as strings and enums of the profile.

## Decisions

### D1. Files, version and layout

| File (in `CC_SUIT_MFL`) | Server (port) | Operations | Auth families |
|---|---|---|---|
| `services/fiscal-config/openapi/components.v1.yaml` | none | 0 | none (components only, `paths: {}`) |
| `services/fiscal-config/openapi/fiscal-config.v1.yaml` | fiscal-config (3400) | 26 | `userToken` |
| `services/fiscal-config/openapi/provisioning.v1.yaml` | fiscal-config (3400) | 21 (11 console, 10 instance- or service-facing) | `userToken`; `provisioningCode`; `deviceAccessToken`; `instanceCredential` (audience `mfl-fiscal-config`) |
| `services/outbox/openapi/outbox.v1.yaml` | outbox (3403) | 18 (13 console, 5 instance-facing) | `userToken`; `deviceAccessToken`; `instanceCredential` (audience `mfl-outbox`) |
| `services/local-instance/openapi/instance.v1.yaml` | local-instance (3401) | 7 | none; `userToken`; `deviceAccessToken` + `lanDeviceKey` |
| `services/cloud-instance/openapi/instance.v1.yaml` | cloud-instance (3402) | 2 | none; `deviceAccessToken` |
| `services/fiscal-config/openapi/error-codes.v1.json` | | | the 60-code catalogue (D9) |

74 operations in total (26 + 21 + 18 + 7 + 2). OpenAPI **3.1.0** (OQ-AP-2): its schema vocabulary is JSON Schema 2020-12, the dialect of the fiscal port schemas, so `SignedDocumentView` and the `submissionStatus` item are the same text in both contracts and a parity test can compare them byte for byte (D10). Validated with `@apidevtools/swagger-parser` 13 (checked on Node 22: a 3.1 document with `type: [string, 'null']` validates; the `apiKey` header scheme of `lanDeviceKey` is plain 3.x and needs no check of its own). Siblings use 3.0.3; nothing here is consumed by a 3.0-only tool. `info.version` is `1.0.0` for each file and follows semantic versioning: adding an optional response field, an optional request field, an operation, an error code or an enum value of a response is MINOR; anything else is MAJOR and a new path prefix `/v2`. `info.x-contract` is `pos-mfl-admin-api`.

Every file `$ref`s the shared schemas of `components.v1.yaml` of fiscal-config by relative path when it is in the same service folder. The two other services copy the shared schemas they need (D3 lists 14 shared schemas) and a parity test asserts deep equality with the canonical text. Paths: console and instance-facing routes of fiscal-config and outbox all start with `/v1/`; the instance companion routes start with `/instance/v1/`. Path parameters are UUIDs except `signingKey` (`^[A-Za-z0-9._:-]{16,128}$`, the port rule) and `terminalId` (UUID).

### D2. Conventions

**Content.** Requests and responses are `application/json; charset=utf-8`, UTF-8, request bodies at most 1,048,576 bytes unless the operation says otherwise (import and relay operations in D11). Timestamps are UTC text with exactly three fraction digits (`IsoDateTime`, port D3). Identifiers are lower-case UUIDs. Numbers of folios and counts are integers (`int64` for folios). No amount of money appears in these APIs.

**Requests are closed, responses are open.** Every request schema has `additionalProperties: false` (unknown field gives `VALIDATION_FAILED`, nothing is written). Every response schema allows unknown properties and a consumer ignores them. Unknown enum values in a response are tolerated by consumers (treated as the generic state).

**Tenant and scope come from the token.** The tenant is `tenant_id` of the verified K2 token and is never read from a body, query or path. A path `storeId` or `instanceId` is checked against the tenant partition and, for an instance-facing route, against the token (`sub` equals `instanceId`). Rows are tenant-partitioned with forced row-level security (M03, M04, M09 own the tables). A resource of another tenant answers `NOT_FOUND`, the same as an unknown id.

**Security schemes** (the names appear in every file that uses them):

| Scheme | Type | Meaning |
|---|---|---|
| `userToken` | `http bearer`, JWT | K2 tenant-user access token (`aud` `cc-suite`, `tenant_id`, `roles`), no `node_type` claim. A token that has `node_type` is refused (E1 D8, token confusion). Permission per operation in `x-permission` |
| `deviceAccessToken` | `http bearer`, JWT | K2 device access token (E1 D5): `node_type` `terminal` or `branch_server`, `store_id`, `generation`, `cnf.jkt`. Each operation states the accepted `node_type` in `x-node-types` and whether `sub` must equal a path id |
| `provisioningCode` | none (empty `security: []` with the code in the body; the operation carries `x-credential: provisioningCode` so tools can tell it from the other empty-security operations) | A one-time code is the credential of `claimProvisioning` |
| `lanDeviceKey` | `apiKey`, header `X-Device-Proof` | LAN proof of possession of the device key (E1 D13): compact JWS, `typ` `k2-device-lan-pop+jwt`, bound to the access token, method, path and body hash. Always used together with `deviceAccessToken`. The instance requires an `active` registration whose `keyThumbprint` equals the proof key (D7). TLS is server-only (E1 D13); there is no `mutualTLS` scheme |
| `instanceCredential` | `http bearer` | The M03 scoped service credential (S-1 amendment A-23). It carries **one audience per target**: `mfl-outbox` (cloud instance toward the outbox: `relayDocuments`, `publishRegistryEntries`, `lookupRegistryKey`, `getSubmissionStatuses`) and `mfl-fiscal-config` (A-16 and A-17: `getCloudProvisioningBundle`, `acknowledgeCloudProvisioning` with `instance_kind` `cloud`, and `applyLedgerEvents` with subject kind `outbox`, and `getLegalEntityIssuer` with subject kind `outbox` or `cloud`, A-24; four operations of `provisioning.v1.yaml`, all `x-audience: mfl-fiscal-config`). Verification by `cloud-kit` checks the audience and, where the operation says so, `instance_kind`; a credential of one audience is refused (`UNAUTHENTICATED`) on an operation of the other. The operation states `x-audience` (`mfl-outbox` or `mfl-fiscal-config`) and, where it applies, `x-instance-kind: cloud` or `x-subject-kind: outbox`. The token format stays fixed by M03 (OQ-AP-5); this contract needs only that it identifies the tenant, the audience and the subject. A local or standby instance uses `deviceAccessToken` with `node_type: branch_server` |

**Permissions** (working names, OQ-AP-1, in the same spirit as the master's `permissions.ts`; K2 publishes no tenant role list yet). 13 permissions: `fiscal.read`, `fiscal.config.write`, `fiscal.certificate.manage`, `fiscal.caf.import`, `fiscal.lease.manage`, `fiscal.ledger.annul`, `fiscal.environment.switch`, `fiscal.provisioning.manage`, `fiscal.outbox.read`, `fiscal.outbox.retry`, `fiscal.indoubt.resolve`, `fiscal.outbox.settings`, `fiscal.alert.manage`. Roles: `fiscal-admin` holds all 13; `tenant-owner` and `auditor` hold `fiscal.read` and `fiscal.outbox.read` only (a tenant administrator reads metadata and status, never changes fiscal state, and there is no operation that returns private fiscal material, doc 3 section 8.2). A role that can write also reads (as the master does): a write permission implies `fiscal.read`.

**Errors.** One envelope for every non-2xx answer of these APIs:

```json
{ "error": { "code": "CERTIFICATE_INVALID", "message": "The certificate file could not be read", "correlationId": "7c0f6a5e-5f3b-4a52-9d52-0a8f9a1b2c3d", "details": null } }
```

`code` is a string from the catalogue (D9) and is an open set for consumers (a consumer that meets an unknown code acts on the HTTP status class). `message` is at most 200 characters and holds no request content, no secret, no personal data, no stack. `details` is `null` or an object whose keys are those of the catalogue row. Header `X-Correlation-Id` is echoed or generated on every answer. This is the `{ "error": { "code", "message" } }` shape of E1 plus `correlationId` and `details`. The fiscal port keeps its own envelope (port D7); the two are different on purpose and are never mixed in one route.

Each operation lists its specific codes in `x-error-codes`. Codes implied by the operation's features are added by rule and listed too: every operation except `getLocalHealth`, `getCloudHealth` and `claimProvisioning`: `UNAUTHENTICATED`, `FORBIDDEN`, `INTERNAL_ERROR`; every operation with a `userToken`, `deviceAccessToken` or `instanceCredential`: `TENANT_SUSPENDED`, `TENANT_NOT_ACTIVE`; a body: `VALIDATION_FAILED`, `PAYLOAD_TOO_LARGE`; a path id: `NOT_FOUND`; `If-Match`: `PRECONDITION_FAILED`, `PRECONDITION_REQUIRED`; `Idempotency-Key`: `IDEMPOTENCY_KEY_REUSED`. The tables of D4 to D7 list only the specific codes.

**Pagination.** List operations take `limit` (integer 1 to 200, default 50) and `cursor` (opaque string up to 512 characters) and answer `{ "items": [...], "nextCursor": string | null }`. Order is fixed per operation (stated in the table) and stable under inserts. A cursor from another operation or tenant gives `VALIDATION_FAILED`.

**Concurrency.** A mutable resource has an integer `version` and the header `ETag: "<version>"` on every GET and write answer. `PATCH` and `PUT` and the state-changing `POST` listed as "If-Match" need the header; a missing header is 428 `PRECONDITION_REQUIRED`, a stale one 412 `PRECONDITION_FAILED` and nothing is written.

**Idempotency.** `POST` operations marked "Idem" take `Idempotency-Key` (UUID). The same key and the same body within 24 hours replay the first answer with `Idempotency-Replayed: true`; the same key with another body gives 409 `IDEMPOTENCY_KEY_REUSED`. An operation that is idempotent by its own meaning (`revoke*`, acknowledgements) does not take the header and answers the same on repeat.

**Caching and secrets.** Every answer carries `Cache-Control: no-store`, except the success answer of `getLegalEntityIssuer` (A-24, `private, max-age=0, must-revalidate`). Operations that return a one-time secret (`createProvisioningCode`, `issueRegistrationCode`, `claimProvisioning`) say so in the table. No request header, body field or query parameter that holds a secret is logged (M03 log rule, restated in tasks).

**Audit.** Every operation that changes state writes one audit event with actor (`sub`), operation id, resource id and outcome, and no secret. The audit read API is not part of this contract (OQ-AP-7).

**Uniform refusal.** An invalid, expired, used or unknown provisioning code, registration code, or a code of another store answers one status, one code and one message (`PROVISIONING_CODE_INVALID`, `REGISTRATION_CODE_INVALID`), as the PIN of the TENANT_ADMIN enrolment and the E1 exchange do. A key that is unknown or outside the caller's scope answers `NOT_FOUND`.

### D3. Shared schemas (`components.v1.yaml`)

`components.v1.yaml` holds 15 schemas: the 14 below, canonical there and copied (with a parity test) into `outbox.v1.yaml` and the two `instance.v1.yaml` files where used, and `Lease` (D4), which only the two fiscal-config files use and which is not copied:

| Schema | Definition |
|---|---|
| `Uuid` | string, `format: uuid`, pattern lower-case |
| `IsoDateTime` | string, pattern of port D3 |
| `Sha256Hex` | string, pattern `^[0-9a-f]{64}$` |
| `Jkt` | string, pattern `^[A-Za-z0-9_-]{43}$` (RFC 7638 thumbprint, E1 D3) |
| `SigningKey` | string, pattern `^[A-Za-z0-9._:-]{16,128}$` |
| `DocumentKind` | enum `receipt`, `invoice`, `credit_note` |
| `Environment` | enum `certification`, `production` (the port's `test` value belongs to the test signer and never appears in these APIs) |
| `SubmissionStatus` | enum `not_found`, `queued`, `held`, `sent`, `accepted`, `rejected`, `retrying`, `in_doubt`, `annulled` (port D4.7) |
| `SubmissionErrorCode` | enum `DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`, `DUPLICATE_SALE_KEY` (port D7.2 origin `submission`) |
| `Authority` | object `{ reference: string|null, state: string|null, text: string|null }` (port D4.7) |
| `LastError` | object `{ code: SubmissionErrorCode, message: string (max 200) }` |
| `ErrorEnvelope` | as in D2 |
| `PageParams` | `limit`, `cursor` parameters |
| `FolioRange` | object `{ first: int64 >= 1, last: int64 >= first }` |

Environment note: the bridge has no default for the environment (bridge rule, port D3). Nothing here defaults it either.

### D4. `fiscal-config.v1.yaml` (26 operations, console, `userToken`)

All routes need the permission in the table. Reads need `fiscal.read` or any write permission. Order of lists: by `createdAt` ascending unless stated.

| operationId | Method and path | Permission | Notes | Specific error codes |
|---|---|---|---|---|
| `listLegalEntities` | `GET /v1/legal-entities` | `fiscal.read` | filters `status`, `taxId` | |
| `createLegalEntity` | `POST /v1/legal-entities` | `fiscal.config.write` | Idem. 201. Accepts the optional issuer fields (A-18) | `LEGAL_ENTITY_TAX_ID_EXISTS`, `COUNTRY_PROFILE_UNSUPPORTED` |
| `getLegalEntity` | `GET /v1/legal-entities/{legalEntityId}` | `fiscal.read` | ETag | |
| `updateLegalEntity` | `PATCH /v1/legal-entities/{legalEntityId}` | `fiscal.config.write` | If-Match. `legalName`, `tradeName`, `address`, `status` and the optional issuer fields (A-18) | `LEGAL_ENTITY_INACTIVE` |
| `getStoreLegalEntity` | `GET /v1/stores/{storeId}/legal-entity` | `fiscal.read` | answers `legalEntityId: null`, `version: 0` when unbound | |
| `bindStoreToLegalEntity` | `PUT /v1/stores/{storeId}/legal-entity` | `fiscal.config.write` | If-Match. dated binding (doc 1 section on legal entity to store: exactly one active entity per store, change dated and audited). 422 `VALIDATION_FAILED` with `details.missing` when the entity lacks issuer data the profile requires (A-18, below) | `STORE_BINDING_CONFLICT`, `LEGAL_ENTITY_INACTIVE` |
| `listStoreLegalEntityHistory` | `GET /v1/stores/{storeId}/legal-entity/history` | `fiscal.read` | newest first | |
| `importCertificate` | `POST /v1/legal-entities/{legalEntityId}/certificates` | `fiscal.certificate.manage` | Idem. write-only secrets, 201 metadata. Limits D11 | `CERTIFICATE_INVALID`, `CERTIFICATE_EXPIRED`, `CERTIFICATE_ALREADY_IMPORTED`, `LEGAL_ENTITY_INACTIVE`, `RATE_LIMITED` |
| `listCertificates` | `GET /v1/legal-entities/{legalEntityId}/certificates` | `fiscal.read` | filters `state`, `environment` | |
| `getCertificate` | `GET /v1/certificates/{certificateId}` | `fiscal.read` | metadata only | |
| `retireCertificate` | `POST /v1/certificates/{certificateId}/retirement` | `fiscal.certificate.manage` | `pending` to `retired` only | `CERTIFICATE_STATE_CONFLICT` |
| `revokeCertificate` | `POST /v1/certificates/{certificateId}/revocation` | `fiscal.certificate.manage` | `active` or `retired` to `revoked`; queues revocation deliveries (D5) | `CERTIFICATE_STATE_CONFLICT` |
| `importCaf` | `POST /v1/legal-entities/{legalEntityId}/cafs` | `fiscal.caf.import` | Idem. write-only, 201 metadata | `CAF_INVALID`, `CAF_EXPIRED`, `CAF_ALREADY_IMPORTED`, `CAF_RANGE_OVERLAP`, `LEGAL_ENTITY_INACTIVE`, `RATE_LIMITED` |
| `listCafs` | `GET /v1/cafs` | `fiscal.read` | filters `legalEntityId`, `typeCode`, `state`, `environment` | |
| `getCaf` | `GET /v1/cafs/{cafId}` | `fiscal.read` | metadata and counts | |
| `listLeases` | `GET /v1/leases` | `fiscal.read` | filters `instanceId`, `typeCode`, `state`, `legalEntityId`; newest first | |
| `getLease` | `GET /v1/leases/{leaseId}` | `fiscal.read` | | |
| `grantLease` | `POST /v1/leases` | `fiscal.lease.manage` | Idem. 201. The service picks free numbers of a CAF unless `cafId` is given. The sealed delivery to the instance is created with it (D5) | `LEASE_CONFLICT`, `NO_NUMBERING_CAPACITY`, `INSTANCE_NOT_ACTIVE`, `CAF_EXPIRED` |
| `revokeLease` | `POST /v1/leases/{leaseId}/revocation` | `fiscal.lease.manage` | `active` to `revoked`; unused numbers become reportable on return | `LEASE_STATE_CONFLICT` |
| `getLedgerSummary` | `GET /v1/ledger/summary` | `fiscal.read` | counts per state for a CAF or a legal entity; includes `available` | |
| `listLedgerEntries` | `GET /v1/ledger/entries` | `fiscal.read` | numbers that left `available`; filters `cafId`, `typeCode`, `state`, `instanceId`, `numberFrom`, `numberTo`; ascending by number | |
| `annulNumbers` | `POST /v1/ledger/annulments` | `fiscal.ledger.annul` | Idem. 200 | `LEDGER_STATE_CONFLICT` |
| `listAlerts` | `GET /v1/alerts` | `fiscal.read` | filters `state`, `type`, `severity`, `instanceId`; newest first | |
| `acknowledgeAlert` | `POST /v1/alerts/{alertId}/acknowledgement` | `fiscal.alert.manage` | `open` to `acknowledged`, repeat answers the same | `ALERT_STATE_CONFLICT` |
| `getAlertSettings` | `GET /v1/alert-settings` | `fiscal.read` | ETag | |
| `putAlertSettings` | `PUT /v1/alert-settings` | `fiscal.alert.manage` | If-Match | |

Principal schemas (response objects are open, request objects closed):

`LegalEntity`: `legalEntityId`, `taxId` (1 to 20), `legalName` (1 to 200), `tradeName` (1 to 200 or null), `countryCode` (`^[A-Z]{2}$`, must be a profile known to the service, `CL` today), `address` (`{ street, city, region, postalCode }` with `street` and `city` 1 to 200, the others 1 to 100 or null; or null), `status` (`active`, `inactive`), `environment` (`Environment`, read-only here, changed only by `switchSigningEnvironment`), the six **issuer fields** of S-1 amendment A-18, `version`, `createdAt`, `updatedAt`. The tax id format check is a rule of the country profile (UNCONFIRMED against the SII; the contract states only the length bound).

Issuer fields (A-18), all optional in `CreateLegalEntityRequest` and `UpdateLegalEntityRequest` (closed) and always present in the `LegalEntity` response (null or empty when unset):

| Field | Rule | Meaning |
|---|---|---|
| `giro` | string 1 to 80, or null | line of business printed on the document |
| `acteco` | array of 0 to 4 strings, each `^[0-9]{6}$` (empty when unset) | economic activity codes |
| `comuna` | string 1 to 100, or null | issuer municipality |
| `branchCode` | string 1 to 9, or null | issuer branch code of the document |
| `resolutionNumber` | integer >= 0, or null | number of the authorization resolution |
| `resolutionDate` | `IsoDate` (`YYYY-MM-DD`), or null | date of that resolution |

The values are issuer data supplied by the fiscal administrator. Whether the SII requires each one is UNCONFIRMED; fallback: the members stay optional in the schema and `IssuerDirectory` (M02) refuses a missing one at signing time with the port error `VALIDATION_ERROR` (`details.field`). **Bind rule (Chile profile):** the profile requires `giro`, `comuna`, `resolutionNumber` and `resolutionDate` before a store can be bound to the entity. `bindStoreToLegalEntity` answers 422 `VALIDATION_FAILED` with `details.missing` (array of the missing member names, in the order `giro`, `comuna`, `resolutionNumber`, `resolutionDate`, and `details.violations` as for any 422); the catalogue code is the existing one, so the catalogue stays at 60. `IsoDate` here is an inline string with `format: date` and the pattern `^[0-9]{4}-[0-9]{2}-[0-9]{2}$` in the `LegalEntity` schemas; it is not one of the 15 shared schemas of D3, so the D3 counts do not change.

`StoreBinding`: `storeId`, `legalEntityId` (or null), `effectiveFrom` (`IsoDateTime`), `boundBy` (user id), `boundAt`, `reason` (1 to 200 or null), `version`. `bindStoreToLegalEntity` body `{ legalEntityId, effectiveFrom, reason }`; `effectiveFrom` must not be earlier than the current binding's (`STORE_BINDING_CONFLICT`). The service does not verify that the store exists (OQ-AP-8).

`Certificate` (metadata only): `certificateId`, `legalEntityId`, `label` (1 to 80), `subjectCommonName`, `issuerCommonName`, `serialNumber` (hex), `signatoryTaxId` (or null), `notBefore`, `notAfter`, `fingerprintSha256` (`Sha256Hex` of the DER certificate), `state` (`pending`, `active`, `retired`, `revoked`), `environment`, `daysToExpiry` (integer, negative when expired, computed at read time), `importedAt`, `importedBy`, `activatedAt`, `retiredAt`, `revokedAt`, `revokeReason` (`compromise_suspected`, `superseded`, `other`, or null), `version`. State change: `pending` after import; `active` through a completed rotation (`startCertificateRotation`, D5); `retired` by `retireCertificate` (pending only) or by a completed rotation (the old one); `revoked` by `revokeCertificate`. An `active` certificate cannot be retired alone (`CERTIFICATE_STATE_CONFLICT`, details `{ "reason": "would_leave_entity_without_certificate" }`).

`ImportCertificateRequest` (closed): `label`, `environment`, `pkcs12Base64` (decoded size at most 65,536 bytes), `passphrase` (1 to 256 characters). These two property names are on the lint allow list with direction `request` (D8). The answer is the `Certificate` with `state: "pending"` and nothing derived from the private key except nothing: no key size, no key fingerprint.

`Caf`: `cafId`, `legalEntityId`, `typeCode` (string 1 to 8, profile data), `series` (string 1 to 8 or null), `rangeFirst`, `rangeLast`, `authorizedAt` (or null), `expiresAt` (or null: the profile may have none; validity rules are UNCONFIRMED, doc 3 section 7.4), `environment`, `fingerprintSha256` (`Sha256Hex` of the file), `state` (`stored`, `partially_leased`, `fully_leased`, `exhausted`, `expired`, `closed`), `counts` (`{ total, leased, available, used, annulled, skipped, orphan }`, integers whose sum of `available`, `leased`... follow the ledger, see below), `importedAt`, `importedBy`, `version`. `ImportCafRequest` (closed): `environment`, `cafXmlBase64` (decoded size at most 65,536 bytes). The file holds the CAF private key; it is encrypted at rest on arrival (M04) and no schema returns it. Splitting one CAF among instances is the user's round 3 statement, UNCONFIRMED against the SII; the fallback "one CAF per instance" is a lease policy of `grantLease` (a lease takes a contiguous sub-range of one CAF; two instances never hold overlapping ranges).

`Lease` (shared with `provisioning.v1.yaml`, in `components.v1.yaml`): `leaseId`, `legalEntityId`, `instanceId`, `cafId`, `typeCode`, `series`, `first`, `last` (`FolioRange`), `issuedAt`, `expiresAt`, `state` (`active`, `expired`, `exhausted`, `returned`, `revoked`), `lastReportedNumber` (or null), `usedCount` (integer as last reported), `version`. It carries the six fields of the port `Lease` (`leaseId`, `kind` as `typeCode` mapping by the profile, `series`, `first`, `last`, `expiresAt`) plus administration fields; the field names `leaseId`, `series`, `first`, `last`, `expiresAt` are equal to those of the port. `GrantLeaseRequest` (closed): `instanceId`, `typeCode`, `series` (or null), `size` (1 to 100,000, placeholder, OQ-AP-6), `expiresAt`, optional `cafId`. Doc 3 section 7.4 sizing example (recomputed): 6 terminals x 500 documents x 3 days x 1.2 reserve = 10,800 numbers.

Ledger. `LedgerEntry`: `cafId`, `typeCode`, `series`, `number`, `state` (`assigned`, `submitted`, `accepted`, `rejected`, `skipped`, `orphan`, `annulled`), `instanceId`, `leaseId`, `signingKey` (or null), `documentId` (or null), `updatedAt`. The eighth state of doc 3 section 7.4, `available`, is not materialised per number: `LedgerSummary` reports it by range arithmetic: `{ cafId, typeCode, series, total, byState: { available, assigned, submitted, accepted, rejected, skipped, orphan, annulled }, available ranges (first 50 as FolioRange list), truncated: boolean }`, with `sum(byState)` equal to `total` (a test asserts it on the example). `AnnulNumbersRequest` (closed): `cafId`, `ranges` (1 to 100 `FolioRange`, at most 10,000 numbers in all), `reason` (`unused_at_expiry`, `gap`, `duplicate_sale_key`, `other`), `note` (1 to 200), `authorityReference` (1 to 64 or null), `linkedSigningKeys` (0 to 2). Allowed previous states: `skipped`, `orphan`, and `available` numbers that are in no active lease; any other gives `LEDGER_STATE_CONFLICT` with `details.conflicts` (at most 20 `{ number, state }`) and nothing is changed (all or nothing). Annulment with the tax authority is an external act (doc 3 section 7.4 state diagram: `Annulment_pending` to `Annulled`): this operation records it and does not perform it.

Alerts. `Alert`: `alertId`, `type` (10 values: `low_balance`, `authorization_expiring`, `unused_balance_at_expiry`, `gap_detected`, `orphan_detected`, `lease_expiring`, `duplicate_number_rejected`, `clock_anomaly` (the eight of doc 3 section 7.4), `certificate_expiring`, `outbox_oldest_unsent` (doc 3 section 7.7)), `severity` (`info`, `warning`, `critical`), `state` (`open`, `acknowledged`, `resolved`), `legalEntityId`, `instanceId`, `cafId` (each or null), `subject` (1 to 200), `details` (object), `openedAt`, `acknowledgedAt`, `acknowledgedBy`, `resolvedAt`. The service opens and resolves alerts; the console acknowledges only. `AlertSettings`: `lowBalance` `{ warnRemaining, criticalRemaining }` (integers or null, `criticalRemaining` not above `warnRemaining`), `authorizationExpiringLeadDays`, `leaseExpiringLeadHours`, `certificateExpiringLeadDays`, `outboxOldestUnsentMinutes` (each integer or null; null means the platform default of the country profile, not a number written here), `overrides` (0 to 200 of `{ instanceId, typeCode, warnRemaining, criticalRemaining }`), `version`. Doc 3 section 7.4: "all thresholds configurable".

### D5. `provisioning.v1.yaml` (21 operations)

Console operations (`userToken`):

| operationId | Method and path | Permission | Notes | Specific error codes |
|---|---|---|---|---|
| `createProvisioningCode` | `POST /v1/stores/{storeId}/provisioning-codes` | `fiscal.provisioning.manage` | Idem. 201. returns the code once | `STORE_NOT_BOUND`, `LEGAL_ENTITY_INACTIVE` |
| `listProvisioningCodes` | `GET /v1/stores/{storeId}/provisioning-codes` | `fiscal.read` | the code text is never returned | |
| `revokeProvisioningCode` | `POST /v1/provisioning-codes/{codeId}/revocation` | `fiscal.provisioning.manage` | `active` to `revoked`, repeat answers the same | `PROVISIONING_CODE_NOT_ACTIVE` |
| `listInstances` | `GET /v1/instances` | `fiscal.read` | filters `storeId`, `kind`, `state` | |
| `getInstance` | `GET /v1/instances/{instanceId}` | `fiscal.read` | ETag | |
| `revokeInstance` | `POST /v1/instances/{instanceId}/revocation` | `fiscal.provisioning.manage` | idempotent. Effects below | |
| `getSigningEnvironment` | `GET /v1/legal-entities/{legalEntityId}/environment` | `fiscal.read` | ETag | |
| `switchSigningEnvironment` | `PUT /v1/legal-entities/{legalEntityId}/environment` | `fiscal.environment.switch` | If-Match. dated, audited, named person | `PRODUCTION_BLOCKED`, `PRODUCTION_PREREQUISITE_MISSING`, `ENVIRONMENT_HAS_ACTIVE_LEASES` |
| `startCertificateRotation` | `POST /v1/legal-entities/{legalEntityId}/certificate-rotations` | `fiscal.certificate.manage` | Idem. 202 | `ROTATION_CONFLICT`, `CERTIFICATE_STATE_CONFLICT`, `CERTIFICATE_EXPIRED` |
| `listCertificateRotations` | `GET /v1/legal-entities/{legalEntityId}/certificate-rotations` | `fiscal.read` | newest first | |
| `getCertificateRotation` | `GET /v1/certificate-rotations/{rotationId}` | `fiscal.read` | | |

Instance- and service-facing operations (10: the branch server or standby, called `instance` here, the one cloud instance, and the outbox service):

| operationId | Method and path | Credential | Notes | Specific error codes |
|---|---|---|---|---|
| `claimProvisioning` | `POST /v1/claims` | `provisioningCode` (code in the body), `security: []` | 201, no-store. Rate limit | `PROVISIONING_CODE_INVALID`, `DEVICE_KEY_REJECTED`, `ENCRYPTION_KEY_REJECTED`, `CREDENTIAL_ISSUER_UNAVAILABLE`, `RATE_LIMITED` |
| `listInstanceDeliveries` | `GET /v1/instances/{instanceId}/deliveries` | `deviceAccessToken`, `node_type` `branch_server`, `sub` equals `instanceId` | filter `state` (default `pending`) | `SCOPE_VIOLATION`, `INSTANCE_REVOKED` |
| `getDeliveryContent` | `GET /v1/instances/{instanceId}/deliveries/{deliveryId}/content` | same | returns `SealedDelivery`, the only key-bearing response for a branch server (the cloud counterpart is `EnvelopeItem`, A-16) | `SCOPE_VIOLATION`, `INSTANCE_REVOKED`, `DELIVERY_ALREADY_ACKNOWLEDGED`, `DELIVERY_CANCELLED` |
| `acknowledgeDelivery` | `POST /v1/instances/{instanceId}/deliveries/{deliveryId}/acknowledgements` | same | idempotent, discards the ciphertext on `installed` | `SCOPE_VIOLATION`, `DELIVERY_FINGERPRINT_MISMATCH`, `DELIVERY_CANCELLED` |
| `requestLease` | `POST /v1/instances/{instanceId}/leases` | same | Idem. 201. replenishment (doc 3 section 7.4 "Replenishment") | `SCOPE_VIOLATION`, `INSTANCE_REVOKED`, `NO_NUMBERING_CAPACITY`, `LEASE_CONFLICT`, `CAF_EXPIRED` |
| `returnLease` | `POST /v1/instances/{instanceId}/leases/{leaseId}/returns` | same | idempotent. reports consumption and unused balance (doc 3 section 7.4 "Return") | `SCOPE_VIOLATION`, `LEASE_STATE_CONFLICT` |
| `getCloudProvisioningBundle` | `GET /v1/cloud-instances/{instanceId}/bundle` | `instanceCredential`, audience `mfl-fiscal-config`, `instance_kind` `cloud`, `sub` equals `instanceId` | A-16. answers `CloudProvisioningBundle`: envelope-encrypted items and the leases of the one `cloud` instance of the tenant. No key export (R1 to R5) | `SCOPE_VIOLATION`, `INSTANCE_REVOKED` |
| `acknowledgeCloudProvisioning` | `POST /v1/cloud-instances/{instanceId}/bundle/acknowledgements` | same | A-16. idempotent, no `Idempotency-Key`. 200 | `SCOPE_VIOLATION`, `INSTANCE_REVOKED`, `DELIVERY_FINGERPRINT_MISMATCH` |
| `applyLedgerEvents` | `POST /v1/ledger/events` | `instanceCredential`, audience `mfl-fiscal-config`, subject kind `outbox` | A-17. idempotent per `eventId`, no `Idempotency-Key`. 200 with per-event results | `SCOPE_VIOLATION` |
| `getLegalEntityIssuer` | `GET /v1/legal-entities/{legalEntityId}/issuer` | `deviceAccessToken` (`x-node-types` `branch_server`, only the legal entity bound to its store), or `instanceCredential`, audience `mfl-fiscal-config`, subject kind `outbox` or `cloud` | A-24. ETag. answers `IssuerData`. Read-only, no `Idempotency-Key`. Not a `userToken` operation: consoles read `getLegalEntity` | `SCOPE_VIOLATION`, `INSTANCE_REVOKED`, `NOT_FOUND` |

Cloud provisioning path (S-1 amendment A-16). The cloud instance is not claimed and receives no sealed delivery (its secrets are protected by envelope encryption under the managed key service, M07); it reads one bundle instead. Both operations use the `instanceCredential` of audience `mfl-fiscal-config` (A-23) and `instance_kind` `cloud`; a credential of another audience or of a non-cloud instance is refused (403 `SCOPE_VIOLATION` or 401 `UNAUTHENTICATED`), and the path `instanceId` must equal the credential `sub` and name the one `cloud` instance of the tenant.

- `CloudProvisioningBundle` (response of `getCloudProvisioningBundle`): `items` (0 to 50 `EnvelopeItem`), `leases` (0 to 200 `Lease`, the active leases of that instance), `asOf` (`IsoDateTime`, the time the bundle was cut; the acknowledgement names it).
- `EnvelopeItem`: `itemId` (`Uuid`), `legalEntityId` (`Uuid`, the legal entity the item belongs to; S-1 amendment A-24: the M04 additional authenticated data binding names it, and a cloud instance serves several legal entities of the tenant, so the consumer cannot infer it), `type` (`certificate`, `numbering_authorization`, `revocation`), `fingerprintSha256` (`Sha256Hex` of the DER certificate or of the authorization file, public), `certificateId`, `cafId`, `leaseId` (each a `Uuid` or null), `envelope` (or null for `type: revocation`): `{ alg: "AES-256-GCM", kmsKeyRef: string 1 to 512 (identifier of the managed key, never key material), encryptedDataKey: base64url (the data key wrapped by the KMS), iv: base64url, encryptedPayload: base64url }`. **Envelope-encrypted only**: the payload is KMS ciphertext, never plaintext; the data key is wrapped under the managed key and the contract has no property that can hold a plaintext key, certificate or CAF. The plaintext layout is defined by M12 and M07 and appears in no schema. A `revocation` item has `envelope: null` and carries the fingerprint to forget.
- `AcknowledgeCloudProvisioningRequest` (closed): `asOf` (the bundle's `asOf`), `outcome` (`installed`, `failed`), `installed` (array of 0 to 50 `{ type, fingerprintSha256 }`, required and non-empty for `installed`, each equal to an item of the bundle, otherwise 422 `DELIVERY_FINGERPRINT_MISMATCH`), `failureCode` (`kms_decrypt_failed`, `unsupported_item`, `other`, required for `failed`). Response 200 `CloudProvisioningAcknowledgement`: `instanceId`, `asOf`, `outcome`, `acknowledgedAt`, `rotation` (`{ rotationId, cloud: { state } }` or null: the open rotation whose `cloud.state` this acknowledgement moved to `updated` or `failed`). A repeat of the same `asOf` and `outcome` answers 200 with the same resource; the bundle stays readable until a newer one replaces it (reading it again is safe).
- A revoked cloud instance gets 403 `INSTANCE_REVOKED` on both operations.
- Accepted limitation (A-16, review of round 2): `requestLease` and `returnLease` are branch-server operations only (`deviceAccessToken`, `branch_server`). The cloud instance has no lease request route. Its low balance is published as `leaseNeeded` (M07) and a console `grantLease` reaches it with the next bundle poll. No operation is added.

Issuer read (S-1 amendment A-24). `getLegalEntity` is `userToken` only, so before A-24 no instance and no service could read the issuer data of A-18 that `IssuerDirectory` (M02), the local instance (M05, M06), the cloud instance (M07) and the outbox (M09) need to build and to submit a document. `getLegalEntityIssuer` closes that gap. Credentials: (1) `deviceAccessToken` with node type `branch_server` (`x-node-types: [branch_server]`): the legal entity in the path SHALL be the one bound to the store of the caller's instance at the time of the call; any other legal entity of the same tenant answers 403 `SCOPE_VIOLATION` (a `terminal` node type is refused with the same code); (2) `instanceCredential` of audience `mfl-fiscal-config` with subject kind `outbox` or `cloud` (`x-subject-kind: [outbox, cloud]`): any legal entity of the tenant; another subject kind or audience is 403 `SCOPE_VIOLATION`. A revoked instance gets 403 `INSTANCE_REVOKED`; a legal entity that does not exist in the tenant answers 404 `NOT_FOUND`, and a legal entity of another tenant answers 403 `SCOPE_VIOLATION` without naming the owner (same rule as the other scoped reads). All three codes already exist, so the catalogue stays at 60.

`IssuerData` (200 response, open): `legalEntityId`, `taxId`, `legalName`, `tradeName`, `address`, `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, `environment`, `version`. The members `taxId`, `legalName`, `tradeName`, `address`, `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, `environment` and `version` carry **the same schema text as the `LegalEntity` members of the same name** (D4): the same bounds, patterns, nullability and `IsoDate` text, so a parity test can compare them property by property. `IssuerData` has no `status`, `countryCode`, `createdAt`, `updatedAt` and no member that the issuing needs not. `version` increases whenever any other member of the answer changes, including `environment` (a switch of the signing environment changes the answer and therefore the ETag). Header `ETag: "<version>"`, `Cache-Control: private, max-age=0, must-revalidate`; the contract has no conditional request, so a consumer caches the answer for its own TTL, re-reads after the TTL and treats an unchanged `ETag` as an unchanged answer. Unset members are `null` (and `acteco` empty) exactly as in `LegalEntity`; the operation answers them as they are and does not apply the Chile-profile check, which stays with `IssuerDirectory` (the port error `VALIDATION_ERROR` with `details.field`, A-18 fallback). The answer contains no key, certificate or CAF material and is outside rules R1 to R5. Example: `getLegalEntityIssuer.success`, with a placeholder tax id.

Ledger feed (S-1 amendment A-17). `applyLedgerEvents` lets the outbox (M09 producer) tell fiscal-config (M04 consumer) what happened to numbers. Credential: `instanceCredential` of audience `mfl-fiscal-config` with subject kind `outbox`; any other subject kind is 403 `SCOPE_VIOLATION`. Request (closed): `events` (1 to 200 of `LedgerEvent`): `eventId` (`Uuid`), `type` (`NumberAssigned`, `SubmissionChanged`, `OrphanDetected`, `NumberSkipped`, `AlertRaised`), `legalEntityId` (`Uuid`), `typeCode` (1 to 8), `series` (1 to 8 or null), `number` (int64 >= 1; for `AlertRaised` the number the alert concerns, or 1 when the alert has none), `environment` (`Environment`; **required** for `NumberAssigned`, `SubmissionChanged`, `OrphanDetected` and `NumberSkipped`, optional for `AlertRaised` where the alert has no environment; S-1 amendment A-24: the ledger of M04 is partitioned by environment and an event without it cannot be placed; a missing `environment` on one of the four is a schema violation, 422 `VALIDATION_FAILED`), `at` (`IsoDateTime`), `data` (object of at most 4,096 bytes serialized; holds only the facts of the event, for example `status` and `trackId` for `SubmissionChanged`, never a document, key or certificate). `AlertRaised` carries **any alert type of the catalogue of D4** in `data.alertType` (A-24; the outbox alert types `outbox_oldest_unsent` and `duplicate_number_rejected` and the instance alert type `clock_anomaly` are the ones producers send today, and `data.alertType` is any of the ten values of `Alert.type`); fiscal-config opens the alert of D4 from it. Response 200 `LedgerEventResults`: `results` (same order) of `{ eventId, outcome: "applied"|"duplicate"|"rejected", code }` with `code` null unless `rejected`, from the item codes `INVALID_ITEM` (unknown legal entity, a number outside every lease and ledger of the entity, or a transition the ledger does not allow) and `SCOPE_VIOLATION` (a legal entity of another tenant); both are item codes already in `itemCodes`, so the catalogue stays at 60. **Idempotent per `eventId`**: a repeat of an applied `eventId` answers `duplicate` and changes nothing; the same `eventId` with a different body answers `rejected` with `INVALID_ITEM`. At-least-once delivery by the outbox is therefore safe. Events are applied in request order and one rejected event does not stop the others.

Codes. The provisioning code has 16 characters from the 31-character alphabet `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (letters without I, L, O; digits 2 to 9), written in four groups of four with hyphens. Entropy: 16 x log2(31) = 16 x 4.954 = 79.3 bits. Only its SHA-256 and a lookup tag are stored. Default life 3,600 seconds (range 300 to 86,400). After 5 failed claim attempts the code state becomes `locked` and every later attempt answers `PROVISIONING_CODE_INVALID`. Doc 3 section 7.10: "one-time code with expiry".

`claimProvisioning` request (closed): `code`, `deviceKey` (JWK `{ kty: "EC", crv: "P-256", x, y }`, exactly those members, E1 D3), `encryptionKey` (JWK, either `{ kty: "EC", crv: "P-256", x, y }` for `ECDH-ES+A256KW` or `{ kty: "RSA", n, e }` with a 3,072-bit modulus or more for `RSA-OAEP-256`; any private member, in particular `d`, is refused), `softwareVersion` (1 to 32), `attestation` (`{ format: "tpm2"|"software", statement: base64url up to 16,384 characters }` or null). The two keys are different on purpose: a signing key is not reused for key agreement. Hardware attestation is stored and **not verified** in Phase 2 (`attestationVerified: false` is returned; the TPM substitute is the PoC default of `architecture.md`, UNCONFIRMED). Order of checks: shape (422), code (401 uniform), keys (422), then in one transaction: bind the instance to store and legal entity, call the issuer `POST /k2/v1/device-credentials` as caller `mfl-fiscal-config` with `node_type: branch_server`, `node_id` the new `instanceId` and the `deviceKey` (E1 D4; a failure gives 503 `CREDENTIAL_ISSUER_UNAVAILABLE` and the code stays `active`), mark the code `used`, create the deliveries. Response 201 `Claim`: `instanceId` (= K2 `sub` and K9 `nodeId`), `tenantId`, `storeId`, `legalEntityId`, `instanceKind` (`local`, `standby`), `environment`, `credential` (`{ credential: string, generation, cnf: { jkt }, expiresAt }`, shown once, no-store), `deliveries` (array of `DeliverySummary`), `attestationVerified`, `leaseRequired: true`. The credential is the E1 long-lived device credential: it is not a certificate and not a signing key; it only lets the instance obtain device access tokens.

`Delivery` / `DeliverySummary`: `deliveryId`, `instanceId`, `kind` (`certificate_install`, `certificate_rotation`, `certificate_revocation`, `numbering_authorization`), `state` (`pending`, `acknowledged`, `cancelled`, `expired`, `failed`), `createdAt`, `expiresAt`, `items` (array of `{ type: "certificate"|"numbering_authorization"|"revocation", fingerprintSha256, certificateId, cafId, leaseId }`, ids or null), `contentAvailable`. A `certificate_revocation` delivery contains no key: only the fingerprint to forget. The cloud instance receives no delivery (it uses envelope encryption by the managed key service, M07, and reads `getCloudProvisioningBundle`, A-16); `instanceKind` of a claim is therefore `local` or `standby`.

`SealedDelivery`: `deliveryId`, `alg` (`ECDH-ES+A256KW` or `RSA-OAEP-256`), `enc` (`A256GCM`), `kid` (the `Jkt` of the registered `encryptionKey`), `ciphertext` (JWE compact serialization, RFC 7516, the protected header carries `kid` and a `cc-delivery` member equal to `deliveryId` so the content is bound to one delivery), `manifestSha256` (`Sha256Hex` of the canonical list of `items`). The plaintext (certificate and private key as PKCS#12-equivalent material, or the numbering authorization with its private key) is defined by M12 and never appears in a schema. Content can be read until acknowledgement and for at most the delivery's `expiresAt` (default 72 hours). **Only** the instance whose token `sub` equals the delivery's `instanceId` can read it, and only its registered private key can decrypt it.

`AcknowledgeDeliveryRequest` (closed): `outcome` (`installed`, `failed`), `installed` (array of `{ type, fingerprintSha256 }`, required for `installed`, each equal to a manifest item, otherwise `DELIVERY_FINGERPRINT_MISMATCH`), `failureCode` (`custody_locked`, `decrypt_failed`, `unsupported_item`, `other`, for `failed`). The fingerprints are public metadata (SHA-256 of the DER certificate or of the authorization file).

`requestLease` request (closed): `typeCode`, `series` (or null), `desiredSize` (1 to 100,000 or null for the tenant default), `consumption` (`{ leaseId, lastNumberUsed (or null), usedCount }` or null: the report that rides with the replenishment request). Response 201: `{ lease: Lease, delivery: DeliverySummary }`; the delivery's `kind` is `numbering_authorization` and its sealed content is the sub-range authorization. `returnLease` request (closed): `lastNumberUsed` (or null), `usedCount`, `skippedNumbers` (0 to 1,000 integers inside the lease), `reason` (`expired`, `decommissioned`, `replaced`). Response 200: `{ lease, unusedRange: FolioRange | null, annulmentPending: boolean }`. Doc 3 section 7.4: "Return: at expiry or decommission the unused balance is reported; the fiscal configuration service decides what to annul".

`revokeInstance` request (closed): `reason` (`decommissioned`, `suspected_compromise`, `replaced`), `note` (0 to 200). Effects, all in the answer's audit and in the service's work (not return fields): the K2 credential is revoked through the issuer (E1 `POST /k2/v1/device-credentials/revoke`, generation of the instance), pending deliveries become `cancelled`, active leases become `revoked`, an alert of type `lease_expiring` is not used; for `suspected_compromise` an alert with severity `critical` and `subject` naming the instance is opened and the fiscal administrator is told that revoking the certificate with the issuer is a separate act (doc 3 section 7.10, last paragraph). The instance stops signing at its lease expiry (instances cannot be reached offline; E1 revocation bound R-6 applies to access tokens).

`switchSigningEnvironment` request (closed): `environment`, `reason` (10 to 200), `acknowledgeLegalEffect` (boolean, must be `true` when switching to `production`). Answer: `SigningEnvironment { legalEntityId, environment, previous, changedAt, changedBy, reason, version }`. Switching to `production` needs: the platform flag `PRODUCTION_ISSUANCE_ENABLED` on (otherwise 409 `PRODUCTION_BLOCKED`, details `{ "reason": "gate_not_open" }`; the flag stays off until Phase 2G evidence, `architecture.md` "Gates", OQ-AP-9); an `active` certificate and at least one non-exhausted CAF whose `environment` is `production` (otherwise 409 `PRODUCTION_PREREQUISITE_MISSING`, details `{ "missing": ["certificate"|"caf"] }`); no `active` lease of the other environment (409 `ENVIRONMENT_HAS_ACTIVE_LEASES`, details `{ "leaseIds": [...] }`, at most 20). Switching back to `certification` has the last rule only. A document issued in certification is never marked production (`architecture.md` risk 4; the environment is a field of every signing call, port D3).

`StartCertificateRotationRequest` (closed): `fromCertificateId` (or null for the first activation), `toCertificateId` (a `pending` certificate of the same legal entity and environment), `effectiveFrom` (`IsoDateTime`, not in the past). `CertificateRotation`: `rotationId`, `legalEntityId`, `fromCertificateId`, `toCertificateId`, `effectiveFrom`, `state` (`scheduled`, `in_progress`, `completed`, `failed`), `createdAt`, `createdBy`, `deliveries` (array of `{ instanceId, deliveryId, state }`), `cloud` (`{ state: "pending"|"updated"|"failed" }`), `counts` (`{ total, acknowledged, failed }`), `version`. A rotation completes when every active `local` and `standby` instance of the entity acknowledged and the cloud state is `updated`; only then the new certificate becomes `active` and the old `retired`. Instances keep both until `effectiveFrom`. One open rotation per legal entity (`ROTATION_CONFLICT`).

### D6. `outbox.v1.yaml` (18 operations)

Console operations (`userToken`):

| operationId | Method and path | Permission | Notes | Specific error codes |
|---|---|---|---|---|
| `listOutboxDocuments` | `GET /v1/outbox/documents` | `fiscal.outbox.read` | filters `status`, `legalEntityId`, `typeCode`, `instanceId`, `signingKey`, `issuedFrom`, `issuedTo`; newest first | |
| `getOutboxDocument` | `GET /v1/outbox/documents/{documentId}` | `fiscal.outbox.read` | includes `attemptHistory` (last 50) | |
| `getOutboxSummary` | `GET /v1/outbox/summary` | `fiscal.outbox.read` | filter `legalEntityId` | |
| `retryOutboxDocument` | `POST /v1/outbox/documents/{documentId}/retries` | `fiscal.outbox.retry` | 202. only `queued` and `retrying` | `DOCUMENT_STATE_CONFLICT`, `IN_DOUBT_NO_BLIND_RESEND`, `REJECTION_NOT_RETRYABLE` |
| `listInDoubtItems` | `GET /v1/outbox/in-doubt` | `fiscal.outbox.read` | filter `status`; oldest first | |
| `getInDoubtItem` | `GET /v1/outbox/in-doubt/{itemId}` | `fiscal.outbox.read` | | |
| `checkInDoubtStatus` | `POST /v1/outbox/in-doubt/{itemId}/status-checks` | `fiscal.indoubt.resolve` | asks the bridge `getEnvelopeStatus` by track id; never resends | `NO_TRACK_ID`, `IN_DOUBT_ALREADY_RESOLVED`, `AUTHORITY_UNAVAILABLE`, `RATE_LIMITED` |
| `resolveInDoubt` | `POST /v1/outbox/in-doubt/{itemId}/resolutions` | `fiscal.indoubt.resolve` | Idem | `IN_DOUBT_ALREADY_RESOLVED` |
| `listSaleKeyPairs` | `GET /v1/registry/pairs` | `fiscal.outbox.read` | filter `state`; oldest first | |
| `getSaleKeyPair` | `GET /v1/registry/pairs/{pairId}` | `fiscal.outbox.read` | both documents and the options of the profile | |
| `resolveSaleKeyPair` | `POST /v1/registry/pairs/{pairId}/resolutions` | `fiscal.indoubt.resolve` | Idem | `PAIR_ALREADY_RESOLVED`, `OPTION_NOT_OFFERED`, `DOCUMENT_ALREADY_SUBMITTED` |
| `getOutboxSettings` | `GET /v1/outbox/settings` | `fiscal.outbox.read` | ETag | |
| `putOutboxSettings` | `PUT /v1/outbox/settings` | `fiscal.outbox.settings` | If-Match | |

Instance-facing and terminal-facing operations:

| operationId | Method and path | Credential | Notes | Specific error codes |
|---|---|---|---|---|
| `relayDocuments` | `POST /v1/relay/documents` | `deviceAccessToken` (`branch_server`) or `instanceCredential` (audience `mfl-outbox`, A-23) | 200 with per-item acks and `settings` (A-19), at-least-once, idempotent. Limits D11 | `SCOPE_VIOLATION`, `INSTANCE_REVOKED`, `RATE_LIMITED` |
| `publishRegistryEntries` | `POST /v1/registry/entries` | same | 200 with per-entry outcome and `settings` (A-19) | `SCOPE_VIOLATION`, `INSTANCE_REVOKED` |
| `lookupRegistryKey` | `GET /v1/registry/keys/{signingKey}` | same, or `userToken` with `fiscal.outbox.read` | 404 uniform when unknown or out of scope | `SCOPE_VIOLATION` |
| `getSubmissionStatuses` | `POST /v1/submission-statuses` | same as `relayDocuments` | reads; the item is the port's `submissionStatus` result | `SCOPE_VIOLATION` |
| `fetchDocumentBySigningKey` | `GET /v1/documents/by-key/{signingKey}` | `deviceAccessToken` (`terminal` or `branch_server`) | `x-terminal-facing`. the central half of doc 3 section 7.6.3 layer 3 | `NOT_FOUND`, `RATE_LIMITED` |

Schemas.

`OutboxDocument`: `documentId`, `signingKey`, `legalEntityId`, `instanceId`, `storeId`, `terminalId`, `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `status` (`SubmissionStatus` without `not_found`: the 8 values), `attempts`, `nextAttemptAt` (or null), `holdUntil` (or null), `correlationId` (stable per document, the same on every retry, doc 3 section 7.7; value rule is the plug-in's `DocumentSubmitter.correlationId`), `lastError` (`LastError` or null), `authority` (`Authority` or null), `receivedAt`, `updatedAt`. It carries no document bytes. `attemptHistory` items: `{ attemptedAt, outcome (accepted, rejected, failed, in_doubt), errorCode (or null), httpStatus (or null) }`.

`OutboxSummary`: `counts` (the 8 statuses), `oldestUnsentAgeSeconds` (integer or null; the metric of doc 3 section 7.7), `openInDoubt`, `openPairs`, `asOf`.

`RetryOutboxDocumentRequest`: none. Rules: allowed from `queued` and `retrying`; an `in_doubt` document answers 409 `IN_DOUBT_NO_BLIND_RESEND` (the bridge refuses to find out by sending again, bridge `SII_IN_DOUBT`); a `rejected` document answers 409 `REJECTION_NOT_RETRYABLE` (a definitive rejection is never retried, bridge spec lines 78 to 80 as cited in doc 3 section 7.7; the way forward is the correction policy); any other state answers `DOCUMENT_STATE_CONFLICT` with `details.status` and, for `held`, `details.holdUntil`. Answer 202 `{ documentId, status, nextAttemptAt }`.

`InDoubtItem`: `itemId`, `documentId`, `signingKey`, `correlationId`, `trackId` (string or null), `detectedAt`, `status` (`open`, `resolved`), `lastCheckedAt` (or null), `lastCheck` (`{ outcome: "accepted"|"rejected"|"still_unknown"|"unavailable", at, authority }` or null), `resolution` (or null: `{ decision: "accepted"|"rejected", authorityReference, note, resolvedBy, resolvedAt }`). The queue holds documents whose status is `in_doubt` with code `SII_IN_DOUBT`. `checkInDoubtStatus` performs one status query by `trackId` through the bridge operation `getEnvelopeStatus` and updates `lastCheck`; when the answer is `accepted` or `rejected` the document status follows and the item is resolved with `resolvedBy` the system; `still_unknown` changes nothing. `ResolveInDoubtRequest` (closed): `decision` (`accepted`, `rejected`), `authorityReference` (1 to 64, required for `accepted`), `note` (10 to 200). A manual decision is the administrator's responsibility after checking the authority outside the system (doc 3 section 7.7: "a manual decision"); it is audited with the actor.

`SaleKeyPair`: `pairId`, `signingKey`, `state` (`open`, `follow_up_pending`, `resolved`), `detectedAt`, `documents` (exactly 2 `PairDocument`: `documentId`, `instanceId`, `instanceKind`, `typeCode`, `series`, `number`, `issuedAt`, `status` (`SubmissionStatus`), `submitted` (boolean), `deliveredToCustomer` (boolean or null when unknown)), `options` (array of `{ optionId, kind: "withdraw_unsubmitted"|"reverse_by_credit_note"|"cancel_with_reason", approval: "fiscal_administrator"|"supervisor" }`, from the plug-in `CorrectionPolicy.options`; for Chile the data are AN-1 and AN-2, legal form UNCONFIRMED, `architecture.md` OQ-5 and OQ-17), `proposedOptionId` (or null), `resolution` (or null). Documents of a pair are held in the outbox (hold window, doc 3 section 7.6.3 layer 5) and not sent while the pair is open. `ResolveSaleKeyPairRequest` (closed): `optionId`, `keepDocumentId` (one of the two), `note` (10 to 200). Rules: `optionId` must be in `options` (`OPTION_NOT_OFFERED`); a `withdraw_unsubmitted` option on a document that is `submitted` is 409 `DOCUMENT_ALREADY_SUBMITTED` (details `{ "documentId", "proposedOptionId" }`, the way forward is the credit-note option). Effect of `withdraw_unsubmitted`: the other document becomes `annulled` before envelope signing and its number is marked `annulled` in the ledger with a link to both documents; pair `resolved`. Effect of `reverse_by_credit_note`: pair state `follow_up_pending` and the answer carries `followUp: { type: "credit_note_required", documentId }`; the credit note itself is issued through the normal signing path by M10 (its mechanism is not part of this contract) and the pair becomes `resolved` when it is accepted.

`RegistryRecord`: `signingKey`, `instanceId`, `instanceKind` (`local`, `standby`, `cloud`), `kind`, `typeCode`, `series`, `number`, `registeredAt`, `pairOpen` (boolean). The record is the **active** document of the key: the first one published until a pair is resolved, then the kept one (so after `KEY_SIGNED_ELSEWHERE` a terminal always fetches the document that will survive).

`InstanceRegistrySettings` (S-1 amendment A-19, the new `settings` member of the 200 answers of `relayDocuments` and `publishRegistryEntries`, required in the response): `{ failClosedOnInDoubt: boolean, holdWindowSeconds: integer 0 to 172,800 | null, version: integer >= 1 }`. It is the instance's view of `OutboxSettings` (same names, same bounds, same meaning of null; `version` is the `OutboxSettings.version`). The instance caches the last value it received and applies it; until its first answer it uses its per-instance operator value (M10 fallback). There is no new operation: the settings travel on answers the instance already calls. It is not in the console schema `OutboxSettings` (which also has `retry`).

`RegistryEntryBatch` (`publishRegistryEntries` request, closed): `entries` (1 to 200 of `{ signingKey, kind, series, number, signedAt, terminalId }`); `instanceId` comes from the credential, not the body. Response: `results` (same order) of `{ signingKey, outcome: "recorded"|"duplicate"|"pair_detected", pairId }` and `settings` (`InstanceRegistrySettings`, A-19). Same key, same instance, same number is `duplicate`; same key and another instance or number is `pair_detected` and opens a pair (doc 3 section 7.6.3 layer 5). It never answers an error for a second publisher: an error would make the instance retry forever.

`RelayBatch` (`relayDocuments` request, closed): `items` (1 to 100 of `RelayItem`): `outboxId`, `signingKey`, `payloadHash`, `legalEntityId`, `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `terminalId`, `documentHash`, `signedBase64`. These are the fields of the E6 type `RelayItem` (names `legalEntityRef` and `terminalRef` there). Response `acks` (same order) and `settings` (`InstanceRegistrySettings`, A-19): `{ outboxId, outcome: "stored"|"duplicate"|"rejected", code, documentId }` with `code` null unless `rejected`, from `NUMBER_CONFLICT` (same legal entity, type and number with another `documentHash`; also opens a `duplicate_number_rejected` alert), `INVALID_ITEM`, `SCOPE_VIOLATION` (these three are item codes, not HTTP errors, and are not in the error catalogue; the catalogue test excludes them by name, D9). Idempotent on (legal entity, type, series, number) with an equal `documentHash` (doc 3 section 7.7: "idempotent on legal entity, document type and number").

`SubmissionStatusRequest` (`getSubmissionStatuses`, closed): `signingKeys` (1 to 100). Response `results` in order: `{ signingKey, status, kind, series, number, updatedAt, attempts, authority, lastError }`, equal to the port's D4.7 item (`not_found` has null fields and `attempts` 0). A key of another tenant or store is `not_found`.

`FetchedDocument` (`fetchDocumentBySigningKey`): `{ signingKey, payloadHash, instance: { id, kind }, registryState: "active"|"pair_open", document: SignedDocumentView, status: SubmissionStatus, fetchedAt }` where `SignedDocumentView` is the port's D4.3 object (`kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `currency`, `totals`, `documentHash`, `signed`, `representation`), identical text. It returns the legal document of a sale (the same content as a `sign` response), never a key or certificate. Scope: a `terminal` token may fetch a key whose `terminalId` equals its `sub`; a `branch_server` token may fetch any key of its store. Any other case is 404 `NOT_FOUND`. The terminal compares `payloadHash` with its own journal before it prints. A document in an open pair is returned with `registryState: "pair_open"` so the terminal can warn the supervisor; the client rule is P25's.

`OutboxSettings`: `holdWindowSeconds` (integer 0 to 172,800 or null for the profile default `DocumentSubmitter.holdWindowSeconds`, OQ-AP-6), `failClosedOnInDoubt` (boolean, default false: M-4 is a tenant option, availability is the default, doc 3 section 7.6.3 layer 4), `retry` (`{ initialDelaySeconds (1 to 3,600), backoffMultiplierPercent (100 to 1,000), maxDelaySeconds (1 to 86,400), maxAttempts (1 to 1,000) }`, each integer or null for the profile default `DocumentSubmitter.retry`), `version`. The port reads only the effect (`REGISTRY_UNREACHABLE`); the setting lives here.

### D7. `instance.v1.yaml` (local 7 operations, cloud 2), under `/instance/v1/`

| operationId | Method and path | Credential | Files | Notes | Specific error codes |
|---|---|---|---|---|---|
| `getLocalHealth` | `GET /instance/v1/health` | none (`security: []`) | local | `x-terminal-facing`. 200 for `ok` and `degraded`, 503 for `unavailable`, same body | `SERVICE_UNAVAILABLE`, `RATE_LIMITED` |
| `getLocalStatus` | `GET /instance/v1/status` | `deviceAccessToken` + `lanDeviceKey` | local | `x-terminal-facing` | `SCOPE_VIOLATION`, `DEVICE_REVOKED`, `AUTH_UNAVAILABLE` |
| `getCloudHealth` | `GET /instance/v1/health` | none (`security: []`) | cloud | `x-terminal-facing`. same body and statuses | `SERVICE_UNAVAILABLE`, `RATE_LIMITED` |
| `getCloudStatus` | `GET /instance/v1/status` | `deviceAccessToken` | cloud | `x-terminal-facing` | `SCOPE_VIOLATION`, `AUTH_UNAVAILABLE` |
| `issueRegistrationCode` | `POST /instance/v1/registration-codes` | `userToken`, `fiscal.provisioning.manage` | local | 201, no-store, the code once | `AUTH_UNAVAILABLE`, `SCOPE_VIOLATION` |
| `registerDevice` | `POST /instance/v1/devices/registrations` | `deviceAccessToken` (`terminal`) + `lanDeviceKey` (proof signed with the key being registered) plus the code | local | `x-terminal-facing`. 201 | `REGISTRATION_CODE_INVALID`, `DEVICE_KEY_MISMATCH`, `DEVICE_KEY_REJECTED`, `SCOPE_VIOLATION`, `AUTH_UNAVAILABLE`, `RATE_LIMITED` |
| `renewDeviceRegistration` | `POST /instance/v1/devices/{terminalId}/renewals` | `deviceAccessToken` + `lanDeviceKey` | local | `x-terminal-facing`. 200 | `DEVICE_REVOKED`, `SCOPE_VIOLATION` |
| `revokeDeviceRegistration` | `POST /instance/v1/devices/{terminalId}/revocation` | `userToken`, `fiscal.provisioning.manage` | local | idempotent, 200 | `AUTH_UNAVAILABLE` |
| `listDeviceRegistrations` | `GET /instance/v1/devices` | `userToken`, `fiscal.read` | local | | `AUTH_UNAVAILABLE` |

`HealthResponse` (both files, canonical in the local file, parity test): `status` (`ok`, `degraded`, `unavailable`), `instance` (`{ kind: "local"|"standby"|"cloud", portVersion: semver text }`), `supportedApiVersions` (array of strings, port `apiVersion` values, today `["1"]`), `softwareVersion` (1 to 32), `time` (`IsoDateTime`, instance clock). Public and unauthenticated, so it holds no identifier, no tenant, no store, no count and no lease data. `ok` means the instance can sign; `degraded` means it answers reads but cannot sign (no lease, expired lease, custody locked, revoked); `unavailable` is a failed dependency (database). The terminal uses it for failover decisions (P25) and, with `supportedApiVersions`, for the "update required" display (the client has no `apiVersion` in common). It is not the container `/healthz` of E6, which is liveness only (OQ-E6-11).

`InstanceStatus` (credentialed): `instance` (`{ id, kind, portVersion }`), `softwareVersion`, `supportedApiVersions`, `capabilities` (array of capability tags of the port, for example `registry-check`), `signing` (`{ ready: boolean, blockers: [...] }` with blockers from `lease_expired`, `lease_exhausted`, `no_lease`, `custody_locked`, `database_unavailable`, `revoked`, `clock_anomaly`, `environment_unset`), `registry` (`{ check: "enabled"|"disabled", lastReachableAt }`), `relay` (`{ backlog: integer, oldestUnrelayedAt: IsoDateTime|null }`), `serverTime`. The credential's scope decides what is shown: a terminal of the instance's store sees the same document for all its terminals.

Device registration (doc 3 section 7.10, last two steps; D-4 item 4 of `architecture.md`). Round 7 says the local instance registers terminals by a one-time code. Flow:

1. A fiscal or tenant administrator calls `issueRegistrationCode` on the local instance with a K2 user token (verified against the cached JWKS, `AUTH_UNAVAILABLE` when no JWKS is cached and none can be fetched) and the `terminalId` of a terminal of the store (from the TENANT_ADMIN registry, not verified here, OQ-AP-8). Code: 12 characters from the 31-character alphabet of D5 in three groups of four, entropy 12 x 4.954 = 59.5 bits, default life 900 seconds (60 to 3,600), single use, bound to the `terminalId`, stored only as a hash. After 5 failed attempts the code is `locked`. It is distinct from the terminal's 10-digit enrolment PIN (doc 3 section 8.8).
2. The terminal calls `registerDevice` with its K2 **device access token** (it enrolled with the PIN earlier and holds a credential) and the body `{ code, devicePublicKey }`. Checks in order: shape; token valid, `node_type` `terminal`, its `store_id` equals the instance's store (`SCOPE_VIOLATION`); the code is valid for `sub` (`REGISTRATION_CODE_INVALID`, uniform); the JWK is `{ kty, crv, x, y }` of P-256 (`DEVICE_KEY_REJECTED`); `Jkt(devicePublicKey)` equals `cnf.jkt` of the token (`DEVICE_KEY_MISMATCH`: the LAN key is the key the K2 credential is bound to, so no new key is introduced); the `X-Device-Proof` verifies with that key (`UNAUTHENTICATED`).
3. The instance stores the registration and answers `DeviceRegistration`: `registrationId`, `terminalId`, `keyThumbprint` (`Jkt`), `state` (`active`, `revoked`, `expired`), `registeredAt`, `expiresAt`, `renewAfter`, `lastSeenAt` (or null). **No certificate is issued and none is returned.** From now on the terminal authenticates on the LAN with its K2 access token plus `X-Device-Proof` signed with its device key (E1 D13); the instance accepts the request only if the `Jkt` of the proof key equals the registered `keyThumbprint` (and `cnf.jkt`) and the registration is `active` (pinning). TLS is server-only and the terminal pins the server certificate at enrolment. The instance acts as no certificate authority, holds no CA key and asks for no client certificate (OQ-AP-4; the store-local CA and mutual TLS of `architecture.md` D-4 item 4 are replaced, **decided by the S-1 review**). `registerDevice` also carries a proof signed with the key being registered, so the instance pins only a key whose holder was shown to hold the private half.

   **LAN key source model (S-1 amendment A-1, E1 D13 item 6).** Every LAN server verifies a proof only with a **registered** device public key. On the local MFL instance the registration is `registerDevice`, whose body member is `devicePublicKey` and whose mismatch code is `DEVICE_KEY_MISMATCH` (422). The branch server (`services/branch-server`, P15) registers keys with its own route `PUT /lan/v1/device-keys/self`, body `{ "devicePublicKey": { kty: "EC", crv: "P-256", x, y } }`, using **the same member name `devicePublicKey` and the same code `DEVICE_KEY_MISMATCH`** (thumbprint of the body key not equal to `cnf.jkt`). That route belongs to P15 and is **not an operation of this contract**: it is not in any of the five files, not counted in the 74 operations and not extracted for the terminal. It is named here only so the two registration paths use one member name. A LAN server that holds no key for `cnf.jkt` answers the uniform 401 and logs the internal reason `KEY_UNKNOWN`; the terminal reaction is `recoverLanAuth()` of P04 (A-2).
4. The device lease is 7 days by configuration (`architecture.md` D-4 item 4): 7 x 86,400 = 604,800 seconds. `renewAfter` is 80 percent of it: 483,840 seconds after `registeredAt` or after the last renewal. `renewDeviceRegistration` extends `expiresAt` by a lease from the moment of the call and needs only the pinned key; a registration whose `expiresAt` passed is `expired` and must be registered again with a new code. Re-registering a terminal replaces its registration (the old one becomes `revoked`).
5. `revokeDeviceRegistration` marks it `revoked` (immediate on the LAN, unlike K2 access tokens which keep their lifetime) and `listDeviceRegistrations` shows the store's registrations (at most 500, no pagination in v1).

The cloud instance has no device registration: its callers are authenticated by K2 device access tokens only (doc 3 section 7.2: "scoped service credentials in the cloud").

### D8. The no-export rule and how it is tested

The statement of doc 3 section 7.2 is "No operation exports the certificate or any key". Its meaning in this contract, as four rules checked by tests on the OpenAPI files:

- **R1 No clear secrets out.** No response schema of any operation has a property that can hold a private key, a certificate, a CAF or a passphrase. The new operations of A-16 and A-17 follow the same rule: `EnvelopeItem` holds only KMS ciphertext and a key reference, and `LedgerEvent.data` holds no document or key material. Test: the E6 lint (deny list of property names, no `format: binary`, no key media type) passes with only the allow-list entries of R3 and R4.
- **R2 Two sealed exits, one per instance kind.** The only response schemas that carry key-bearing bytes are `SealedDelivery.ciphertext` and `EnvelopeItem.envelope.encryptedPayload`. `SealedDelivery` is returned by exactly one operation (`getDeliveryContent`), whose credential is `deviceAccessToken` with `node_type: branch_server` and `sub` equal to the path `instanceId`, and is encrypted to the key that instance registered at claim (`kid`). `EnvelopeItem` (S-1 amendment A-16) is returned by exactly one operation (`getCloudProvisioningBundle`), whose credential is `instanceCredential` of audience `mfl-fiscal-config` and `instance_kind` `cloud` with `sub` equal to the path `instanceId`, and is encrypted under the managed key service (envelope encryption; the wrapped data key is only usable by the KMS grant of that instance). No console operation (`userToken`) can reach either. Test: the inventory test finds `ciphertext` in exactly one response schema used by exactly one operation and `encryptedPayload` in exactly one response schema used by exactly one operation, and neither operation has `userToken` security.
- **R3 Secrets in only on write-only requests.** (Unchanged by A-16 and A-17: neither adds a request that carries a secret.) `ImportCertificateRequest.pkcs12Base64` and `.passphrase` and `ImportCafRequest.cafXmlBase64` appear only in request bodies of the two import operations. The allow list `scripts/openapi-keyword-allowlist.json` has exactly 2 entries after this change, `ImportCertificateRequest.pkcs12Base64` and `ImportCertificateRequest.passphrase` (`cafXmlBase64` does not match the deny list), each with `direction: "request"` and a reason of at least 20 characters; the E6 lint fails if the schema is reachable from a response.
- **R4 Metadata only.** `Certificate` and `Caf` have only the metadata listed in D4. `EnvelopeItem` outside `envelope` holds only the public metadata of D5 (ids, type, fingerprint). The test lists their property names and compares them with the D4 lists (`Certificate` 20 properties, `Caf` 15).
- **R5 No private-material derivatives.** No schema has key size, key fingerprint, public key or modulus of the signing certificate. `kmsKeyRef` names the managed key and is not key material. `fingerprintSha256` of `Certificate` is that of the DER certificate (public) and of the `Caf` file; `fingerprintSha256` of delivery items equals them.

Two other key-like exits exist and are not exceptions to the rule: `claimProvisioning` returns the E1 **device credential** (an opaque bearer secret of the instance itself, not a certificate or signing key), and the registration and provisioning **codes** are returned once on creation. Both are listed in `x-secret-response: true` on those 3 operations (`createProvisioningCode`, `issueRegistrationCode`, `claimProvisioning`) and the inventory test fixes that exact set. `getCloudProvisioningBundle` is not in the set: it returns only envelope-encrypted items and stays readable, so it is not a one-time secret.

### D9. Error catalogue (`error-codes.v1.json`, 60 codes)

Columns: code, HTTP status, meaning. `details` keys, where any, are in the meaning. Codes with a `*` are used by rule on many operations and may be absent from `x-error-codes` lists only if the rule of D2 adds them.

Common (15):

| Code | Status | Meaning |
|---|---|---|
| `VALIDATION_FAILED` * | 422 | body, query or path rejected; `details.violations`: array of `{ pointer, rule }`, never the value. `bindStoreToLegalEntity` adds `details.missing`: the issuer fields the Chile profile requires and the entity lacks (A-18) |
| `UNAUTHENTICATED` * | 401 | missing, malformed, expired or wrongly scoped token, or a missing or invalid `X-Device-Proof` where `lanDeviceKey` is required |
| `FORBIDDEN` * | 403 | valid token, missing permission; `details.permission` |
| `TENANT_SUSPENDED` * | 403 | tenant suspended (K1) |
| `TENANT_NOT_ACTIVE` * | 403 | tenant not `active` |
| `SCOPE_VIOLATION` | 403 | token valid but outside the instance, store or terminal; the message names no owner |
| `NOT_FOUND` * | 404 | unknown, or in another tenant, or outside the caller's scope |
| `METHOD_NOT_ALLOWED` | 405 | known path, wrong method (implicit) |
| `PRECONDITION_FAILED` * | 412 | stale `If-Match`; `details.currentVersion` |
| `PRECONDITION_REQUIRED` * | 428 | `If-Match` missing |
| `IDEMPOTENCY_KEY_REUSED` * | 409 | same key, other body |
| `PAYLOAD_TOO_LARGE` * | 413 | over the operation's limit; `details.limitBytes` |
| `RATE_LIMITED` | 429 | with `Retry-After`; `details.retryAfterSeconds` |
| `INTERNAL_ERROR` * | 500 | unexpected; the message is generic |
| `SERVICE_UNAVAILABLE` | 503 | a dependency is down; retry later |

Fiscal-config (18):

| Code | Status | Meaning |
|---|---|---|
| `COUNTRY_PROFILE_UNSUPPORTED` | 422 | no plug-in for `countryCode` |
| `LEGAL_ENTITY_TAX_ID_EXISTS` | 409 | another legal entity of the tenant has this tax id |
| `LEGAL_ENTITY_INACTIVE` | 409 | the entity is `inactive` |
| `STORE_NOT_BOUND` | 409 | the store has no active legal entity |
| `STORE_BINDING_CONFLICT` | 409 | `effectiveFrom` earlier than the current binding |
| `CERTIFICATE_INVALID` | 422 | file unreadable, wrong passphrase, no private key; `details.reason` one of `unreadable`, `wrong_passphrase`, `no_private_key`, never the passphrase |
| `CERTIFICATE_EXPIRED` | 422 | `notAfter` in the past |
| `CERTIFICATE_ALREADY_IMPORTED` | 409 | same fingerprint exists; `details.certificateId` |
| `CERTIFICATE_STATE_CONFLICT` | 409 | transition not allowed; `details.state`, `details.reason` |
| `CAF_INVALID` | 422 | not a valid authorization file; `details.reason` one of `unreadable`, `bad_signature`, `type_unsupported` |
| `CAF_EXPIRED` | 422 | past its validity (profile rule, UNCONFIRMED) |
| `CAF_ALREADY_IMPORTED` | 409 | same fingerprint exists; `details.cafId` |
| `CAF_RANGE_OVERLAP` | 409 | range overlaps another CAF of the entity and type; `details.cafId` |
| `LEASE_CONFLICT` | 409 | requested range not free, or the instance holds an active lease of that type and series |
| `LEASE_STATE_CONFLICT` | 409 | transition not allowed; `details.state` |
| `NO_NUMBERING_CAPACITY` | 409 | no CAF has enough free numbers; an alert is opened |
| `LEDGER_STATE_CONFLICT` | 409 | a number is not in an annullable state; `details.conflicts` |
| `ALERT_STATE_CONFLICT` | 409 | alert already `resolved` |

Provisioning (14):

| Code | Status | Meaning |
|---|---|---|
| `PRODUCTION_BLOCKED` | 409 | the production gate is not open; `details.reason` `gate_not_open` |
| `PRODUCTION_PREREQUISITE_MISSING` | 409 | `details.missing`, array of `certificate` and `caf` |
| `ENVIRONMENT_HAS_ACTIVE_LEASES` | 409 | `details.leaseIds` |
| `PROVISIONING_CODE_INVALID` | 401 | uniform refusal of a claim |
| `PROVISIONING_CODE_NOT_ACTIVE` | 409 | revoke of a code that is not `active` |
| `DEVICE_KEY_REJECTED` | 422 | JWK not exactly `{ kty, crv, x, y }` P-256, or has a private member (E1 name, value never logged) |
| `ENCRYPTION_KEY_REJECTED` | 422 | JWK unsupported, too short, or has a private member |
| `INSTANCE_REVOKED` | 403 | the calling instance is revoked |
| `INSTANCE_NOT_ACTIVE` | 409 | target instance not `active` |
| `DELIVERY_ALREADY_ACKNOWLEDGED` | 410 | content no longer available |
| `DELIVERY_CANCELLED` | 410 | delivery cancelled (instance revoked, certificate revoked, expired) |
| `DELIVERY_FINGERPRINT_MISMATCH` | 422 | acknowledgement does not match the manifest |
| `ROTATION_CONFLICT` | 409 | an open rotation exists; `details.rotationId` |
| `CREDENTIAL_ISSUER_UNAVAILABLE` | 503 | the identity unit could not issue the instance credential; the code stays active |

Outbox and registry (9):

| Code | Status | Meaning |
|---|---|---|
| `DOCUMENT_STATE_CONFLICT` | 409 | `details.status`, `details.holdUntil` |
| `IN_DOUBT_NO_BLIND_RESEND` | 409 | retry of an `in_doubt` document |
| `REJECTION_NOT_RETRYABLE` | 409 | retry of a `rejected` document |
| `NO_TRACK_ID` | 409 | the document has no track identifier to query |
| `IN_DOUBT_ALREADY_RESOLVED` | 409 | |
| `PAIR_ALREADY_RESOLVED` | 409 | |
| `DOCUMENT_ALREADY_SUBMITTED` | 409 | AN-1 style option on a submitted document; `details.documentId`, `details.proposedOptionId` |
| `OPTION_NOT_OFFERED` | 422 | `optionId` not in the pair's `options` |
| `AUTHORITY_UNAVAILABLE` | 503 | the bridge or the authority could not be asked |

Instance companion (4):

| Code | Status | Meaning |
|---|---|---|
| `REGISTRATION_CODE_INVALID` | 401 | uniform refusal of a registration |
| `DEVICE_KEY_MISMATCH` | 422 | `Jkt` of the key differs from `cnf.jkt` of the token |
| `DEVICE_REVOKED` | 403 | the registration is revoked or expired |
| `AUTH_UNAVAILABLE` | 503 | no JWKS cached and none reachable |

Total 15 + 18 + 14 + 9 + 4 = 60. Names shared with the port: `SCOPE_VIOLATION`, `RATE_LIMITED`, `INTERNAL_ERROR`, `VALIDATION_FAILED` and `PAYLOAD_TOO_LARGE` exist there with their own envelope; the meaning is the same. The items codes `NUMBER_CONFLICT`, `INVALID_ITEM` (and the item use of `SCOPE_VIOLATION`) of `relayDocuments` (and, for `INVALID_ITEM` and `SCOPE_VIOLATION`, of `applyLedgerEvents`, A-17) are not HTTP errors and are excluded from this catalogue by a list in the catalogue file (`"itemCodes"`).

### D10. Examples, parity and the inventory test

`services/*/openapi/examples/<operationId>.<case>.json`: one `success` example per operation (74), and one example per error code (60, in `examples/errors/<CODE>.json`, an envelope), plus case variants where a table names them (A-18 adds `examples/errors/VALIDATION_FAILED.issuer_data_missing.json`). Every example validates against its schema with Ajv 2020. The inventory test (`tests/openapi/inventory.test.ts`) loads the five files and compares them with fixtures derived from the tables above (operation id, method, path, credential family, permission, `x-error-codes` specifics): the numbers 26, 21, 18, 7, 2, 74, and the sets of ids. Other tests: error catalogue (every code used by an operation or listed as `implicit`, status of the response equals the catalogue status), x-terminal-facing set (7), x-secret-response set (3), no-export rules R1 to R5, shared-schema parity (D3), port parity (`SignedDocumentView`, the `submissionStatus` item, `Authority`, the three item-error code names against `@cc-suit/fiscal-port` once E7 has landed, skipped with `UNSKIP-IN: pos-mfl-fiscal-port` before), E6 port parity (`RelayItem` against `RelayBatch.items`, `RegistryEntry` against `RegistryEntryBatch.entries`, `RegistryAnswer` against `RegistryRecord` and the 404, `SealedPackage` against `SealedDelivery`, and `InstanceRegistrySettings` against the E6 type of the same name, added to E6 D3 by this amendment, A-19), E1 parity (claims used by `x-node-types` exist in the golden tokens of `pos-device-credential-k2-extension`; skipped until the orchestrator copy commit of E6 populates `vendor/k2/` (A-20)).

### D11. Limits and numbers (placeholders, labelled; revisit with the P23 load numbers)

| Item | Value | Basis |
|---|---|---|
| Default request body | 1,048,576 bytes (1 MiB) | convention |
| `importCertificate` request | 262,144 bytes; decoded PKCS#12 at most 65,536 bytes | a customer certificate file is a few KiB; placeholder |
| `importCaf` request | 262,144 bytes; decoded file at most 65,536 bytes | placeholder |
| `relayDocuments` request | 4,194,304 bytes, 1 to 100 items, `signedBase64` at most 36,000 characters (27,000 bytes decoded) | 100 x about 37,500 characters is under 4,194,304; placeholder |
| `publishRegistryEntries` | 1 to 200 entries | placeholder |
| `getSubmissionStatuses` | 1 to 100 keys | the port's limit |
| Page size | 1 to 200, default 50 | convention |
| Rate limits (per credential unless stated) | imports 10 per minute; `claimProvisioning` 10 per minute per source address and 5 failures per code; `registerDevice` 5 failures per code; `checkInDoubtStatus` 6 per minute per item; `fetchDocumentBySigningKey` 60 per minute; `getLocalHealth` and `getCloudHealth` 120 per minute per source | placeholders, configuration of the gateway, not of the contract |
| Delivery content life | 72 hours | placeholder |
| Idempotency record | 24 hours | convention |
| Provisioning code | 16 characters, 79.3 bits, default 3,600 s | recomputed in D5 |
| Registration code | 12 characters, 59.5 bits, default 900 s | recomputed in D7 |
| Device lease | 604,800 s, renew after 483,840 s | 7 days, 80 percent |

## Needed but not in an S-1 contract (reported, not added)

1. **Credential of the cloud instance toward the outbox** (`instanceCredential`). **Resolved by S-1 amendment A-23 and A-16**: the credential has two audiences, `mfl-outbox` and `mfl-fiscal-config`, verified by `cloud-kit` on audience and `instance_kind` (D2). Only the token format stays with M03 (OQ-AP-5).
2. **Role and permission names** (OQ-AP-1). K2 has no tenant role list; the 13 names are working names like the master's.
3. **The terminal-facing subset must reach POS (resolved by the S-1 review).** The 7 `x-terminal-facing` operations are extracted by `scripts/extract-terminal-api.mjs` (this change) into `packages/fiscal-port/terminal-api/terminal-api.v1.json`, which is part of the E7 vendor set and so arrives in POS as `vendor/fiscal-port/fiscal-port/terminal-api/terminal-api.v1.json` under the same manifest and drift check (E7 "Terminal-facing operations travel in the vendor set", E3 vendor-copies). No second vendor folder and no new alias.
4. **The `ai-specs/agents/cc-mfl-agent.md`** file (E7's item 5) is still outside every change.
5. **Changes made to E6 to match this contract**: `StoredDocument` gained `legalEntityRef` and `typeCode`; `RelayItem` gained `payloadHash`, `legalEntityRef`, `typeCode`, `issuedAt`, `environment`, `terminalRef`; `RegistryEntry` gained `terminalRef` (spec update of `pos-mfl-scaffold` design D3, done with this change, same lane). S-1 amendment A-19 adds the E6 type `InstanceRegistrySettings` and a `settings()` accessor to the `Submitter` and `RegistryClient` ports, which return the `settings` member of the relay and publish answers (recorded in E6 D3; the port method results stay unchanged). The types of the bundle (`EnvelopeItem`, A-16) and of the ledger feed (`LedgerEvent`, A-17) belong to the M07 and M09 adapters, not to an E6 port, so E6 gets no further type.
6. **E7 route rule**: see finding F-5 of `pos-mfl-scaffold` (any other route under `/fiscal/v1/`).
7. **E1 issue request needs `store_id`** from the claim: it comes from the provisioning code's store binding, and `node_id` is the new `instanceId`. No E1 change.

## Risks of this change

| Risk | Effect | Mitigation |
|---|---|---|
| The surface is large (74 operations) and the console is built from fakes | Rework if a field is wrong | Examples validated against schemas; M13 fakes generated from the files; one MINOR-compatible change rule |
| Pinned device key and header proof instead of a CA and mutual TLS | A reviewer prefers the CA of `architecture.md` D-4 | Decided by the S-1 review (E1 D13); OQ-AP-4. Changing it would add certificate fields to `DeviceRegistration` and an allow-list entry for rule R1 |
| Sealed delivery details (JWE profile) left to M12 | Two lanes disagree on the plaintext | The manifest and fingerprints are fixed here; the plaintext schema is a single M12 spec file and the acknowledgement checks only fingerprints |
| `/instance/v1` health is public | Information leak | Fields limited to kind, port version, API versions, software version, time (D7); rate limit |
| Uniform refusals hide support information | Slower support | Audit and correlation id carry the reason server-side |
| Tax or legal words appear as enum values | Presented as fact | Values are profile data; UNCONFIRMED tags in the text |

## Open questions

| Id | Question | Default taken |
|---|---|---|
| OQ-AP-1 | Names of roles and permissions | The 13 permissions and 3 roles of D2, working names |
| OQ-AP-2 | OpenAPI 3.1 or 3.0.3 | 3.1.0 (same JSON Schema dialect as the port) |
| OQ-AP-3 | Is import of a certificate and a CAF through the console wanted, or only through another channel? | Yes, write-only (`importCertificate`, `importCaf`); round 3: the customer supplies the certificate |
| OQ-AP-4 | LAN trust for terminals: pinned device key or a store-local CA | Pinned device key with token plus `X-Device-Proof`, server-only TLS (no certificate issued or returned). Closed by the S-1 review |
| OQ-AP-5 | Format of the cloud instance credential toward the outbox and fiscal-config | Bearer credential from M03; the two audiences are decided by A-23 and A-16 |
| OQ-AP-6 | Hold window, retry numbers, lease size bounds | Null means the country profile default; bounds are placeholders |
| OQ-AP-7 | Audit read API | Not in this contract; add by spec update when 2.11 or the console needs it |
| OQ-AP-8 | Does `bindStoreToLegalEntity` or `issueRegistrationCode` check that the store or terminal exists in TENANT_ADMIN? | No (K3 store events carry `legalEntityRef: null`, `architecture.md` D-1); the terminal is proved by its K2 token at registration |
| OQ-AP-9 | Name and place of the production gate flag | `PRODUCTION_ISSUANCE_ENABLED` configuration of fiscal-config, off |
| OQ-AP-10 | Is `/instance/v1` the right prefix | Yes; keeps `/fiscal/v1` closed to the five operations (port rule) |
| OQ-AP-11 | Does a standby need its own health semantics | Same file as local; `instance.kind` is `standby` |

## Lane gate notes (2026-12-09, lane 0B)

- No difference from the design was found. `check:openapi` lints 6 files with 0 findings; the SHA-256 of every file under `services/*/openapi/` is equal before and after the full verify.
- Test hygiene: `tests/openapi/no-export.test.ts` asserted the message set in its last `it` and failed under `jest --randomize`; the assertion moved to `afterAll` (task 8.2).
- The fake of task 7.7 was run on `127.0.0.1:3400` (bundled throw-away copy, not committed): list 200 with `items` and `nextCursor`, invalid POST 422 `VALIDATION_FAILED`, unknown path 404 envelope without stack, provisioning code 201 with `Cache-Control: no-store`.
