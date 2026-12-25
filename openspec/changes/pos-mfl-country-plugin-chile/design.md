# Design: MFL Chile country plug-in (M02)

## Context

E7 D8 defines six pure interfaces and `CountryPlugin`; the engine (M05) calls them. The bridge (K8, frozen) takes a `SignDocumentPayload` in whole pesos with issuer, receiver, totals, lines, resolution and CAF, signs the document with the SHA-1 profile and returns the signed bytes plus print fields; envelope signing and dispatch are separate operations that read the certificate from the bridge's own secret store. M01 supplies the signing function. This change maps between the two worlds.

## Goals / Non-Goals

**Goals**: Chilean behaviour behind six interfaces; the same conformance as the test plug-in; no tax rate and no legal rule hard-coded; bytes verified by the library's three checks.
**Non-Goals**: engine, numbering ledger, CAF import, envelope, dispatch; any country but Chile.

## Decisions

### D1. Data tables, not code (`src/profile/*.json`)

| File | Content | Status |
|---|---|---|
| `kinds.json` | `receipt` to `39`, `invoice` to `33`, `credit_note` to `61`; `requiresReceiver` false, true, true; `requiresReference` false, false, true; `maxLines` 1000 for all three | codes from `../DTE-SII-BRIDGE/src/models/document.model.ts` (`BOLETA_TYPES`, `DTE_TYPES`); UNCONFIRMED against an SII page; 1000 is the port ceiling, SII limits per type not sourced |
| `taxcodes.json` | `taxCode` `IVA` is affected, `EXENTO` is exempt | product convention for the draft; the plug-in asserts **no rate** (the bridge has none either: `totals.ts` header) |
| `receipt-defaults.json` | anonymous receiver `{ taxId, name }`, `indicadorServicio` `3` | the value 3 is quoted from `document-validation.ts` line 366 ("the superseded service always sent 3"); the anonymous receiver value is a placeholder configured per deployment (OQ-M02-2), UNCONFIRMED |
| `retry.json` | `initialDelaySeconds` 60, `backoffMultiplierPercent` 200, `maxDelaySeconds` 3600, `maxAttempts` 20 | placeholders inside the E7b `OutboxSettings.retry` ranges (1 to 3,600; 100 to 1,000; 1 to 86,400; 1 to 1,000) |
| `hold.json` | `holdWindowSeconds` 3600 for every kind | placeholder (OQ-M02-4); the tenant overrides it through E7b `putOutboxSettings` |
| `corrections.json` | eight reason codes (the five standard codes of A-15 plus `duplicate_sale`, `customer_return`, `issuing_error`), each mapped to a bridge `ReferencePayload.codigo`, and the two options (D6) | legal form UNCONFIRMED (OQ-5, OQ-17); the mapping of the five standard codes to `codigo` UNCONFIRMED (D6) |
| `sii-status-map.json` | `{}` | OQ-M02-6: the bridge documents `estado` values only by example; no mapping is invented |
| `offline.json` | `submissionDeadlineDays` 30, `maxOfflineSeconds` null | 30 is the user's round 3 "about one month", a configurable value and not a rule |

Retry table recomputed from `retry.json`: delays 60, 120, 240, 480, 960, 1,920, then 3,840 capped to 3,600; attempts 1 to 6 sum to 3,780 s and attempts 7 to 19 are 13 x 3,600 = 46,800 s, so the delays total 50,580 s (14 h 3 min). Attempt 20 is the last: after it `retry` answers `retry: false, reason: 'manual_queue'`.

### D2. Builder: draft to unsigned payload, issuer joined at signing

