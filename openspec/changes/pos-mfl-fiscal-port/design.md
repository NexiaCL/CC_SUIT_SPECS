# Design: Fiscal Port v1 (contract `pos-fiscal-port`)

## Context

Sources: `docs/pos-platform/02-technical-architecture.md` sections 7.1 to 7.7 and 7.11 (signing flow,
numbering and leases, failover and in-doubt layers, outbox, plug-in ports), 6.3 (sale key), ADR-007;
`docs/pos-platform/04-roadmap.md` rows 2.9 and 2S.1; `factory/jobs/027-phase2-pos-and-signing/architecture.md`
(D-1, D-3, placement decisions, risks R-1 to R-5 and R-10, shared contract `pos-fiscal-port`);
`parallel-plan.md` sections 3.2, 3.3, 6; `../DTE-SII-BRIDGE/docs/api-spec.yml` (`components.schemas.ErrorCode`,
`SubmissionMarker`, notification `outcome`); `../CC_SUIT_MAESTRA/src/feed/canonical.ts` (canonical JSON rule)
and `../CC_SUIT_TENANT_ADMIN/contracts/k9/SHARED_MANIFEST.sha256` (manifest line format).

This is a frozen contract. Every name below is final for `1.x`. A change to any of them after the tag
`fiscal-port-v1.0.0` follows section D11.

Terms. "Instance" is any process that answers the port: test signer, MFL local, MFL standby, MFL cloud.
"Sale key" is the identity of one sale (terminal id, sequence, UUID; Document 3 section 6.3). "Signing key"
(`signingKey`) is the string derived from it by a pure function in `pos-core` (architecture.md, "Notes for the spec writer", item 3). This change treats `signingKey` as opaque and does not define the derivation.

## D1. Packages, names, versions

| Item | Value |
|---|---|
| Contract name | `pos-fiscal-port` (name in the `sharedContracts` proposal of architecture.md) |
| Contract version | `1.0.0` (semantic, section D11). Git tag in `CC_SUIT_MFL`: `fiscal-port-v1.0.0` |
| Wire major | `apiVersion: "1"` (string) in every request and response body |
| Package `packages/fiscal-port` | npm name `@cc-suit/fiscal-port`, version equals the contract version |
| Package `packages/test-signer` | npm name `@cc-suit/test-signer`, version equals the contract version of the port it implements, (`testSignerRevision`, an integer starting at 1, is an extra field of its `package.json`) |
| Language | TypeScript 5.9, strict, ES2022, no `any` in exported types. JSON Schema draft 2020-12 |
| Runtime dependencies of `src/` | none. Pure code that runs in Node 22, in a browser and in Capacitor WebView. SHA-256 is injected (D5) |
| Test-time dependencies | `ajv ^8.20.0` and `ajv-formats ^3.0.1` (the versions of the sibling repos), `jest ^29.7.0` in MFL. The conformance suite itself imports neither a test runner nor Ajv; Ajv is used only by `conformance/validators.ts` |

Layout of `packages/fiscal-port/` (every path below is part of the frozen contract unless it is in
"not in the vendor set"):

```
package.json
CONTRACT.json                    {contract, version, apiVersions, caseCounts, errorCodeCount}
CHANGELOG.md                     one entry per version, newest first
RELEASES.json                    append-only: version -> sha256 of CONTRACT_MANIFEST.sha256
CONTRACT_MANIFEST.sha256         "<sha256>  <path>" per file of the vendor set, sorted by path
schemas/v1/common.schema.json
schemas/v1/{sign,consult,folio-status,reconcile,submission-status}.{request,response}.schema.json
schemas/v1/error.schema.json
catalogue/errors.v1.json         the 32 error codes (D7)
examples/v1/**                   golden request, response and error files, canonical-json vectors
src/{index,types,result,canonical,errors,http,plugin,credit-note-reasons}.ts
conformance/{index,harness,validators,control}.ts and conformance/cases/**
tools/verify-manifest.mjs        self-contained, node builtins only (D12)
tests/**                         not in the vendor set (the package's own unit tests)
```

`packages/test-signer/` holds `src/**`, `mutants/**` and `package.json` (vendor set: all of it except
`tests/**`). The vendor set is the file list in `vendor-files.json` at the root of `packages/fiscal-port/`
(D12).

## D2. Transport-neutral port and result type

```ts
export interface CallOptions { readonly signal?: AbortSignal }

export type PortResult<T> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: PortError };

export interface FiscalPort {
  sign(request: SignRequest, options?: CallOptions): Promise<PortResult<SignResponse>>;
  consult(request: ConsultRequest, options?: CallOptions): Promise<PortResult<ConsultResponse>>;
  folioStatus(request: FolioStatusRequest, options?: CallOptions): Promise<PortResult<FolioStatusResponse>>;
  reconcile(request: ReconcileRequest, options?: CallOptions): Promise<PortResult<ReconcileResponse>>;
  submissionStatus(request: SubmissionStatusRequest, options?: CallOptions): Promise<PortResult<SubmissionStatusResponse>>;
}
```

1. The interface has exactly five methods. No method exports a certificate, a key or an authorization file
   (Document 3 section 7.2: "No operation exports the certificate or any key"). Device registration with a
   one-time code is not in port v1 (it belongs to E1 and M06).
2. A contract error never throws. It is `{ ok: false, error }`. Only a programming error (for example a
   `request` that is not an object) throws a `TypeError`.
3. Scope (tenant, store, terminal) comes from the credential, never from the body. No request field names a
   tenant, store or terminal. An instance rejects a credential outside its scope with `SCOPE_VIOLATION`.
4. `createHttpFiscalPort({ baseUrl, fetch, headers, timeoutMs })` is the HTTP client of this interface.
   `fetch` and `headers` are injected. It performs no retry, no failover and no journal: those are P24 and P25.
   A timeout or a network failure returns `REQUEST_TIMEOUT` or `TRANSPORT_ERROR` with `origin: "client"`.
   A response whose body fails the schema returns `INVALID_RESPONSE`. A response with `nonFiscal: true` or
   `instance.kind: "test"` is returned as is (the policy that rejects it in production is in P24, see D9).

## D3. Shared field rules (`common.schema.json`)

| Name | Rule |
|---|---|
| `Decimal` | string, pattern `^(0\|[1-9][0-9]*)(\.[0-9]{1,6})?$`, non-negative. No JSON number carries money or quantity (same rule as K4) |
| `IsoDateTime` | string, pattern `^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3}Z$` (UTC, always three fraction digits, so string order equals time order) |
| `Currency` | string, pattern `^[A-Z]{3}$` (ISO 4217) |
| `Sha256Hex` | string, pattern `^[0-9a-f]{64}$` |
| `SigningKey` | string, pattern `^[A-Za-z0-9._:-]{16,128}$` |
| `RequestId` | string, UUID text, lower case |
| `DocumentKind` | enum `receipt`, `invoice`, `credit_note` (closed in v1) |
| `InstanceKind` | enum `local`, `standby`, `cloud`, `test` (closed in v1) |
| `Environment` | enum `certification`, `production`, `test` (closed in v1; the bridge has no default for it, so neither has the port: an instance always states it) |
| `PositiveInt` | integer from 1 to 9007199254740991 |
| `Text200` | string, 1 to 200 characters, no control characters |

Every request schema has `additionalProperties: false`. Every response schema allows additional properties
(consumers ignore unknown response fields, D11).

## D4. Operations

All five use `POST`, `Content-Type: application/json; charset=utf-8`, request body at most 262,144 bytes
(`PAYLOAD_TOO_LARGE` above that), path prefix `/fiscal/v1/`.

| Operation | Method name | Route | Roadmap term (Document 3 section 7.2) |
|---|---|---|---|
| Sign | `sign` | `/fiscal/v1/sign` | Sign a document (key required) |
| Consult | `consult` | `/fiscal/v1/consult` | Consult a document by key |
| Folio status | `folioStatus` | `/fiscal/v1/folio-status` | Folio status (available, used, annulled, expiry) |
| Reconcile | `reconcile` | `/fiscal/v1/reconcile` | Reconcile journal |
| Submission status | `submissionStatus` | `/fiscal/v1/submission-status` | Submission status |

Any other path under `/fiscal/v1/` answers `UNKNOWN_OPERATION` (HTTP 404); paths outside that prefix are not decided here (the host server answers them, for example `/instance/v1/`). Any other method on these routes answers HTTP 405 with
the same error envelope and code `UNKNOWN_OPERATION`.

### D4.1 Common request header fields

Every request body has `apiVersion` (`"1"`, required) and `requestId` (`RequestId`, required, unique per HTTP
attempt; it is a log correlation value and has no idempotency meaning).

### D4.2 `sign` request

| Field | Type | Req | Rule |
|---|---|---|---|
| `apiVersion`, `requestId` | D4.1 | yes | |
| `signingKey` | `SigningKey` | yes | Identity of the signing request. Same key, same payload gives the same document (D5) |
| `inDoubt` | boolean | no | `true` when the terminal resends after an unanswered attempt on another instance (Document 3 section 7.6.3, layers 2 to 4). Default `false` |
| `document` | `DocumentDraft` | yes | The payload that is hashed (D5) |

