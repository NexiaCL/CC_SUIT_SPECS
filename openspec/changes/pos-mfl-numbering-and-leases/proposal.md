# MFL numbering and leases (M04): numbering package, fiscal-config, encrypted CAF import, ledger, leases, alerts

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M04 of `architecture.md`. Roadmap increment 2S.2 (numbering authorization and folio administration). Risk R-1 (folio duplication) guards (a) and (b).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.2.
- **Wave**: 1, lane L4, second change (order M03, M04).
- **Depends on**: M03 (cloud-kit, token verification, tenant state, harness registration, `verifyInstanceCredential` with audience `mfl-fiscal-config`, A-23), E7 (port types, `Lease`), E7b (`fiscal-config.v1.yaml`, error catalogue), E6 (stubs, changelog ranges).
- **Depended on by**: M05 (lease shape), M06 and M07 (lease handling), M08 (own sub-range), M09 (ledger feed), M12 (deliveries ride on leases), M13 (console against the OpenAPI).
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/fiscal-config/openapi/fiscal-config.v1.yaml` (26 operations) and, from `provisioning.v1.yaml` (20 operations, 73 in total), the operation `applyLedgerEvents` (A-17) that this change serves, `components.v1.yaml`, `error-codes.v1.json`; `design.md` D2, D4 (schemas `LegalEntity` with the six issuer fields of S-1 amendment A-18, `StoreBinding`, `Certificate` 20 properties, `Caf` 15, `Lease`, `LedgerEntry`, `Alert`, `AlertSettings`), D8 (no-export rules R1 to R5), D11 (limits).
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): `design.md` D8 (`Lease`, `NumberingPolicy`), D4.5 (`folioStatus` fields).
  - `openspec/changes/pos-mfl-scaffold/` (E6): D3 (`LeaseGrant`, `SigningStore.installLease` overlap rule), D8 (ranges, roles), D10.
  - `openspec/changes/pos-mfl-tenancy-and-auth/` (M03): cloud-kit APIs, harness registration pattern.
  - `docs/pos-platform/02-technical-architecture.md` sections 7.4 (lease rules, state diagram, alerts), 7.9, 7.10; roadmap 2S.2 and its acceptance criteria 1 and 9.
  - Sources: S-SII-04 (CAF, custody, annulment of unused folios) and S-SII-14 (six-month validity from 2018-07-01) as `[V]` statements of `docs/pos-platform/sources.md`; S-SII-12 conflicts with S-SII-14 (not reconciled).
- **Owned paths** (lane L4, restricted to this change): `packages/numbering/**`, `packages/cloud-kit/src/envelope/**` (new folder), `services/fiscal-config/**` except `src/provisioning/**`, `db/changelog/provisioning/**` and `openapi/**`, `db/` role grants for `mfl_fiscal`.

## Why

Folio duplication is the highest-severity risk of the module (R-1). Two guards belong here: a pure `numbering` library whose property test says "no set of non-overlapping leases yields a duplicate, and a deliberately overlapping set must fail the test", and database constraints in the central ledger that refuse an overlap even if the code is wrong. The lease, the ledger and the alert rules of doc 3 section 7.4 are implemented here and consumed by every instance.

## What Changes

- **`packages/numbering`** (pure, no IO): `FolioRange` arithmetic, `allocate` (first-fit from the free ranges of a CAF), lease state machine, ledger state machine, gap and orphan detection, low-balance evaluation, property tests with a mutation case.
- **`packages/cloud-kit/src/envelope/`**: `EnvelopeCipher` port (AES-256-GCM data key wrapped by a key service port, AAD bound to tenant, entity and purpose), a software fake, and tests; used for certificates and CAF at rest here and for the cloud custody in M07.
- **Database** (`mfl_fiscal`, `core/` from 0003, `numbering/` 0100 to 0199): `legal_entity`, `store_binding`, `certificate`, `caf`, `instance`, `lease`, `ledger_entry`, `ledger_event_seen`, `alert`, `alert_settings`, `fiscal_audit`, `idempotency_record`; unique and exclusion constraints; all with forced RLS and harness registration.
- **Service** `services/fiscal-config`: the 26 operations of `fiscal-config.v1.yaml` (legal entities, store binding, certificate import and metadata, CAF import, leases, ledger, alerts), idempotency keys, `ETag` and `If-Match`, audit events, scheduled evaluation of lease expiry and alerts.
- **Domain functions** for the instance-facing lease flow (`requestLease`, `returnLease` of `provisioning.v1.yaml`) without their HTTP routes (M12 owns the provisioning folder): `leases/request.ts`, `leases/return.ts`, with a `DeliveryScheduler` port and fake (M12 real). The `LedgerFeed` real adapter is the handler of the E7b operation `applyLedgerEvents` (S-1 amendment A-17), written here under `services/fiscal-config/src/ledger/` (route `POST /v1/ledger/events`, credential `instanceCredential` audience `mfl-fiscal-config`, subject kind `outbox`, A-23); the `LedgerFeed` port and its fake stay as the testing seam of the domain function.
- **Issuer data** (A-18): the six issuer fields in the `legal_entity` table, in the create and update operations and in the bind rule (`giro`, `comuna`, `resolutionNumber`, `resolutionDate` required before `bindStoreToLegalEntity`, else 422 `VALIDATION_FAILED` with `details.missing`).
- **OpenAPI conformance test**: every operation of `fiscal-config.v1.yaml` has a handler, request and response validate against the schemas, every error code of the catalogue used by the file is produced by at least one test.

Not built: sealed deliveries and the claim (M12), the HTTP routes `requestLease` and `returnLease` (M12), the server side of `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` (A-16: provisioning code owned by M12 under `src/provisioning`; this change only provides the data they read, the active leases of the cloud instance and the `instance` row), instance engine (M05), outbox producer (M09).

## Capabilities

### New Capabilities

- `numbering-core`: the pure library and its property tests.
- `fiscal-config-entities`: legal entities, store binding, envelope encryption port, audit, concurrency and idempotency conventions.
- `caf-and-certificate-import`: certificate and CAF import, metadata, encrypted storage.
- `lease-and-ledger`: allocation, leases, ledger, constraints, concurrency.
- `fiscal-alerts`: alert rules and settings.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written.
- Tax and SII statements: unused folios must be annulled `[V S-SII-04]`; six-month validity for CAFs authorized from 2018-07-01 `[V S-SII-14]`, not reconciled with the 24-month "old CAF" warning `[U S-SII-12]`: the validity is profile data and the alert lead time is configurable. Splitting one CAF between instances is a user statement (round 3) and UNCONFIRMED against the SII (OQ-3); fallback: one CAF per instance (`grantLease` with `cafId` and a profile switch `allowCafSplit`, default true, design D4).
- Resolved by S-1 amendment A-17: the former finding F-1 (no contract carries per-number assigned and submission states from the outbox to the ledger) is closed by `applyLedgerEvents`; the consumer lives here.
- Findings for the S-3 reviewer (not added here): F-2 the library copied in M01 has no CAF metadata reader, so `readCafMetadata` is written here; F-3 `requestLease` and `returnLease` routes are in `provisioning.v1.yaml` (lane L16) while their domain rules are numbering (this change); F-4 the `instance` table is created here because leases reference it.

## Open questions (defaults taken, see `design.md`)

OQ-M04-1 lease size and life defaults; OQ-M04-2 treatment of an expired lease that was never returned; OQ-M04-3 CAF validity months; OQ-M04-4 CAF signature check key; OQ-M04-5 alert default thresholds; OQ-M04-6 the ledger feed transport (resolved by A-17: `applyLedgerEvents`).