`DocumentBuilder.build(draft, assignment, issuedAt)` has no legal entity (E7 D8). So `UnsignedDocument.bytes` is the canonical JSON (E7 D5 rule) of a `ChilePayload` holding everything the draft decides: `tipoDTE`, `folio`, `fechaEmision`, `receptor`, `totales`, `detalles`, `referencias`, plus `formaPago`/`indicadorServicio` defaults. `mediaType` is `application/vnd.cc-suit.cl-payload+json`. The signer completes it with the issuer (`emisor`), the resolution and the CAF, which need `legalEntityRef`, the environment and the key handle. Issuer data comes from an injected `IssuerDirectory` (`issuerOf(legalEntityRef, environment): Promise<ChileIssuer>`), an interface **inside** `country-cl` created by `createChilePlugin({ issuerDirectory, ... })`. Resolved by S-1 amendment A-18: the bridge payload needs `giro`, `acteco`, `comuna`, the branch code (`codigoSucursalSii`) and `resolucion` (number and date), and E7b `LegalEntity` now carries them as `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber` and `resolutionDate` next to `taxId`, `legalName`, `tradeName` and `address`. The E7b spec update request of the earlier draft (OQ-M02-1) is withdrawn. The real `IssuerDirectory` adapter is a pure mapping from the E7b `LegalEntity` schema (read model of fiscal-config, `getLegalEntity`) to `ChileIssuer`: `giro`, `acteco`, `comuna`, `branchCode` to `codigoSucursalSii`, `resolutionNumber` and `resolutionDate` to `resolucion.numeroResolucion` and `resolucion.fechaResolucion` (`acteco` strings become the numbers of the bridge type); `taxId`, `legalName` and `address` to the rest. The port `IssuerDirectory` stays as the testing seam (tests use a fake that returns the same shape); the adapter is the real implementation and has its own test over an E7b `getLegalEntity.success` example. How a `LegalEntity` reaches an instance (instance configuration or a provisioning read) is outside this change (M05, M06, M07); the adapter takes the entity as a parameter. A missing field is not silently defaulted: whether the SII requires each of the six fields is UNCONFIRMED. Fallback: the members stay optional in the E7b schema, and `issuerOf` refuses a `null` or empty member the payload needs (`giro`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`, and `acteco` when empty) with the port error `VALIDATION_ERROR` and `details.field` naming the E7b member, so `sign` rejects before any material request. The Chile bind rule of E7b (`giro`, `comuna`, `resolutionNumber`, `resolutionDate` required before `bindStoreToLegalEntity`) means an entity bound to a store already has four of them; `branchCode` and `acteco` are checked here only.

Amount mapping. The bridge takes integer pesos. The draft carries `Decimal` strings. Rule `clp_whole_pesos`: every `unitPrice`, `discount`, `lineTotal`, `totals.*` and `taxBreakdown[].base|amount` must have a zero fraction; otherwise `validate` returns a violation at its JSON Pointer. `quantity` may have decimals (weighed goods) and is passed as a number only after a check that it is exactly representable (at most 6 decimals, E7 `Decimal`).

Totals mapping (recomputed from `totals.ts`): for a receipt (`taxMode` inclusive) `montoTotal = sum(lineTotal)`, `montoExento = sum(lines with taxCode EXENTO)`, `montoNeto + iva = sum(other lines)`; for an invoice or credit note (`taxMode` exclusive) `montoNeto = sum(affected lines)`, `montoExento = sum(exempt lines)`, `iva = totals.taxTotal`, `montoTotal = neto + exento + iva`. The plug-in validates that the draft's `taxBreakdown` yields these, with zero tolerance (the port is exact; the bridge tolerance of 1 peso is looser and never reached).

Exempt-only documents: the three kinds map to types 39, 33 and 61 only. A draft whose lines are all `EXENTO` returns violation `exempt_only_not_supported` (types 41 and 34 exist in the bridge, OQ-M02-3, a later change).

### D3. Numbering policy

`model: 'leased_range'`. `next(state, kind, now)`: no lease or `now >= expiresAt` gives `LEASE_EXPIRED`; `lastAssigned >= last` gives `LEASE_EXHAUSTED`; otherwise number `max(first, lastAssigned + 1)`. Series is always `null` (the SII numbering has no series in the bridge payload). `checkLeaseSet` flags any two leases of one kind whose ranges overlap, naming both ids. `isLowBalance(state, threshold)` is `remaining <= threshold` where `remaining = last - lastAssigned` (or `last - first + 1` when none assigned). Purity: no clock, no store.

### D4. Signer

`profile: 'cl-sii-dte-v1'`. `sign(unsigned, context)`:
1. Refuse `context.environment === 'test'` with `SIGNATURE_ERROR`-class error `ENVIRONMENT_NOT_SIGNABLE` (the bridge has only certification and production; there is no default, `api-spec.yml` `Environment`).
2. Decode the payload, read `issuerDirectory.issuerOf(context.legalEntityRef, context.environment)`.
3. `useSigningMaterial(context.keys as KeyHandle, { typeCode, series: null, number }, material => signDocument({ ...payload, emisor, resolucion, caf: material.cafXml, environment, certificate: placeholderRef }, loadedFrom(material), { clock: fixedClock(context.now), logger }))`. `placeholderRef` is `{ bucket: 'mfl-custody', key: 'handle' }`, a structural requirement of the bridge type with no secret (`signDocument` reads only the loaded certificate).
4. Map to `SignedDocument`: `bytes` (ISO-8859-1 octets), `mediaType 'application/xml; charset=ISO-8859-1'`, `documentHash` sha256 hex of the bytes, `representation.printLines` from the bridge `printFields`, `barcode { format: 'pdf417', encoding: 'base64_png', data: pdf417Base64 }`, `verificationText` null by default (the legal text printed under the stamp is a regulatory statement, UNCONFIRMED; a profile string may be added later), `authority` null (nothing submitted yet).

`KeyAccess` runtime shape (OQ-M02-7): the object `mfl-core` passes as `KeyAccess` is the `KeyHandle` created by `createKeyHandle` (identity wrap). M05 must pass the handle through unchanged; a Chile test uses exactly that. Not an S-1 change (E7 says only "created by mfl-core over `KeyCustody`"); recorded as a finding for M05.

`verify(signed, expected)`: decodes the bytes, extracts the TED, checks the stamp against the public key in the TED's CAF block, checks the XML signature against the certificate in `KeyInfo`, checks `TD` and `F` equal the expected type and number. Returns failure names from `stamp`, `schema`, `signature`, `assignment`. Self-consistency only; the stamp key is not compared to an SII root (UNCONFIRMED, Phase 2G).

### D5. Submitter

- `correlationId(ref)` = `mfl:` + `legalEntityRef` + `:` + `typeCode` + `:` + number. The bridge claims a folio by `sha256(rutEmisor|tipoDTE|folio)` and answers `DUPLICATE_FOLIO` for a different correlation id; a stable id per (entity, type, number) is therefore the retry-safe choice (`api-spec.yml`, `DispatchEnvelopeRequest.correlationId`). Series is not part of it (always null).
- `holdWindowSeconds(kind)` = `hold.json` (3,600).
- `plan(items)`: one batch per item, `batchKey` = correlation id, because `dispatchEnvelope` carries one `tipoDTE` and one `folio` (`api-spec.yml`). `signEnvelope` accepts N documents; batching stays possible without a contract change and is not used in v1.
- `interpret(result)` by `result.channel`:

| Channel | Input | Output |
|---|---|---|
| `bridge-notification` | `DispatchResultNotification` | `accepted` with `authority { reference: trackId, state: estado, text: glosa }`; `rejected` with `SII_REJECTED`; `failed` with its `errorCode` when in the submission code set, else null; `in_doubt` with `SII_IN_DOUBT` |
| `bridge-error` | `ErrorEnvelope` | `DUPLICATE_FOLIO` gives `failed` with `DUPLICATE_FOLIO`; `SII_UNAVAILABLE` gives `failed` with it; `SII_REJECTED` gives `rejected`; `SII_IN_DOUBT` gives `in_doubt`; other codes give `failed` with null |
| `bridge-status` | `GetEnvelopeStatusResponse` | the `estado` is looked up in `sii-status-map.json` (empty), so the outcome is `in_doubt` with the verbatim `estado` and `glosa`, never `accepted` or `rejected` |
| anything else | any | `in_doubt` with `SII_IN_DOUBT` (FP-P11) |

- `retry(attempt, outcome, errorCode)`: `rejected` and `accepted` give `{ retry: false, reason: 'terminal_outcome' }`; `in_doubt` and `DUPLICATE_FOLIO` give `{ retry: false, reason: 'manual_queue' }`; `failed` and `SII_UNAVAILABLE` use the table of D1 and give `manual_queue` after attempt 20.

### D5b. Submission subpath (used by M09 and M10)

`packages/country-cl/package.json` `exports` has `"."` (the whole plug-in) and `"./submission"` (`src/submission.ts`), which exports `createChileSubmissionProfile(): { documentSubmitter, correctionPolicy, profileData }` and imports only `src/submitter/**`, `src/correction/**` and `src/profile/**`. A test computes the module closure of `./submission` and fails if it reaches `@cc-suit/mfl-signing-cl`, `node-forge`, `xml-crypto` or `@xmldom/xmldom`. The central outbox is not a key-bearing service and must stay free of the signing library (E6 D10 spirit, R-5).

### D6. Offline and correction policies

`OfflinePolicy.decide`: order of checks: clock (`now` before `lastSignatureAt`, or farther than `maxClockSkewSeconds` from `lastTrustedTime`) gives `CLOCK_ANOMALY`; no lease or `expiresAt <= now` gives `LEASE_EXPIRED`; `remaining <= 0` gives `LEASE_EXHAUSTED`; else `issue_now` with constraints `[{ name: 'submission_deadline_days', value: '30' }]` (configurable). `maxOfflineSeconds` null means no limit; if set and `secondsSinceCloudContact` exceeds it, `INSTANCE_UNAVAILABLE`. There is no `defer` and no N2 (round 7).

`CorrectionPolicy`: `reasonCodes` contain the five standard codes `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER` (imported from `STANDARD_CREDIT_NOTE_REASON_CODES` of `@cc-suit/fiscal-port`, S-1 amendment A-15, which the plug-in conformance case FP-P13 enforces) plus the Chile codes `duplicate_sale`, `customer_return`, `issuing_error`; eight codes in all. Every code is mapped to the bridge reference codes as data. The mapping of the five standard codes to the SII reference code (`codigo de referencia`: 1, 2 or 3) is UNCONFIRMED (no SII page opened). Fallback: `corrections.json` maps all five to the same default `codigo` (1) and `buildReference` puts the standard code and its description in `reasonText`, so a confirmed mapping is a data change and no code change. `corrections.json` has the numbers 1, 2 and 3 of `ReferencePayload.codigo`; their meaning, annul, correct text, correct amounts, is UNCONFIRMED here and printed as profile text, not asserted. Options: `AN-1` kind `withdraw_unsubmitted`, approval `fiscal_administrator`, offered only when submission status is `held` or `queued` and `deliveredToCustomer` is false; `AN-2` kind `reverse_by_credit_note`, approval `fiscal_administrator`, `creditNoteKind: 'credit_note'`, offered when status is `sent`, `accepted`, `retrying` or the document was delivered. `in_doubt` offers neither (FP-P12) because the outcome is unknown. `buildReference` returns all `CorrectionReference` fields.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Issuer member missing on the legal entity (`branchCode`, `acteco`) | the signer cannot build `emisor` | port error `VALIDATION_ERROR` with `details.field` before any material request; E7b bind rule covers the other four (A-18) |
| Type codes or limits wrong | rejected documents at certification | data tables, UNCONFIRMED label, change by data |
| `verify` gives false comfort | invalid documents pass | named as self-consistency; Phase 2G |
| Library imported by `country-cl` pulls AWS code | no | M01 import scan |

### D9. Issuer read adapter (S-1 amendment A-24)

`createIssuerDirectory({ reader, ttlSeconds = 300, clock })` is the real `IssuerDirectory`. `IssuerReader.read(legalEntityId)` returns `{ data: IssuerData, etag }` and is implemented outside this package by the instance that hosts the plug-in: M06 with its `deviceAccessToken` (a `branch_server` token reads only the legal entity bound to its store; another entity is `SCOPE_VIOLATION`), M07 with its `instanceCredential` of audience `mfl-fiscal-config`. M02 holds the port and the adapter only and never builds a request. Per legal entity the adapter keeps `{ issuer, etag, readAt }`: within the TTL it answers from memory; after the TTL it calls the reader once, keeps the entry when the `etag` is unchanged and replaces it when it changed. When the read fails and an entry exists it serves the entry, so an offline branch keeps signing (the signing environment is not taken from this cache: every signing call carries `context.environment`, and the guard of M12 compares it with the entity). With no entry the reader's error passes through unchanged. Mapping of members is the table of A-18; a null or empty member gives `VALIDATION_ERROR` with `details.field` equal to the E7b member name, and that answer is never cached. The 300 s TTL is a placeholder, UNCONFIRMED; the reader failure fallback is accepted without a maximum age because `resolutionNumber` and `resolutionDate` change only by a new SII resolution.

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M02-1 | Where issuer data lives | Resolved by S-1 amendments A-18 and A-24: E7b `LegalEntity` carries the six fields and `getLegalEntityIssuer` (`IssuerData`, ETag) lets an instance read them; `IssuerDirectory` port in `country-cl` stays as the testing seam, the real adapter maps `IssuerData` and reads it through an injected `IssuerReader` port (the instance supplies the transport and credential: M06 device token, M07 `instanceCredential`); cache TTL 300 s placeholder, compared by ETag after expiry, last answer served when the read fails |
| OQ-M02-2 | Anonymous receipt receiver | configured value, placeholder, UNCONFIRMED |
| OQ-M02-3 | All-exempt documents | refused in v1 |
| OQ-M02-4 | Hold window default | 3,600 s placeholder |
| OQ-M02-5 | Retry defaults | D1 table placeholders |
| OQ-M02-6 | Meaning of `estado` values | empty map, outcome `in_doubt` |
| OQ-M02-7 | `KeyAccess` runtime shape | the `KeyHandle` itself |

### Findings of the build (lane l3, MFL run 1)

- F-M02-1: the bridge requires `giro`, `direccion` and `comuna` of the receiver of a DTE (33, 61; `document-validation.ts`), and the port `Receiver` has `taxId`, `name`, `address` and `email` only. `receipt-defaults.json` gains `documentReceiverFallback` (placeholders, UNCONFIRMED) used for the kinds that require a receiver; the durable fix is a port amendment adding the two members (request to the orchestrator; `packages/fiscal-port` is frozen).
- F-M02-2: conformance case FP-P09 lists `<CAF` among the key markers, but the TED of every SII document embeds the public CAF element (`DD/CAF`), so no real Chile document can pass it. Only the private part (`RSASK`) never leaves the custody. The Chile conformance test records 12 of 13 with FP-P09 failing for that reason alone and proves the other markers are absent; the fix is in the frozen fiscal port (replace `<CAF` by the private block marker). Request to the orchestrator.
- F-M02-3: FP-P08 and FP-P09 sign with environment `test`, which D4 refuses. The conformance run maps `test` to `certification` in the test (the production code keeps refusing `test`).
- F-M02-4: the port allows 16 characters per reason code (FP-P13), so the Chile code `duplicate_for_sale` (18) is `duplicate_sale`; `duplicate_for_sale` stays the name of the correction `cause`.
- F-M02-5: `profile` has eight JSON files (D1 lists eight), not seven as task 1.1 said.
- F-M02-6: the vector emisor lost `telefono`, `email` and `sucursal` (M01 inputs) because the E7b `IssuerData` does not carry them, so the plug-in reproduces the committed bytes from that data.
- F-M02-7: no `getLegalEntityIssuer.success` example exists in the repository; `tests/fixtures/issuer-data.success.json` was written from the `IssuerData` schema of `provisioning.v1.yaml` (invented data).
- F-M02-8: `exactOptionalPropertyTypes` is true in `tsconfig.base.json` and the byte-identical copies of M01 do not compile under it, so every package that imports the library (country-cl, and later the instances) needs `exactOptionalPropertyTypes: false` in its own `tsconfig.json`, or the base changes (request to the orchestrator).
- F-M02-9: `verify` uses `verifySignedDocument` of the library (M01 finding F-4), not a `ParsedCaf` builder in this package.