`DocumentDraft` (closed):

| Field | Type | Req | Rule |
|---|---|---|---|
| `kind` | `DocumentKind` | yes | The plug-in catalogue says which kinds a country supports |
| `currency` | `Currency` | yes | |
| `taxMode` | enum `inclusive`, `exclusive` | yes | `inclusive`: line totals contain tax. `exclusive`: tax is added |
| `issuedAt` | `IsoDateTime` | yes | The terminal's claim. The instance's own time rule decides (D6.4); the signed document carries the instance time |
| `lines` | array of `Line`, 1 to 1000 items | yes | 1000 is a port ceiling. A plug-in may lower it (`DocumentKindDescriptor.maxLines`). UNCONFIRMED against any tax rule |
| `totals` | `Totals` | yes | Declared by the terminal (R-10) |
| `taxBreakdown` | array of `TaxLine`, 1 to 20 items | yes | |
| `receiver` | `Receiver` or `null` | yes | `null` for a receipt when the plug-in allows it |
| `reference` | `CorrectionReference` or `null` | yes | Required (non-null) for `credit_note`, `null` for the other kinds |

`Line` (closed): `lineNumber` (`PositiveInt`, strictly increasing from 1 without gaps), `description`
(`Text200`), `productRef` (string 1 to 64 or `null`), `quantity` (`Decimal`, greater than zero), `unit`
(string 1 to 16 or `null`), `unitPrice` (`Decimal`), `discount` (`Decimal`, may be `"0"`), `lineTotal`
(`Decimal`), `taxCode` (string 1 to 16, a key of `taxBreakdown[].taxCode`).

`Totals` (closed): `subtotal`, `taxTotal`, `total` (all `Decimal`).

`TaxLine` (closed): `taxCode` (string 1 to 16), `rate` (`Decimal`, a percentage, `"0"` for exempt),
`base` (`Decimal`), `amount` (`Decimal`).

`Receiver` (closed): `taxId` (string 1 to 20), `name` (`Text200`), `address` (`Text200` or `null`),
`email` (string up to 254 or `null`). Personal data: it never appears in an error message or a log (D7.3).

`CorrectionReference` (closed): `originalKind` (`DocumentKind`), `originalSeries` (string 1 to 8 or `null`),
`originalNumber` (`PositiveInt`), `originalIssuedAt` (`IsoDateTime`), `reasonCode` (string 1 to 16, a code of
the plug-in `CorrectionPolicy.reasonCodes`; the five standard codes of D8.1 are always accepted by every
plug-in), `reasonText` (`Text200`). An unknown `reasonCode` answers `VALIDATION_ERROR` with a violation at
`/document/reference/reasonCode`.

Arithmetic rule of the port (exact decimal arithmetic on integers scaled by 10^6, never floating point).
The instance rejects the request with `TOTALS_MISMATCH` unless all five hold:

1. `sum(lines[].lineTotal)` equals `totals.total` when `taxMode` is `inclusive`.
2. `sum(lines[].lineTotal) + totals.taxTotal` equals `totals.total` when `taxMode` is `exclusive`.
3. `totals.subtotal + totals.taxTotal` equals `totals.total`.
4. `sum(taxBreakdown[].base)` equals `totals.subtotal`.
5. `sum(taxBreakdown[].amount)` equals `totals.taxTotal`.

The port does not recompute `quantity * unitPrice` and does not round. Rounding and per-line tax are rules of
the country profile and of `pos-core` (domain library). Assumption A-2 explains why the architecture's
"test signer recomputes totals from the vendored library" is narrowed here.

### D4.3 `sign` response

| Field | Type | Rule |
|---|---|---|
| `apiVersion`, `requestId` | | Echo of the request |
| `result` | enum `signed`, `replayed` | `replayed`: the key was already signed on this instance with the same payload hash. The document is the stored one |
| `registryCheck` | enum `checked`, `unchecked`, `not_applicable` | `checked`: the central registry was asked and the key is unknown elsewhere. `unchecked`: the check was due and could not be made ("unchecked in doubt", Document 3 section 7.6.3 layer 4). `not_applicable`: the instance kind does not check (local primary) |
| `instance` | `{ id, kind, portVersion }` | `id` string 1 to 64, `kind` `InstanceKind`, `portVersion` semver text of the contract the instance implements |
| `nonFiscal` | boolean | `true` only when `instance.kind` is `test` (D9). Required |
| `signingKey` | `SigningKey` | Echo |
| `payloadHash` | `Sha256Hex` | Hash computed by the instance (D5) |
| `document` | `SignedDocumentView` | |

`SignedDocumentView` (response object, open): `kind`, `typeCode` (string 1 to 8, the country code of the
document type, for example a numeric code in the Chile profile), `series` (string 1 to 8 or `null`),
`number` (`PositiveInt`), `issuedAt` (`IsoDateTime`, instance time), `environment` (`Environment`),
`currency`, `totals` (`Totals`, as computed from the stored document), `documentHash` (`Sha256Hex` of the
signed bytes), `signed` (`{ mediaType, encoding: "base64", data }`), `representation`.

`representation` (open): `printLines` (array of `{ label: Text200, value: Text200 }`, 0 to 40 items),
`barcode` (`{ format: "pdf417"|"qr"|"text", encoding: "base64_png"|"utf8", data: string }` or `null`),
`verificationText` (`Text200` or `null`). A receipt printer renders this and nothing else about the fiscal
stamp. For `format: "text"` the encoding is `utf8` and the data is plain text (test signer, and countries
without a graphical stamp).

### D4.4 `consult`

Request: `apiVersion`, `requestId`, `signingKey`. Response: `apiVersion`, `requestId`, `status`
(enum `signed`, `not_found`, `known_elsewhere`), `instance`, `nonFiscal`, and per status:

| `status` | Extra fields |
|---|---|
| `signed` | `payloadHash`, `document` (`SignedDocumentView`) |
| `not_found` | none. The instance has no record and (if it checks the registry) the registry has none |
| `known_elsewhere` | `elsewhere`: `{ instanceId, instanceKind, kind, series, number }`. The registry knows another instance signed the key. Only instances with capability `registry-check` return it |

`consult` never consumes a number and never writes (read path). It answers while the lease is expired.

### D4.5 `folioStatus`

Request: `apiVersion`, `requestId`, `kind` (`DocumentKind`). Response: `apiVersion`, `requestId`, `instance`,
`nonFiscal`, `numbering`:

| Field | Type | Rule |
|---|---|---|
| `kind` | `DocumentKind` | Echo |
| `model` | enum `leased_range`, `local_series`, `provider_assigned` | From `NumberingPolicy.model` |
| `series` | string 1 to 8 or `null` | |
| `leaseState` | enum `active`, `expired`, `exhausted`, `none` | |
| `lease` | `{ leaseId, first, last, expiresAt }` or `null` | `null` iff `leaseState` is `none` |
| `nextNumber` | `PositiveInt` or `null` | `null` unless `leaseState` is `active` |
| `available` | integer >= 0 | Numbers usable now. `0` unless `leaseState` is `active` |
| `used` | integer >= 0 | Numbers assigned from the current lease |
| `annulled` | integer >= 0 | Numbers of the current lease marked annulled by the ledger |
| `lowBalance` | boolean | `available` is below the instance's configured low threshold |
| `authorizationExpiresAt` | `IsoDateTime` or `null` | Expiry of the numbering authorization, `null` if the model has none |

Invariant: while `leaseState` is `active`, `used + available` equals `last - first + 1` minus numbers skipped
by crash gaps. Skipped numbers are reported by the ledger, not by this response.

### D4.6 `reconcile`

Request: `apiVersion`, `requestId`, `windowStart`, `windowEnd` (`IsoDateTime`, `windowStart` not after
`windowEnd`), `complete` (boolean: the terminal states that `entries` lists every request it sent in the
window), `entries` (0 to 500 items) of `{ signingKey, payloadHash, series (or null), number (or null), state }`
with `state` one of `answered`, `in_doubt`, `pending`. Over 500 entries answers `VALIDATION_ERROR`.

Response: `apiVersion`, `requestId`, `instance`, `nonFiscal`, `results` (one per entry, same order),
`instanceOnly` (array). Each result is `{ signingKey, outcome, number, series }` with `outcome`:

| `outcome` | When |
|---|---|
| `match` | `state` is `answered`, key known, payload hash and number equal |
| `signed_on_instance` | `state` is `in_doubt` or `pending`, and the instance holds a signed document for the key with an equal payload hash. `number` and `series` are filled |
| `missing_on_instance` | The instance has no document for the key |
| `payload_mismatch` | The key is known with a different payload hash |
| `number_mismatch` | The key and hash match and the number differs |

`instanceOnly` lists `{ signingKey, series, number, signedAt, payloadHash }` for documents the instance signed
for the credential's own terminal with `signedAt` inside the window and a key absent from `entries`. It is
always `[]` when `complete` is `false`. It never lists another terminal's documents. `reconcile` writes
nothing and never changes a counter.

### D4.7 `submissionStatus`

