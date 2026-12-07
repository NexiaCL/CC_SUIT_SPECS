# MFL Chile country plug-in (M02): builder, numbering policy, signer, submitter, offline policy, correction policy

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M02 of `architecture.md`. Roadmap increment 2S.1 (Chile implementation of the six interfaces of doc 3 section 7.11).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.1.
- **Wave**: 1, lane L3, second change (order M01, M02).
- **Depends on**: M01 `pos-mfl-signing-library-extraction` (the library and the key-use seam), E7 `pos-mfl-fiscal-port` (the six interfaces and `runPluginConformance`), E6 (stub `packages/country-cl`).
- **Depended on by**: M05 (the engine composes `CountryPlugin`), M09 (submitter), M10 (correction policy), M04 (document type codes and lease kinds), M07 and M06 (plug-in construction).
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): `design.md` D8 (the six interfaces and `CountryPlugin`), D10.4 (plug-in conformance, 13 cases FP-P01 to FP-P13), D8.1 (`STANDARD_CREDIT_NOTE_REASON_CODES`, S-1 amendment A-15), D4.2 (the five arithmetic checks), D7.2 (submission error codes), `specs/country-plugin-interfaces/spec.md`.
  - `openspec/changes/pos-mfl-scaffold/` (E6): D10 (who may import `signing-cl`).
  - `openspec/changes/pos-mfl-signing-library-extraction/` (M01): `design.md` D4 (key-use seam).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `LegalEntity` with the six issuer fields `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate` (S-1 amendment A-18), `getLegalEntityIssuer` and `IssuerData` (A-24: the read an instance can make; M02 holds only the `IssuerReader` port and the cached adapter), `Lease`, `OutboxSettings.retry` (field ranges).
  - `../DTE-SII-BRIDGE/docs/api-spec.yml` (K8, unchanged): `SignEnvelopeRequest`, `DispatchEnvelopeRequest` (one `tipoDTE` and one `folio` per dispatch), `DispatchResultNotification` (`outcome`: accepted, rejected, failed, in_doubt), `ErrorCode`, `GetEnvelopeStatusResponse`; `../DTE-SII-BRIDGE/src/models/document.model.ts` (`SignDocumentPayload`), `src/services/totals.ts`.
  - `docs/pos-platform/02-technical-architecture.md` sections 7.4, 7.6.3 (AN-1, AN-2), 7.7, 7.11; ADR-007.
- **Owned paths** (lane L3, restricted to this change): `packages/country-cl/**`.

## Why

M05 must stay country-neutral: it composes six small, pure objects. Everything Chilean (document types, the mapping from the port draft to the bridge payload, the stamp, the correlation id, the reading of the bridge result, the two annulment options) lives in one package that a second country can sit beside. Mexico is out of scope (user decision, round 7); the single implementation keeps the interface honest by passing the same conformance suite as the `ZZ` test plug-in.

## What Changes

- **Package `@cc-suit/country-cl`** exporting `createChilePlugin(deps): CountryPlugin` and `chileProfileData` (the data tables). `countryCode` `CL`, `profileVersion` `0.1.0`.
- **DocumentBuilder**: 3 kinds (`receipt` type `39`, `invoice` `33`, `credit_note` `61`), whole-peso rule, draft to `ChilePayload` mapping, `validate` with the five port checks plus Chile checks, `build` returns canonical JSON bytes (the unsigned form). Issuer, resolution and CAF join at signing time (design D2).
- **NumberingPolicy**: model `leased_range`, series always `null`, pure `next`, `checkLeaseSet`, `isLowBalance`.
- **DocumentSigner**: profile `cl-sii-dte-v1`; signs through `@cc-suit/mfl-signing-cl` inside `useSigningMaterial`; `verify` re-checks stamp, schema and signature of the produced bytes; refuses environment `test`.
- **DocumentSubmitter**: stable correlation id, hold window default, one batch per document (the bridge dispatch takes one folio), `interpret` of the bridge answers (error envelope, result notification, status), `retry` table.
- **OfflinePolicy**: `issue_now` or `refuse` with four codes; no deferral, no N2.
- **CorrectionPolicy**: reason codes (the five standard codes of A-15 plus the three Chile codes), options AN-1 and AN-2 as profile data, `buildReference`.
- **Submission profile subpath** `@cc-suit/country-cl/submission`: `createChileSubmissionProfile()` returns the submitter, the correction policy and the profile data without importing the signer, so the central outbox (M09, M10) uses them without bundling `signing-cl` or `node-forge`.
- **Plug-in conformance**: `runPluginConformance(chilePlugin, support)` passes the 13 cases; further Chile-specific cases are listed in the three spec files.

Not built: instance engine (M05), CAF administration (M04), envelope signing and dispatch (bridge, K8), outbox (M09). No SII network code. No Mexico code.

## Capabilities

### New Capabilities

- `chile-document-builder`: kinds, mapping, whole-peso rule, validation, canonical unsigned bytes.
- `chile-numbering-and-offline`: numbering policy and offline policy.
- `chile-signer-and-submitter`: signer, representation, verification, correlation id, hold window, planning, interpretation of results, retry.
- `chile-correction-policy`: reason codes, AN-1 and AN-2, references.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. `packages/country-cl` is key-adjacent (calls the library); it is not in the POS vendor set and the E6 guard keeps it out of the shippable list.
- Tax and SII statements are UNCONFIRMED unless a source id is cited. Specifically UNCONFIRMED: the document type codes 39, 33 and 61 as the only types the supermarket needs (taken from the bridge code, not an SII page opened in this job), the line limits per type, the correction reference codes, the legal form of AN-1 and AN-2 (OQ-5, OQ-17; sources: none opened), the submission deadline (user round 3: about one month; recorded as a user statement and as a configurable value, never as a rule).
- Resolved by S-1 amendment A-18: the issuer data the bridge payload needs (`giro`, `acteco`, `comuna`, branch code, resolution number and date) is now in the E7b `LegalEntity` schema. The E7b spec update request of finding F-1 is withdrawn. Also UNCONFIRMED: whether the SII requires each of the six fields (fallback in `design.md` D2) and the mapping of the five standard credit-note reason codes to the SII reference code `codigo` (fallback in `design.md` D6).

## Open questions (defaults taken, see `design.md`)

OQ-M02-1 issuer data source (resolved by A-18 and A-24, default confirmed); OQ-M02-2 anonymous receipt receiver; OQ-M02-3 all-exempt documents (types 41 and 34); OQ-M02-4 hold window default; OQ-M02-5 retry defaults; OQ-M02-6 status codes of `getEnvelopeStatus`; OQ-M02-7 `KeyAccess` runtime shape.
