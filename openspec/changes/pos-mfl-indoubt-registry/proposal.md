# MFL in-doubt registry (M10): sale-key registry, lookup, unchecked mark, pair detection, AN-1 and AN-2, optional fail-closed

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M10 of `architecture.md`. Roadmap increment 2S.7 (instance and central halves; the terminal half is P25). ADR-007 layers 3 to 6 and 8. Risk R-2 (one sale, two legal documents after failover): the fault matrix of the five cases of doc 3 section 7.6.1 is built here.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.7, acceptance criteria 4 (failover, one active document per sale) and 5 (annulment, legal form UNCONFIRMED).
- **Wave**: 4, lane L12, second change (order M09, M10). Database lane (`mfl_outbox`).
- **Depends on**: M09 (outbox, hold stage, release guards, status machinery), M05 (engine registry check by capability, audit events), M06 (extension host superset `asLocalHost`), M07 (cloud instance and its extension folder), M02 (correction policy, submission subpath), E7b (`outbox.v1.yaml` registry and pair operations).
- **Depended on by**: M08 (standby uses the registry client), M11, M13 (console in-doubt queue), P25 (terminal failover client, its twin matrix), P20.
- **Frozen inputs** (read only):
  - `docs/pos-platform/02-technical-architecture.md` section 7.6 (cases a to e, options M-1 to M-6, ADR-007 recommendation layers 1 to 8) and 7.8 (M-4 stays a tenant option).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/outbox/openapi/outbox.v1.yaml` operations `publishRegistryEntries`, `lookupRegistryKey`, `listSaleKeyPairs`, `getSaleKeyPair`, `resolveSaleKeyPair`; `design.md` D6 schemas `SaleKeyPair`, `PairDocument`, `RegistryRecord`, `RegistryEntryBatch`, `ResolveSaleKeyPairRequest`, `InstanceRegistrySettings`; the `settings` member of the 200 answers of `publishRegistryEntries` and `relayDocuments` (S-1 amendment A-19); D9 codes `PAIR_ALREADY_RESOLVED`, `OPTION_NOT_OFFERED`, `DOCUMENT_ALREADY_SUBMITTED`.
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): D4.3 (`registryCheck`), D4.4 (`consult` `known_elsewhere`), D6.7 (registry rule), D7.2 (codes `KEY_SIGNED_ELSEWHERE`, `REGISTRY_UNREACHABLE`, `DUPLICATE_SALE_KEY`), D8 `CorrectionPolicy`, D10 (cases FP-S25 to FP-S28, FP-C04, capability `registry-check`).
  - `openspec/changes/pos-mfl-scaffold/` (E6): `RegistryClient`, `RegistryAnswer`, `RegistryEntry` (D3), D4 (extension host: `provide('RegistryClient')`, capabilities), D8 (`registry/` changelog range 0100 to 0199).
  - `openspec/changes/pos-mfl-central-outbox-bridge/` (M09), `pos-mfl-country-plugin-chile/` (M02 D6 options), `pos-mfl-local-instance/` (M06 D8 host superset).
- **Owned paths** (lane L12, restricted to this change): `services/outbox/**` except `openapi/**` (adds `src/registry/`, `src/pairs/`, `db/changelog/registry/`, `tests/fault-matrix/`, and appends one release guard and one fetch refinement to M09 files named in design D7), `services/local-instance/src/extensions/registry-client/**`, `services/cloud-instance/src/extensions/registry-check/**`.

## Why

Instances hold disjoint sub-ranges, so two instances never assign one number. The hazard is two *different* numbers for one sale, which the bridge cannot see because it accepts both (doc 3 section 7.6.1). Only the platform knows the two documents share a sale key. This change adds the layers that make the platform know: a central registry written early, a check before assigning at a fallback instance, a hold and a pair detector in the outbox, and the two annulment paths data of the Chile profile. Nothing here is validated with the tax authority or an accountant (OQ-5, OQ-17); the legal action is a configurable step.

## What Changes

- **Central registry** in `services/outbox`: `registry_entry` and `sale_key_pair` tables; `publishRegistryEntries` (1 to 200 per call, outcomes `recorded`, `duplicate`, `pair_detected`), `lookupRegistryKey` (uniform 404), `RegistryRecord` with `pairOpen`.
- **Pair detection** on publish and on relay; documents of a pair stay `held` (a release guard appended to the list of M09); `listSaleKeyPairs`, `getSaleKeyPair`, `resolveSaleKeyPair` with AN-1 (`withdraw_unsubmitted`) and AN-2 (`reverse_by_credit_note`) taken from `CorrectionPolicy`.
- **Central registry answers**: the 200 answer of `publishRegistryEntries` carries `settings` (A-19), the same member as `relayDocuments` (M09).
- **Instance side**: `extensions/registry-client` of the local instance (publisher loop, `RegistryClient` for the standby, capability only for kind `standby`) and `extensions/registry-check` of the cloud instance (`RegistryClient` over HTTP with the `instanceCredential`, capability `registry-check`).
- **Unchecked mark and metrics**: `registryCheck: "unchecked"` already in the sign response (M05); audit event `document.signed.unchecked`; central counts of pairs, resolutions by option.
- **Optional fail-closed (M-4)**: the tenant setting exists (M09); instances read `failClosedOnInDoubt` and `holdWindowSeconds` from the `settings` member of the `publishRegistryEntries` and `relayDocuments` 200 answers (S-1 amendment A-19, finding F-1 resolved), cache the newest, and use the per-instance operator value `FAIL_CLOSED_ON_IN_DOUBT` as the fallback until the first answer.
- **`fetchDocumentBySigningKey`**: `registryState` `active` or `pair_open`, always the document that will survive.
- **Fault matrix** `services/outbox/tests/fault-matrix/`: 8 scenarios over the five cases of section 7.6.1 plus the fail-closed and annulment variants; each ends with exactly one active document per sale key and a recorded pair or annulment.
- **Conformance**: the `mfl-cloud` target gains the 5 registry-check cases (62 in all).

Not built: the terminal side of failover (P25, with its own matrix), credit-note issuance (a POS flow), any legal assertion.

## Capabilities

### New Capabilities

- `sale-key-registry`: publish, lookup, instance clients, unreachable behaviour, conformance.
- `sale-key-pair-resolution`: pair detection, hold, options, AN-1, AN-2, closing.
- `indoubt-fault-matrix`: the fault matrix and its invariants.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. Changes to M09 files are the two named appends (release guard list, `registryState`), made in the same lane and listed in the report.
- Tables (`mfl_outbox`, `registry/` range 0100 to 0199): `registry_entry`, `sale_key_pair`, `sale_key_pair_document`.
- Resolved by S-1 amendment A-19: the former finding F-1 (no E7b operation lets an instance read the tenant setting `failClosedOnInDoubt`) is closed by the `settings` member of the relay and publish answers; no new operation.
- Findings for the S-3 reviewer (not added here): F-2 `deliveredToCustomer` is unknown centrally (the terminal journal and POS hold that fact); default: unknown is evaluated as both values and the union of options is offered, and the administrator decides with `keepDocumentId` (design D4); F-3 E7b has a single `resolveSaleKeyPair` and the state `follow_up_pending`; closing it needs a second call, defined here (design D5); F-4 counts of in-doubt requests and unchecked signatures live in instance audit chains and no operation reads them (OQ-AP-7).
- Tax and SII statements: the legal form of AN-1 (withdraw an unsubmitted, undelivered document) and AN-2 (credit note against a submitted or delivered one) is UNCONFIRMED (OQ-5, OQ-17); the default is that the fiscal administrator picks, and the fallback if both are unacceptable is M-4 fail-closed by default (a data change).

## Open questions (defaults taken, see `design.md`)

OQ-M10-1 publish cadence; OQ-M10-2 treatment of unknown delivery; OQ-M10-3 closing of `follow_up_pending`; OQ-M10-4 registry retention; OQ-M10-5 standby as a checking instance; OQ-M10-6 fail-closed propagation (resolved by A-19).