Request: `apiVersion`, `requestId`, `signingKeys` (1 to 100 items). Response: `apiVersion`, `requestId`,
`instance`, `nonFiscal`, `results`, one per key in order: `{ signingKey, status, kind, series, number,
updatedAt, attempts, authority, lastError }`.

`status`: `not_found`, `queued`, `held`, `sent`, `accepted`, `rejected`, `retrying`, `in_doubt`, `annulled`.
`not_found` has `null` for `kind`, `series`, `number`, `updatedAt`, `authority`, `lastError` and `0` for
`attempts`. `held`: in the hold window of the central outbox (Document 3 section 7.6.3 layer 5).
`in_doubt`: the outcome of a submission is unknown. The port never resends: the status is information.
`authority` is `{ reference: string or null, state: string or null, text: string or null }` or `null`
(for the Chile profile: the track identifier, the SII state code and the SII text, passed through verbatim).
`lastError` is `{ code, message }` or `null` where `code` is one of the catalogue codes with origin
`submission` (D7.2). Source of the status: the instance's local outbox row plus the results relayed from the
central outbox (Document 3 section 7.7). Until a relay result arrives the status is the local one.

## D5. Signing key, payload hash and canonical JSON

1. `canonicalJson(value)`: UTF-8 text of the JSON with object keys sorted by UTF-16 code unit order (the
   default `Array.prototype.sort` on `Object.keys`), no insignificant whitespace, array order kept, `null`
   kept, properties whose value is `undefined` skipped, strings serialized with `JSON.stringify`. The only
   JSON numbers allowed inside a `DocumentDraft` are integers (`lineNumber`, `originalNumber`), so number
   formatting cannot differ between runtimes. This is the same rule as `canonicalJson` in
   `../CC_SUIT_MAESTRA/src/feed/canonical.ts`, copied as a rule and covered by vectors.
2. `payloadHash = sha256Hex(canonicalJson(document))` over the `document` object of the request only. Not
   included: `apiVersion`, `requestId`, `signingKey`, `inDoubt`. The package exports
   `payloadHashOf(document, sha256Hex)` and does not import any crypto: the SHA-256 function is injected
   (`node:crypto` in Node, Web Crypto or a JS implementation in the terminal).
3. `examples/v1/canonical-vectors.json` holds at least 8 vectors `{ input, canonical, sha256 }` including
   key reordering, non-ASCII text, `null`, nested arrays and an escaped quote. Both repos run them.
4. Idempotency on one instance: the first `sign` for a key stores (key, payloadHash, document) in the same
   transaction that takes the number. A second `sign` with the same key and hash answers `result: "replayed"`
   with the stored document (same `number`, same `documentHash`, same `issuedAt`) and consumes nothing. The
   same key with another hash answers `KEY_REUSED_DIFFERENT_PAYLOAD` and consumes nothing. The record is kept
   at least as long as the lease it belongs to plus the retention of the local outbox (value set by M05; the
   port requires only "not shorter than the in-doubt window of the terminal", OQ-FP-4).
5. Two requests with the same key that run at the same time produce one number (the second waits or answers
   `replayed`). Conformance case FP-S05.

## D6. Behavioural guarantees every instance must honour

1. **Never the same number twice.** On one instance and kind, assigned numbers are unique and strictly
   increasing in commit order, and every number lies inside the instance's active lease (Document 3 section
   7.4, risk R-1). A crash may skip numbers.
2. **One transaction.** The number, the stored document, the key record and the outbox row are written
   together (Document 3 section 7.2). The response goes out after the commit.
3. **Error atomicity.** Every error response except `INTERNAL_ERROR` guarantees that nothing was assigned and
   nothing was stored. After `INTERNAL_ERROR`, `REQUEST_TIMEOUT`, `TRANSPORT_ERROR` and `INVALID_RESPONSE` the
   caller does not know: it must `consult` before it tries another instance (`retryHint: "consult_first"`).
4. **Time rule.** The instance uses its own clock for `document.issuedAt`. It answers `CLOCK_ANOMALY` when its
   time is earlier than its last signature of the same kind or differs from its last trusted time by more than
   its configured maximum skew. The terminal's `issuedAt` is validated only for format and is a claim.
5. **Lease rule.** With no active lease the instance answers `LEASE_EXPIRED` (expired, or restored and waiting
   for renewal) or `LEASE_EXHAUSTED`. `consult`, `folioStatus`, `reconcile` and `submissionStatus` still work.
6. **No key material in any response or error.** No PEM block, no numbering authorization content, no password.
7. **Registry (capability `registry-check`).** Before assigning a number an instance that has the capability
   asks the central registry for the key. Known: answer `KEY_SIGNED_ELSEWHERE` (details name the instance and
   the number), consume nothing. Unknown: sign with `registryCheck: "checked"`. Unreachable: sign with
   `registryCheck: "unchecked"`, except when `inDoubt` is `true` and the tenant option fail-closed is on, then
   answer `REGISTRY_UNREACHABLE`. Instances without the capability answer `not_applicable`.

## D7. Errors

### D7.1 Envelope

Wire form of an error (HTTP status from the catalogue, `Content-Type: application/json; charset=utf-8`):

```json
{ "apiVersion": "1", "requestId": "<uuid or null>",
  "error": { "code": "LEASE_EXPIRED", "message": "No active lease for this document kind.",
             "retryHint": "other_instance", "correlationId": "<uuid>", "details": { "reason": "expired" } } }
```

`PortError` in TypeScript has the same four fields plus `origin` and `httpStatus` (`number` or `null`).
`retryHint` is one of `none` (the same request fails again, fix it), `same_instance` (retry later on the same
instance), `other_instance` (this instance cannot sign, failover is allowed because nothing was stored),
`consult_first` (outcome unknown, query by key before any resend). `code` is an open set: a consumer meeting a
code it does not know uses `retryHint` and the HTTP status class. `message` is authored by the instance, has
at most 200 characters and never contains request content, personal data, a key or a stack trace.
`correlationId` is generated by the instance (client errors generate one) and is for logs.

### D7.2 Catalogue (`catalogue/errors.v1.json`, 32 codes)

Origin: `instance` (an instance sends it), `client` (the port client creates it; no instance sends it),
`submission` (appears only in `submissionStatus` `lastError.code`, never as a call error), `relay` (a branch
relay without a signing instance may also send `NO_INSTANCE`).

| # | Code | HTTP | Origin | `retryHint` | `details` (all optional keys listed) |
|---|---|---|---|---|---|
| 1 | `VALIDATION_ERROR` | 400 | instance | none | `violations`: array of `{ path (JSON Pointer), rule (string) }` |
| 2 | `UNKNOWN_OPERATION` | 404 | instance | none | none |
| 3 | `UNSUPPORTED_API_VERSION` | 426 | instance | none | `supportedVersions`: array of strings, `requested` |
| 4 | `PAYLOAD_TOO_LARGE` | 413 | instance | none | `maxBytes` |
| 5 | `UNAUTHENTICATED` | 401 | instance | none | none |
| 6 | `SCOPE_VIOLATION` | 403 | instance | none | none (never names the scope owner) |
| 7 | `DOCUMENT_KIND_NOT_ALLOWED` | 422 | instance | none | `kind` |
| 8 | `TOTALS_MISMATCH` | 422 | instance | none | `check` (1 to 5 of D4.2), `declared`, `computed` (Decimal strings) |
| 9 | `LIMIT_AMOUNT_EXCEEDED` | 422 | instance | none | `limit`, `requested` (Decimal strings) |
| 10 | `RATE_LIMITED` | 429 | instance | same_instance | `retryAfterSeconds` |
| 11 | `KEY_REUSED_DIFFERENT_PAYLOAD` | 409 | instance | none | `existingPayloadHash`, `receivedPayloadHash` |
| 12 | `KEY_SIGNED_ELSEWHERE` | 409 | instance | none | `instanceId`, `instanceKind`, `kind`, `series`, `number` |
| 13 | `REGISTRY_UNREACHABLE` | 503 | instance | same_instance | none |
| 14 | `LEASE_EXPIRED` | 503 | instance | other_instance | `reason`: `expired` or `restore_pending_renewal`, `expiredAt` |
| 15 | `LEASE_EXHAUSTED` | 503 | instance | other_instance | `kind` |
| 16 | `INSTANCE_REVOKED` | 403 | instance | other_instance | none |
| 17 | `CLOCK_ANOMALY` | 409 | instance | other_instance | `reason`: `earlier_than_last_signature` or `far_from_trusted_time` |
| 18 | `CERTIFICATE_ERROR` | 503 | instance | other_instance | none |
| 19 | `CAF_ERROR` | 503 | instance | other_instance | none |
| 20 | `SIGNATURE_ERROR` | 500 | instance | other_instance | none |
| 21 | `INSTANCE_UNAVAILABLE` | 503 | instance | other_instance | none |
| 22 | `INTERNAL_ERROR` | 500 | instance | consult_first | none |
| 23 | `DUPLICATE_FOLIO` | none | submission | none | none |
| 24 | `SII_IN_DOUBT` | none | submission | none | none |
| 25 | `SII_REJECTED` | none | submission | none | none |
| 26 | `SII_UNAVAILABLE` | none | submission | none | none |
| 27 | `DUPLICATE_SALE_KEY` | none | submission | none | none |
| 28 | `NO_INSTANCE` | none | client, relay | none | `tried`: array of `{ instanceKind, code }` |
| 29 | `REQUEST_TIMEOUT` | none | client | consult_first | `timeoutMs` |
| 30 | `TRANSPORT_ERROR` | none | client | consult_first | none |
| 31 | `NON_FISCAL_DOCUMENT` | none | client | none | none |
| 32 | `INVALID_RESPONSE` | none | client | consult_first | `violations` (as code 1) |

Notes on the rows:

- Codes 18, 19, 20, 22 and 23 to 26 reuse the names of `components.schemas.ErrorCode` of the bridge
  (`CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `INTERNAL_ERROR`, `DUPLICATE_FOLIO`, `SII_IN_DOUBT`,
  `SII_REJECTED`, `SII_UNAVAILABLE`) and `VALIDATION_ERROR` and `UNKNOWN_OPERATION` (rows 1 and 2) so one name
  means one thing across the estate. Rows 23 to 26 are Chile-profile names carried verbatim from the
  bridge notification (Document 3 section 7.1 and 7.7). A later profile adds its own submission codes in a
  minor release (D11).
- `DUPLICATE_SALE_KEY` (27) is raised by the central outbox when two documents carry one signing key (Document
  3 section 7.6.3 layer 5). It is the `lastError` of the held pair.
- `NO_INSTANCE` (28): no configured instance answered (local, standby and cloud all failed or none is
  configured). There is no N2. The consequence for the sale is decided in P24: no document, sale blocked.
- `LEASE_EXPIRED` covers the restore rule of Document 3 section 7.4 ("a restore never moves the counter
  back"; an instance refuses to sign until the lease is renewed) with `details.reason: "restore_pending_renewal"`.
- `NON_FISCAL_DOCUMENT` (31) is created by a client that is configured for production and received
  `nonFiscal: true` (D9.5).
- The codes of rows 1 to 21 are produced before any commit (error atomicity, D6.3). `INTERNAL_ERROR` is the
  only instance error that does not promise this.

### D7.3 HTTP binding of errors

The HTTP status is the catalogue value. A response body that is not a valid envelope on a non-2xx status is
`INVALID_RESPONSE` on the client. 2xx bodies are the typed responses. The `Retry-After` header is sent with
`RATE_LIMITED` (seconds, equal to `retryAfterSeconds`). The header `X-Fiscal-Port-Version` carries the
instance's contract version on every response, errors included.

## D8. Country plug-in interfaces (types only)

These are the six ports of Document 3 section 7.11 and roadmap 2S.1. They live in `src/plugin.ts`, are part of
the vendor set, and contain no key type, no crypto and no IO except where `Promise` is shown. The Chile
implementation is M02. E6 pre-creates the instance-level ports in `packages/mfl-core/src/ports/` (`SigningStore`,
`KeyCustody`, `Clock`, `Signer`, `Submitter`, `RegistryClient`). They are different from the plug-in
interfaces: a plug-in `DocumentSigner` is given an opaque `KeyAccess` by `mfl-core`, which wraps `KeyCustody`.
Names here are chosen not to collide with those (`DocumentSigner`, `DocumentSubmitter`).

```ts
export type Violation = { readonly path: string; readonly rule: string };

export interface DocumentKindDescriptor {
  readonly kind: DocumentKind;
  readonly typeCode: string;          // country code of the document type
  readonly requiresReceiver: boolean;
  readonly requiresReference: boolean;
  readonly maxLines: number;          // 1 to 1000
}
export interface NumberAssignment { readonly series: string | null; readonly number: number }
export interface UnsignedDocument {
  readonly kind: DocumentKind; readonly typeCode: string; readonly assignment: NumberAssignment;
  readonly issuedAt: string; readonly mediaType: string; readonly bytes: Uint8Array; readonly totals: Totals;
}

/** 1. Which fields and structure does this document type need? Pure. */
export interface DocumentBuilder {
  readonly kinds: readonly DocumentKindDescriptor[];
  validate(draft: DocumentDraft): readonly Violation[];                 // empty means valid; includes the D4.2 checks
  build(draft: DocumentDraft, assignment: NumberAssignment, issuedAt: string): UnsignedDocument;
}

export type NumberingModel = 'leased_range' | 'local_series' | 'provider_assigned';
export interface Lease {
  readonly leaseId: string; readonly kind: DocumentKind; readonly series: string | null;
  readonly first: number; readonly last: number; readonly expiresAt: string;
}
export interface CounterState { readonly lease: Lease | null; readonly lastAssigned: number | null }
export type NumberDecision =
  | { readonly ok: true; readonly assignment: NumberAssignment; readonly next: CounterState }
  | { readonly ok: false; readonly code: 'LEASE_EXPIRED' | 'LEASE_EXHAUSTED' };

/** 2. Who assigns the number, in what form, valid how long? Pure: no clock, no store. */
export interface NumberingPolicy {
  readonly model: NumberingModel;
  next(state: CounterState, kind: DocumentKind, now: string): NumberDecision;
  checkLeaseSet(leases: readonly Lease[]): readonly Violation[];        // overlap of (kind, series) ranges is a violation
  isLowBalance(state: CounterState, remainingThreshold: number): boolean;
}

declare const keyAccessBrand: unique symbol;
/** Opaque handle created by mfl-core over KeyCustody. This package defines no way to read a key. */
export interface KeyAccess { readonly [keyAccessBrand]: true }
export interface SignerContext {
  readonly legalEntityRef: string; readonly environment: Environment; readonly now: string; readonly keys: KeyAccess;
}
export interface FiscalRepresentation {
  readonly printLines: readonly { readonly label: string; readonly value: string }[];
  readonly barcode: { readonly format: 'pdf417' | 'qr' | 'text'; readonly encoding: 'base64_png' | 'utf8'; readonly data: string } | null;
  readonly verificationText: string | null;
}
export interface AuthorityReference { readonly reference: string | null; readonly state: string | null; readonly text: string | null }
export interface SignedDocument {
  readonly bytes: Uint8Array; readonly mediaType: string; readonly documentHash: string;
  readonly representation: FiscalRepresentation; readonly authority: AuthorityReference | null;
}
export interface VerificationReport { readonly valid: boolean; readonly failures: readonly string[] }

/** 3. Who signs or stamps, with what key, where? */
export interface DocumentSigner {
  readonly profile: string;                                             // e.g. 'zz-test-v1', for Chile a profile name set by M02
  sign(unsigned: UnsignedDocument, context: SignerContext): Promise<SignedDocument>;
  verify(signed: SignedDocument, expectedAssignment: NumberAssignment): Promise<VerificationReport>;
}

export interface DocumentRef {
  readonly legalEntityRef: string; readonly kind: DocumentKind; readonly typeCode: string;
  readonly series: string | null; readonly number: number;
}
export interface SubmissionItem { readonly ref: DocumentRef; readonly signingKey: string; readonly documentHash: string; readonly bytes: Uint8Array }
export interface SubmissionBatch { readonly batchKey: string; readonly items: readonly SubmissionItem[] }
export type SubmissionOutcome = 'accepted' | 'rejected' | 'failed' | 'in_doubt';
export type SubmissionErrorCode = 'DUPLICATE_FOLIO' | 'SII_IN_DOUBT' | 'SII_REJECTED' | 'SII_UNAVAILABLE' | 'DUPLICATE_SALE_KEY';
export interface AuthorityResult { readonly channel: string; readonly httpStatus: number | null; readonly body: unknown }
export interface InterpretedResult {
  readonly outcome: SubmissionOutcome; readonly errorCode: SubmissionErrorCode | null; readonly authority: AuthorityReference | null;
}
export type RetryDecision =
  | { readonly retry: true; readonly delaySeconds: number }
  | { readonly retry: false; readonly reason: 'terminal_outcome' | 'manual_queue' };

/** 4. What is sent, to whom, when, with what retry rules? Pure. */
export interface DocumentSubmitter {
  correlationId(ref: DocumentRef): string;                              // stable: same ref, same value, on every retry
  holdWindowSeconds(kind: DocumentKind): number;                        // default of the profile; tenant configuration may override
  plan(items: readonly SubmissionItem[]): readonly SubmissionBatch[];
  interpret(result: AuthorityResult): InterpretedResult;
  retry(attempt: number, outcome: SubmissionOutcome, errorCode: SubmissionErrorCode | null): RetryDecision;
}

export interface OfflineSituation {
  readonly kind: DocumentKind; readonly now: string; readonly lastSignatureAt: string | null; readonly lastTrustedTime: string | null;
  readonly maxClockSkewSeconds: number; readonly lease: Lease | null; readonly remaining: number;
  readonly cloudReachable: boolean; readonly secondsSinceCloudContact: number | null;
}
export type OfflineDecision =
  | { readonly mode: 'issue_now'; readonly constraints: readonly { readonly name: string; readonly value: string }[] }
  | { readonly mode: 'refuse'; readonly code: 'LEASE_EXPIRED' | 'LEASE_EXHAUSTED' | 'CLOCK_ANOMALY' | 'INSTANCE_UNAVAILABLE' };

/** 5. What can be issued with no connection? Pure. There is no 'defer' mode: no N2 (round 7). */
export interface OfflinePolicy { decide(situation: OfflineSituation): OfflineDecision }

export type CorrectionKind = 'withdraw_unsubmitted' | 'reverse_by_credit_note' | 'cancel_with_reason';
export interface CorrectionSituation {
  readonly kind: DocumentKind; readonly ref: DocumentRef; readonly submission: SubmissionStatusValue;
  readonly deliveredToCustomer: boolean; readonly cause: 'duplicate_for_sale' | 'customer_return' | 'issuing_error';
}
export interface CorrectionOption {
  readonly optionId: string;                                            // data of the profile, e.g. 'AN-1' and 'AN-2' in the Chile profile
  readonly kind: CorrectionKind; readonly approval: 'fiscal_administrator' | 'supervisor';
  readonly creditNoteKind: DocumentKind | null;
}

/** 6. How is a document reversed or corrected? Pure. */
export interface CorrectionPolicy {
  /** Must include every entry of STANDARD_CREDIT_NOTE_REASON_CODES (D8.1); a plug-in may add its own. */
  readonly reasonCodes: readonly { readonly code: string; readonly description: string }[];
  options(situation: CorrectionSituation): readonly CorrectionOption[];
  buildReference(original: DocumentRef & { readonly issuedAt: string }, option: CorrectionOption,
                 reasonCode: string, reasonText: string): CorrectionReference;
}

/** S-1 amendment A-15. Lives in src/credit-note-reasons.ts, exported from the package root. */
export const STANDARD_CREDIT_NOTE_REASON_CODES: readonly {
  readonly code: 'DEFECTIVE' | 'WRONG_ITEM' | 'CHANGED_MIND' | 'PRICE_ERROR' | 'OTHER'; readonly description: string }[];

export interface CountryPlugin {
  readonly countryCode: string;               // ISO 3166-1 alpha-2, or 'ZZ' for the test plug-in
  readonly profileVersion: string;            // semver of the profile
  readonly documentBuilder: DocumentBuilder;
  readonly numberingPolicy: NumberingPolicy;
  readonly documentSigner: DocumentSigner;
  readonly documentSubmitter: DocumentSubmitter;
  readonly offlinePolicy: OfflinePolicy;
  readonly correctionPolicy: CorrectionPolicy;
}
```

`SubmissionStatusValue` is the status enum of D4.7. The interfaces use only data types of this package.
Why these shapes: the roadmap and Document 3 name six questions; each interface answers one and takes plain
data in, so the instance engine (M05) composes them and a second country adds an implementation, not a rule
in the engine. Two limits are deliberate. First, there is no "pending stamping" result (Document 3 section
7.11 Mexico row): the sign response has only `signed` and `replayed`. A profile that needs deferral requires a
new response state, which is a major version (D11). Mexico is out of scope and this is the cost of not
building for it. Second, the Chile profile terms (CAF, folio, boleta, SII) appear only as example text, in the
Chile-named error codes (rows 19, 23 to 26), in the operation name `folioStatus` (the roadmap term) and in the `typeCode` examples.

### D8.1 Standard credit-note reason codes (S-1 amendment A-15)

`src/credit-note-reasons.ts` exports `STANDARD_CREDIT_NOTE_REASON_CODES`, a frozen array (`Object.freeze`) of five
entries in this order, the only runtime value of the plug-in area (no crypto, no IO, vendored with the rest of the set):

| `code` | `description` |
|---|---|
| `DEFECTIVE` | The goods or service were defective |
| `WRONG_ITEM` | The wrong item was sold or delivered |
| `CHANGED_MIND` | The customer changed their mind |
| `PRICE_ERROR` | The price charged was wrong |
| `OTHER` | Another reason; `reasonText` carries the detail |

Rules. (1) `CorrectionPolicy.reasonCodes` of every plug-in SHALL include these five codes (same `code` text; the
`description` may be translated by the plug-in but must be non-empty); a plug-in may list more codes. (2) The
plug-in conformance case FP-P13 fails a plug-in that omits one. (3) The `ZZ` test plug-in lists exactly these five
and no other. (4) The terminal reads the constant (P11 builds its return screen from it) and sends a code in
`reference.reasonCode`; the instance validates the code against its own plug-in, so a country-specific extra code is
possible only when the plug-in lists it. Each code fits the 16-character bound of `reasonCode` (the longest is
`CHANGED_MIND`, 12). Chile-specific meaning of a reason (for the credit note document) is data of the Chile profile
(M02), UNCONFIRMED against the SII, and is not asserted here.

## D9. Test signer (`packages/test-signer`, requirement 2.9)

1. `createTestSigner(options)` returns `{ port: FiscalPort, handler, control, plugin }`. `plugin` is the `ZZ`
   `CountryPlugin` (`countryCode: "ZZ"`, `profileVersion: "1.0.0"`, `DocumentSigner.profile: "zz-test-v1"`). Its
   `correctionPolicy.reasonCodes` is exactly `STANDARD_CREDIT_NOTE_REASON_CODES` (D8.1): the five codes and no other.
   `handler` is a transport-neutral HTTP handler `(request: { method, path, headers, body: string }) =>
   Promise<{ status, headers, body: string }>` that implements the binding of D4 and D7.3, so the suite can
   run the signer through `createHttpFiscalPort` with an in-memory `fetch`.
2. Options (all defaulted): `clock: () => string` (default: a counter clock starting at
   `2026-01-01T00:00:00.000Z` and advancing 1 second per call, so output is repeatable), `instanceId`
   (default `test-signer-1`), `startLease` (`{ first: 1, last: 1000000, expiresAt: "2099-12-31T23:59:59.000Z" }`
   per kind), `limits`, `faults`, `kind` (`"test"`, fixed).
3. Determinism: the same ordered calls and options give byte-identical responses. Number: `lease.first` then +1.
   `series`: `"TEST"`. `typeCode`: `"T-RCP"`, `"T-INV"`, `"T-CRN"`. `environment`: `"test"`. The "signature" is
   `sha256Hex("ZZ-NON-FISCAL-TEST|" + kind + "|" + number + "|" + payloadHash)`. This is a hash of public
   values, not a signature: there is no key, no secret and no certificate anywhere in the package, and it can
   be recomputed by anyone. The signed bytes are the canonical JSON of `{ nonFiscal: true, marker:
   "ZZ-NON-FISCAL-TEST", kind, series, number, issuedAt, payloadHash, signature }`.
4. Non-fiscal marking, five places, all required: `nonFiscal: true` in every response; `instance.kind:
   "test"`; `environment: "test"`; series `TEST` and type codes starting `T-`; `representation.printLines`
   begins with `{ label: "NON-FISCAL", value: "TEST DOCUMENT - NOT VALID FOR TAX PURPOSES" }` and
   `verificationText` equals the value of that line. The barcode is `{ format: "text", encoding: "utf8",
   data: "ZZ-NON-FISCAL-TEST:" + signature }`.
5. Production guard: (a) the clients of production code paths reject a response with `nonFiscal: true` or
   `instance.kind: "test"` when configured with a fiscal environment: `assertFiscalGrade(response)` is exported
   by `@cc-suit/fiscal-port` and returns `NON_FISCAL_DOCUMENT`; P24 calls it in production configuration;
   (b) the MFL local and cloud instances never import `@cc-suit/test-signer` (dependency test in M05 to M07,
   and a task in this change that adds the rule to the MFL lint boundaries); (c) the POS production terminal
   bundle contains no `test-signer` module (P24 bundle test; this change states the requirement).
6. Faults: `control.script(fault)` queues faults, each `{ operation, code, times, details? }` where `code` is any
   catalogue code with origin `instance`, plus `NO_INSTANCE`, `REQUEST_TIMEOUT` and `TRANSPORT_ERROR` which
   the signer emits through the port (not through the HTTP handler) and `dropResponseAfterCommit`
   (`{ operation: "sign", times }`): the call commits (number consumed, key stored) and the port returns
   `REQUEST_TIMEOUT`. That last fault is how P24 and P25 test in-doubt handling (risk R-2) without a real
   network. Through the HTTP handler the same fault makes the handler reject (a dropped connection) and
   `createHttpFiscalPort` returns `TRANSPORT_ERROR`; both codes carry `retryHint: "consult_first"`.
7. Control hooks (D10.2) are implemented by `control`, and are available only on the object returned by
   `createTestSigner`. The `handler` exposes no control route.
8. Totals: the test signer checks D4.2 (five equalities) and echoes `totals` from the stored document. POS
   tests (P01, P10, criterion 4, risk R-10) compare their domain total with the echoed `document.totals.total`.

## D10. Conformance suite (`packages/fiscal-port/conformance`)

### D10.1 Shape

The suite is runner-neutral (POS uses Vitest for the app and Jest for services, MFL uses Jest).

```ts
export type Capability = 'base' | 'lease' | 'clock' | 'limits' | 'scope' | 'revocation'
  | 'registry-check' | 'outbox-control' | 'http-binding' | 'deterministic';
export interface ConformanceTarget {
  readonly name: string;                              // 'test-signer', 'test-signer-http', 'mfl-local', 'mfl-cloud'
  readonly kind: InstanceKind;
  readonly port: FiscalPort;                          // wrapped by the harness: every response is schema-validated
  readonly control: ConformanceControl;               // test-build hooks, never a production route
  readonly capabilities: ReadonlySet<Capability>;     // 'base' is mandatory
  readonly httpHandler?: HttpHandler;                 // present when 'http-binding' is declared
  readonly sha256Hex: (text: string) => string;       // injected, the suite imports no crypto
  reset(): Promise<void>;                             // fresh state: counters, keys, leases, clock
  close(): Promise<void>;
}
export type HttpHandler = (request: { method: string; path: string; headers: Record<string, string>; body: string })
  => Promise<{ status: number; headers: Record<string, string>; body: string }>;
export interface ConformanceCase { readonly id: string; readonly title: string; readonly requires: readonly Capability[]; run(target: ConformanceTarget): Promise<void> }
export function listCases(): readonly ConformanceCase[];
export function registerConformance(target: () => Promise<ConformanceTarget>,
  api: { describe: (n: string, f: () => void) => void; it: (n: string, f: () => Promise<void>) => void }): void;
```

A case whose `requires` is not a subset of `target.capabilities` is reported as skipped with its reason. A
skip of a case required for the target's kind (table D10.3) is a failure of `registerConformance`.

### D10.2 `ConformanceControl`

`setClock(iso)`, `advanceClock(seconds)`, `setLease(kind, { first, last, expiresAt } | null)`,
`expireLease(kind)`, `exhaustLease(kind)`, `renewLease(kind, { first, last, expiresAt })`, `setLowThreshold(n)`,
`setLimits({ maxAmount?, maxPerMinute?, allowedKinds? })`, `revokeInstance()`, `useCredential('valid'|'none'|
'other_scope')`, `seedRegistry(signingKey, elsewhere)`, `setRegistry('up'|'down')`, `setFailClosed(boolean)`,
`seedOtherTerminalDocument(signingKey, kind)`, `advanceSubmission(signingKey, status, lastErrorCode?)`.
Each hook is optional; a target declares the matching capability only if it implements the hooks of that
capability (`lease`: lease hooks and `setLowThreshold`; `clock`: clock hooks; `limits`: `setLimits`;
`scope`: `useCredential`, `seedOtherTerminalDocument`; `revocation`: `revokeInstance`; `registry-check`:
registry hooks; `outbox-control`: `advanceSubmission`). MFL implements `ConformanceControl` in a test-only
module that writes to the instance's own store, not through its API.

### D10.3 Cases

63 port cases. `S` sign, `C` consult, `F` folio status, `R` reconcile, `U` submission status, `X` cross-cutting.

| Id | Behaviour asserted | Requires |
|---|---|---|
| FP-S01 | A valid receipt returns `signed`, `number >= 1`, response valid against schema, `nonFiscal` boolean present | base |
| FP-S02 | 50 sequential signs with distinct keys return 50 distinct, strictly increasing numbers | base |
| FP-S03 | Same key and payload twice: second is `replayed`, byte-equal `document`, same number, next new key gets number + 1 (counter not advanced by replay) | base |
| FP-S04 | Same key, changed payload: `KEY_REUSED_DIFFERENT_PAYLOAD` with both hashes in details; next new key gets last number + 1 | base |
| FP-S05 | 20 concurrent signs with one key: all succeed, one number, 19 `replayed` or equal | base |
| FP-S06 | 50 concurrent signs with distinct keys: 50 distinct numbers, all inside the lease from `folioStatus` | base |
| FP-S07 | Request missing `document.lines`: `VALIDATION_ERROR` with a violation at `/document/lines`, no number consumed | base |
| FP-S08 | Request with an unknown property: `VALIDATION_ERROR`, no number consumed | base |
| FP-S09 | Declared total off by one unit: `TOTALS_MISMATCH` with `check`, `declared`, `computed`; one case per check 1 to 5 | base |
| FP-S10 | Invoice with `receiver: null`: `VALIDATION_ERROR` at `/document/receiver` | base |
| FP-S11 | Credit note with `reference: null`: `VALIDATION_ERROR` at `/document/reference` | base |
| FP-S12 | `apiVersion: "2"`: `UNSUPPORTED_API_VERSION` with `supportedVersions` containing `"1"` | base |
| FP-S13 | `payloadHash` equals `payloadHashOf(document, sha256)` computed by the test | base |
| FP-S14 | `instance.kind` equals `target.kind`; `nonFiscal` is `true` if and only if kind is `test`; `instance.portVersion` has major 1 | base |
| FP-S15 | After `expireLease`: `LEASE_EXPIRED` (`other_instance`), no number consumed | lease |
| FP-S16 | After `exhaustLease`: `LEASE_EXHAUSTED`, no number consumed | lease |
| FP-S17 | After expiry then `renewLease` with a new range: signing resumes, the new number is inside the new range and never equals a number issued before | lease |
| FP-S18 | Every number issued in 30 signs lies inside the `[first, last]` of `folioStatus.lease` | lease |
| FP-S19 | After `setClock` earlier than the last signature: `CLOCK_ANOMALY` with reason `earlier_than_last_signature` | clock |
| FP-S20 | With `maxAmount` below the total: `LIMIT_AMOUNT_EXCEEDED` with `limit` and `requested` | limits |
| FP-S21 | With `maxPerMinute: 2`: third sign in the same minute is `RATE_LIMITED` with `retryAfterSeconds` | limits |
| FP-S22 | With `allowedKinds: ["receipt"]`: an invoice is `DOCUMENT_KIND_NOT_ALLOWED` | limits |
| FP-S23 | After `revokeInstance`: `INSTANCE_REVOKED` | revocation |
| FP-S24 | With `useCredential('other_scope')`: `SCOPE_VIOLATION`, and the message does not name any tenant, store or terminal | scope |
| FP-S25 | After `seedRegistry(key, elsewhere)`: `KEY_SIGNED_ELSEWHERE` with the seeded details, no number consumed | registry-check |
| FP-S26 | Registry down, `inDoubt: false`: signs with `registryCheck: "unchecked"` | registry-check |
| FP-S27 | Registry down, `inDoubt: true`, fail-closed on: `REGISTRY_UNREACHABLE`, no number consumed | registry-check |
| FP-S28 | Registry up and key unknown: signs with `registryCheck: "checked"` | registry-check |
| FP-C01 | After a sign, `consult` returns `signed` with the same `payloadHash` and an equal `document` | base |
| FP-C02 | `consult` of an unknown key returns `not_found` | base |
| FP-C03 | `consult` does not change `folioStatus.used` or `nextNumber` | base |
| FP-C04 | After `seedRegistry`, `consult` returns `known_elsewhere` with the seeded details | registry-check |
| FP-C05 | With an expired lease `consult` of a signed key still returns `signed` | lease |
| FP-F01 | Fresh target: `leaseState: active`, `used: 0`, `available` equals `last - first + 1`, `nextNumber` equals `first` | base |
| FP-F02 | After 5 signs `used` is 5, `available` fell by 5, `nextNumber` advanced by 5 | base |
| FP-F03 | Signing receipts does not change the numbering of invoices (kinds are independent) | base |
| FP-F04 | `setLease(kind, null)`: `leaseState: none`, `lease: null`, `available: 0`, `nextNumber: null` | lease |
| FP-F05 | Expired lease: `leaseState: expired`, `available: 0`, `nextNumber: null` | lease |
| FP-F06 | `lowBalance` is `false` above the threshold and `true` below it | lease |
| FP-R01 | Entries with state `answered` and matching hash and number give `match`; `in_doubt` entries signed on the instance give `signed_on_instance` with the number | base |
| FP-R02 | An entry for a key the instance never saw gives `missing_on_instance` | base |
| FP-R03 | An entry with another payload hash gives `payload_mismatch` | base |
| FP-R04 | An entry with another number gives `number_mismatch` | base |
| FP-R05 | `complete: true` and a document signed in the window but absent from `entries` appears in `instanceOnly` | base |
| FP-R06 | The same request with `complete: false` gives `instanceOnly: []` | base |
| FP-R07 | 501 entries: `VALIDATION_ERROR` | base |
| FP-R08 | After `seedOtherTerminalDocument`, `instanceOnly` never contains it | scope |
| FP-R09 | `reconcile` leaves `folioStatus` unchanged | base |
| FP-U01 | After a sign, `submissionStatus` gives `queued`, `attempts: 0`, the number | base |
| FP-U02 | An unknown key gives `not_found` with null fields and `attempts: 0` | base |
| FP-U03 | After `advanceSubmission(key, "accepted")` the status is `accepted` | outbox-control |
| FP-U04 | After `advanceSubmission(key, "rejected", "SII_REJECTED")`: `lastError.code` is `SII_REJECTED` | outbox-control |
| FP-U05 | After `advanceSubmission(key, "in_doubt", "SII_IN_DOUBT")`: status `in_doubt`, `lastError.code` `SII_IN_DOUBT`, and a later sign of the same key is `replayed` (no new document) | outbox-control |
| FP-U06 | After `advanceSubmission(key, "retrying", "DUPLICATE_FOLIO")`: `lastError.code` is `DUPLICATE_FOLIO` | outbox-control |
| FP-U07 | 101 keys: `VALIDATION_ERROR` | base |
| FP-U08 | After `advanceSubmission(key, "held", "DUPLICATE_SALE_KEY")`: status `held`, `lastError.code` `DUPLICATE_SALE_KEY` | outbox-control |
| FP-X01 | Sweep: every response of every case above validated against its schema; every error code is in the catalogue with the catalogued HTTP status and `retryHint`; no error message contains the request's receiver name or tax id | base |
| FP-X02 | No response of the cases contains `PRIVATE KEY`, `BEGIN CERTIFICATE`, `<RSASK>`, `<CAF`, `password` (case-insensitive) | base |
| FP-X03 | The `FiscalPort` object of the target has exactly the five methods; an HTTP call to `/fiscal/v1/export-certificate` gives `UNKNOWN_OPERATION` 404 | http-binding |
| FP-X04 | `X-Fiscal-Port-Version` header equals `instance.portVersion`, major 1 | http-binding |
| FP-X05 | Two fresh targets given the same script of 20 calls return byte-identical transcripts | deterministic |
| FP-X06 | A body above 262,144 bytes gives `PAYLOAD_TOO_LARGE` 413 | http-binding |
| FP-X07 | With `useCredential('none')` every operation gives `UNAUTHENTICATED` 401 | scope |

Counts by `requires`: base 33, lease 8, clock 1, limits 3, scope 3, revocation 1, registry-check 5,
outbox-control 5, http-binding 3, deterministic 1. Total 63. Ids FP-S01 to FP-S28 (28), FP-C01 to FP-C05
(5), FP-F01 to FP-F06 (6), FP-R01 to FP-R09 (9), FP-U01 to FP-U08 (8), FP-X01 to FP-X07 (7).

Which targets must pass what:

| Target | Required capabilities (all cases requiring only these must pass) | Built by |
|---|---|---|
| `test-signer` (in process) | all except `http-binding` (60 cases run, FP-X03, FP-X04 and FP-X06 skipped) | this change |
| `test-signer-http` (through `createHttpFiscalPort` and the handler) | all ten (63 cases) | this change |
| `mfl-local` | base, lease, clock, limits, scope, revocation, outbox-control, http-binding | M05, M06, M09 |
| `mfl-cloud` | the same as `mfl-local` plus registry-check | M07, M10 |
| `mfl-standby` (future) | the same as `mfl-cloud` | M08 |

`deterministic` is required of the test signer only (a real instance has real clocks).

### D10.4 Plug-in conformance (13 cases)

`runPluginConformance(plugin: CountryPlugin, support: PluginSupport)` where `PluginSupport` provides sample
drafts per kind, a deterministic `KeyAccess` factory and a `sha256Hex`. It is a separate entry point because
the test signer is not a plug-in and a plug-in has no port.

| Id | Behaviour asserted |
|---|---|
| FP-P01 | `countryCode` matches `^[A-Z]{2}$`, `profileVersion` is semver, all six components present |
| FP-P02 | `documentBuilder.kinds` is non-empty, kinds unique, `typeCode` unique, `maxLines` from 1 to 1000 |
| FP-P03 | `validate` is deterministic: 100 calls on each sample draft return equal results; a draft violating D4.2 returns a violation per broken check |
| FP-P04 | `build` is deterministic: same draft, assignment and time give equal bytes |
| FP-P05 | Numbering property: 1,000 seeded random sets of non-overlapping leases, driven through `next` until exhaustion, never produce a duplicate number or a number outside its lease, and `checkLeaseSet` returns no violation. A set with one overlap makes `checkLeaseSet` return a violation (mutation case) |
| FP-P06 | `next` returns `LEASE_EXPIRED` at or after `expiresAt` and `LEASE_EXHAUSTED` after `last`, and never decreases `lastAssigned` |
| FP-P07 | `offlinePolicy.decide` refuses with `LEASE_EXPIRED` on an expired lease and with `CLOCK_ANOMALY` when `now` is before `lastSignatureAt`, issues with an active lease, and never returns a mode other than `issue_now` or `refuse` |
| FP-P08 | `documentSigner.sign` then `verify` is valid; changing one byte makes `verify` invalid |
| FP-P09 | The signed bytes and representation contain none of the markers of FP-X02 |
| FP-P10 | `correlationId` is equal for equal refs and different for different numbers, 1,000 refs, no collision |
| FP-P11 | `interpret` of an unrecognised authority result returns `in_doubt`, never `failed` or `rejected`; `retry` never returns `retry: true` for `rejected` |
| FP-P12 | `correctionPolicy.options` never offers `withdraw_unsubmitted` when `submission` is `sent`, `accepted` or `in_doubt`; offers `reverse_by_credit_note` (or cancel) for a submitted document; `buildReference` returns all `CorrectionReference` fields |
| FP-P13 | `correctionPolicy.reasonCodes` includes every `code` of `STANDARD_CREDIT_NOTE_REASON_CODES` (`DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`), has no duplicate `code`, every `description` is non-empty and every `code` is 1 to 16 characters; `buildReference` accepts each of the five codes (S-1 amendment A-15) |

### D10.5 Mutants (the suite must have teeth)

`packages/test-signer/mutants/` exports 10 mutated test signers. A test runs the suite against each and
expects that the listed case fails (and that the unmutated signer passes the same case).

| Mutant | Break | Case that must fail |
|---|---|---|
| `duplicate-number-concurrent` | two concurrent distinct keys get the same number | FP-S06 |
| `replay-advances-counter` | a replay consumes a number | FP-S03 |
| `ignore-payload-mismatch` | same key with another payload returns the old document | FP-S04 |
| `consume-number-on-validation-error` | a rejected request still advances the counter | FP-S07 |
| `ignore-lease-expiry` | signs after expiry | FP-S15 |
| `wrong-payload-hash` | hashes the document without sorting keys | FP-S13 |
| `leak-key-marker` | the signed view contains `PRIVATE KEY` | FP-X02 |
| `wall-clock-timestamp` | uses `Date.now()` instead of the injected clock | FP-X05 |
| `reconcile-other-terminal` | `instanceOnly` lists another terminal's document | FP-R08 |
| `number-outside-lease` | wraps to 1 after `last` instead of `LEASE_EXHAUSTED` | FP-S18 |

## D11. Versioning and compatibility (risk R-4)

Contract version `MAJOR.MINOR.PATCH`, equal to the `fiscal-port` package version and to the tag
`fiscal-port-vMAJOR.MINOR.PATCH` in `CC_SUIT_MFL`. The wire carries only the major (`apiVersion`). The response
header `X-Fiscal-Port-Version` and `instance.portVersion` carry the full version.

| Change | Level | Rules |
|---|---|---|
| Rename or remove a field, change a type or a pattern, add a required request field, add an optional request field, add a value to a closed enum, change the meaning of an error code or of `retryHint`, change canonical JSON, the hash rule, a route, an HTTP status of the catalogue, or a plug-in interface method signature | MAJOR | New `apiVersion`. The old major keeps working during a compatibility window |
| Add an optional response field, add an error code (consumers treat unknown codes by `retryHint` and HTTP class), add a submission code, add an optional capability or operation (new route, new capability tag), add a conformance case that requires a new capability | MINOR | Existing cases never change or disappear |
| Documentation, examples, a conformance case that asserts behaviour already normative, a fix of the test signer that makes it match this spec | PATCH | The vendor manifest changes, so a copy commit is still needed |

Why request fields cannot be added in a minor: requests are closed schemas and an instance at minor N-1 would
reject a request that a terminal at minor N built with the new field, the exact skew R-4 describes.

Compatibility window: an instance serves the current major and the previous major while a previous major
exists (v1 has none). The window length is a configuration value of the instance, not a number of this
contract (OQ-FP-1). Negotiation: the terminal sends the major it speaks; an instance that does not serve it
answers `UNSUPPORTED_API_VERSION` with `supportedVersions`; the client picks the highest value it knows,
and if none, signals "update required" and keeps the cart suspendable (P24). A terminal at minor N may talk
to an instance at minor N-1 or N+1 in the same major: it ignores unknown response fields and uses only
fields of its own minor.

Frozen release rule: `RELEASES.json` maps released versions to the SHA-256 of `CONTRACT_MANIFEST.sha256`. The
check `check-fiscal-port-frozen.mjs` fails when the version in `CONTRACT.json` is in `RELEASES.json` and the
manifest digest differs (a released file was edited), when a released version is removed or changed, when a
version is lowered, or when files changed with no new entry in `CHANGELOG.md` for a higher version.

## D12. Vendoring into CC_SUIT_POS

Rules of architecture.md D-3 apply (copy, per-file hash manifest, drift check in `verify`, no lane edits
`vendor/**`). This change specifies the provider side and the properties the POS check must have.

1. **Vendor set**: `vendor-files.json` lists, relative to the MFL repo root, every file copied. It contains
   all of `packages/fiscal-port` (including `CONTRACT_MANIFEST.sha256`) and all of `packages/test-signer`,
   in both cases except `tests/**`, `node_modules/**` and `dist/**`. Since S-1 review this includes
   `packages/fiscal-port/terminal-api/terminal-api.v1.json`, the 7 terminal-facing operations of E7b
   (`x-terminal-facing`), generated by E7b `scripts/extract-terminal-api.mjs`; it travels as
   `vendor/fiscal-port/fiscal-port/terminal-api/` with no new alias and no second manifest. `CONTRACT.json` gets
   `terminalApi: { version, operations: 7 }`. The `1.0.0` entry and the tag come after E7b is merged (the lane
   order is E6, E7, E7b and the release is the last step of wave 0).
2. **Export**: `node scripts/export-fiscal-port.mjs --out <dir>` writes the vendor set to
   `<dir>/fiscal-port/**` and `<dir>/test-signer/**` (same relative layout without the `packages/` prefix),
   plus `<dir>/VENDOR_MANIFEST.sha256` and `<dir>/VENDOR_SOURCE.json` (`{ contract, version, tag, files }`,
   no commit id and no date, so the copy is reproducible). `--check <dir>` exits 1 if `<dir>` differs from the
   current sources in any file, any extra file or any manifest line.
3. **Manifest format** (same as `SHARED_MANIFEST.sha256` of K9): one line per file, `<64 hex sha256>` two
   spaces `<path relative to the vendor root, forward slashes>`, sorted by path in byte order, LF line ends,
   one final LF, no other lines. `VENDOR_MANIFEST.sha256` does not list itself.
4. **Verifier travelling with the copy**: `fiscal-port/tools/verify-manifest.mjs <vendor-root> [--source
   <mfl-root>]` uses only Node built-ins. Without `--source` it checks that every file of the folder matches
   its manifest line and that no file is missing or extra. With `--source` it also recomputes the manifest
   from the MFL checkout and requires equality. Exit codes: 0 equal, 1 drift (it prints each path and the two
   hashes), 2 usage error. A missing `--source` directory is the caller's decision (warning in `verify`, error
   in the Phase 2 acceptance run, architecture.md D-3 rule 2).
5. **What POS must wire (owned by E3, lane 0A)**: `scripts/check-vendor-drift.sh` calls the verifier for
   `vendor/fiscal-port` with `--source ../CC_SUIT_MFL` when the sibling exists; a test fails if a file under
   `vendor/fiscal-port` changes while `VENDOR_MANIFEST.sha256` does not; POS runs
   `vendor/fiscal-port/fiscal-port/conformance` against `vendor/fiscal-port/test-signer` in its own pipeline
   (so a copy that no longer passes is caught on the POS side).
6. **Release and copy sequence** (orchestrator): in MFL, `verify` green, entry added to `RELEASES.json` and
   `CHANGELOG.md`, tag `fiscal-port-v1.0.0`; then `export-fiscal-port.mjs --out ../CC_SUIT_POS/vendor/fiscal-port`;
   one commit in POS named `chore(vendor): fiscal-port v1.0.0`; POS `verify` green with the sibling present.
7. **Terminal-bundle rule**: `vendor/fiscal-port/test-signer` may be imported by tests and by development
   wiring only. Requirement stated here, enforced in P24 (lint and bundle test).

## D13. Risks and where they are guarded

| Risk | Guard in this change |
|---|---|
| R-1 folio duplication | FP-S02, FP-S06, FP-S17, FP-S18, FP-P05 (with the overlap mutation) and the mutants `duplicate-number-concurrent`, `number-outside-lease`. The 50,000-request run stays in M08 and P23 |
| R-2 two documents for one sale | FP-S03, FP-S04, FP-S05, FP-S25 to FP-S28, FP-U05, FP-U08, test-signer fault `dropResponseAfterCommit`. The fault matrix stays in M10 and P25 |
| R-4 version skew | D11, FP-S12, FP-X04, the manifest and drift check (D12), the POS-side conformance run |
| R-5 key material on a terminal | The vendor set has no key type and no crypto (task 9.2 scans it), FP-X02, FP-P09, mutant `leak-key-marker` |
| R-10 total mismatch | D4.2 checks, FP-S09, test signer echoes `totals` for the POS comparison |

## Assumptions

- A-1. Round 7 decisions (Docker with Node and Express for the local instance, Serverless 3 for the cloud
  instance, no N2, Mexico out of scope) are binding. The port is transport-neutral so neither runtime matters.
- A-2. `architecture.md` says the test signer "recomputes totals independently from the vendored library"
  (risk R-10). `CC_SUIT_MFL` has no dependency on `pos-domain` (it is vendored into POS only), so the signer
  checks the five exact equalities of D4.2 and echoes the computed totals, and the line-level recomputation
  against `pos-domain` is a POS test (P01, P10) that compares its total with the echo. This narrows the
  architecture sentence and is reported. **Accepted by the S-1 review**; P01 and P10 must carry the POS-side comparison with the vendored domain library as a scenario.
- A-3. `signingKey` alphabet and length (16 to 128 characters of `[A-Za-z0-9._:-]`) hold any sensible encoding of
  (terminal id, sequence, UUID): a UUID is 36 characters and a terminal id and sequence fit in the rest.
- A-4. `document.kind` values `receipt`, `invoice`, `credit_note` cover checkout needs of Phase 2 (Document 1,
  Q9: boleta, factura, nota de credito at checkout). The Chile type codes behind them are M02's catalogue.
  A debit note and a delivery guide are not in v1; adding a kind is a major change (closed enum).
- A-5. All Chile tax and SII statements are UNCONFIRMED unless cited. The port states none of them. The numbers
  `1000` lines, `500` reconcile entries, `100` status keys and `262,144` bytes are port ceilings chosen for
  bounded work, labelled placeholders to be revisited with the P23 load numbers (OQ-FP-3). They are not tax
  rules.
- A-6. `docs/pos-platform/04-roadmap.md` row 2S.9 still says N0, N1 and N2. This change follows architecture.md
  (N2 removed) and the doc update list of that file, item 1.

## Open questions

| Id | Question | Default taken |
|---|---|---|
| OQ-FP-1 | Length of the compatibility window for two majors | Instance configuration, no value in the contract. v1 has one major |
| OQ-FP-2 | Is `signingKey` the sale idempotency key verbatim or a hash of it | Opaque to the port. The derivation is a `pos-core` function (architecture.md, "Notes for the spec writer", item 3) |
| OQ-FP-3 | Port ceilings (1000 lines, 500 and 100 batch sizes, 256 KiB) | Placeholders of A-5 |
| OQ-FP-4 | Retention of key records on an instance | The port requires "not shorter than the terminal in-doubt window". M05 sets the value |
| OQ-FP-5 | Whether a debit note or delivery guide must be issued at checkout | Not in v1 (A-4). Q9 answered only boleta, factura, nota de credito |
| OQ-FP-6 | Whether `receipt` needs a receiver for any Chile case | `requiresReceiver: false` for receipt in the test plug-in. M02 decides for Chile (UNCONFIRMED) |

## Needed but not in an S-1 contract (reported, not added)

1. A way to fetch a document held by another instance or by the central outbox after `KEY_SIGNED_ELSEWHERE`
   (Document 3 section 7.6.3 layer 3). Port v1 gives the instance id and the number, and the terminal can call
   `consult` on that instance if it can reach it. A central retrieval route belongs to E7b or M10.
2. A health or version probe route for failover decisions and for the "update required" display. Not in the
   five operations of Document 3 section 7.2. `UNSUPPORTED_API_VERSION` carries `supportedVersions` as the
   only negotiation channel.
3. Device registration with a one-time code (E1 for the credential, M06 for the route).
4. The tenant configuration of fail-closed (M-4) and of the hold window: the port reads the effect
   (`REGISTRY_UNREACHABLE`) and not the setting.
5. `ai-specs/agents/cc-mfl-agent.md` and the `CLAUDE.md` of `CC_SUIT_MFL` (architecture.md, manifest proposal).

## Lane gate notes (2026-12-09, lane 0B)

- The READMEs of `packages/fiscal-port` and `packages/test-signer` were written at the gate (they were E6 stubs); they are part of the vendor set, so `CONTRACT_MANIFEST.sha256` was regenerated with `npm run contract:manifest -w @cc-suit/fiscal-port` and `check:frozen` passes before the release.
- Curl against the test-signer handler (a throw-away Node server over `handler`): `sign` signed then `replayed`, a changed quantity gave 409 `KEY_REUSED_DIFFERENT_PAYLOAD`, `apiVersion` "2" gave 426, a 262,200-byte body gave 413, `GET` gave 405 with `allow: POST`, `export-certificate` gave 404 `UNKNOWN_OPERATION`, and the four read operations gave 200. Schema validation of each answer is covered by the conformance suite over the `test-signer-http` target, not repeated with curl.
