# Design: MFL numbering and leases (M04)

## Context

Doc 3 section 7.4: the instance is the numbering authority for its sub-range; leases are exclusive and expire; the fiscal-config service allocates, tracks and reconciles. E7b fixed the HTTP surface; E6 fixed `SigningStore.installLease` (overlap and monotonic rules on the instance side). This change builds the central side and the pure rules behind both.

## Goals / Non-Goals

**Goals**: no duplicate number across any set of leases, by construction (library), by test (property) and by database (constraints); CAF and certificate material encrypted at rest and never returned; every console operation of `fiscal-config.v1.yaml`.
**Non-Goals**: delivering the lease and the CAF to an instance (M12), the instance counter (M05), submission states (M09).

## Decisions

### D1. `packages/numbering` (pure)

```ts
export interface FolioRange { readonly first: number; readonly last: number }            // inclusive, integers, first <= last
export const size = (r: FolioRange): number => r.last - r.first + 1;
export function subtract(free: readonly FolioRange[], taken: readonly FolioRange[]): FolioRange[];   // sorted, merged
export function allocate(free: readonly FolioRange[], wanted: number): FolioRange | null;           // first fit, one contiguous range
export function overlaps(a: FolioRange, b: FolioRange): boolean;
export type LeaseState = 'active' | 'expired' | 'exhausted' | 'returned' | 'revoked';
export function nextLeaseState(state: LeaseState, event: LeaseEvent): LeaseState | 'illegal';
export type LedgerState = 'assigned' | 'submitted' | 'accepted' | 'rejected' | 'skipped' | 'orphan' | 'annulled';
export function nextLedgerState(state: LedgerState | 'available', event: LedgerEvent): LedgerState | 'illegal';
export function gapsOf(first: number, lastUsed: number, seen: ReadonlySet<number>): number[];       // numbers in [first, lastUsed] not seen
```

`allocate` returns the lowest free range of at least `wanted` contiguous numbers, cut to exactly `wanted`; `null` when none. Lease events: `expire`, `exhaust`, `return`, `revoke`; legal moves: `active` to `expired`, `exhausted`, `returned`, `revoked`; `expired` and `exhausted` to `returned` and `revoked`; `returned` and `revoked` are final; everything else `illegal`. Ledger events and legal moves follow doc 3 section 7.4 (per-number states): `available` to `assigned` or `annulled`; `assigned` to `submitted`, `orphan`; `submitted` to `accepted`, `rejected`; `skipped` and `orphan` to `annulled`; `accepted`, `rejected` and `annulled` final. `rejected` is final here because a definitive rejection is never retried (bridge contract, doc 3 section 7.7); the way forward is a new number.

Property tests (`fast-check` is not a dependency of the siblings, so a seeded generator in `test-support/prng.ts` is used): 1,000 seeded scenarios, each with 1 to 3 CAF ranges of 1 to 100,000 numbers and up to 200 random operations (grant of 1 to 5,000, return with a random last-used, revoke, expire, annul of random ranges). After every operation the invariants hold: (I1) held ranges of all leases of one (entity, environment, type, series) are pairwise disjoint; (I2) every held range lies inside a CAF range; (I3) `available + held + annulled` equals the CAF total; (I4) no number is in two ledger states. Mutation: a mutant `allocate` that returns a range overlapping the previous by one number must make at least one scenario fail, and the test asserts that it does.

### D2. Tables and constraints (all with `tenant_id`, forced RLS, template of M03)

| Folder, file | Table | Notes |
|---|---|---|
| `core/0003` | `legal_entity` | `tax_id`, `legal_name`, `trade_name`, `country_code`, `address` jsonb, `status`, `environment` (`certification` default; changed only by M12), the six issuer fields of A-18 (`giro` text null CHECK length 1 to 80, `acteco` text[] NOT NULL default empty CHECK at most 4 items each `^[0-9]{6}$`, `comuna` text null CHECK length 1 to 100, `branch_code` text null CHECK length 1 to 9, `resolution_number` bigint null CHECK `>= 0`, `resolution_date` date null), `version`; unique `(tenant_id, tax_id)` |
| `core/0004` | `store_binding` | append-only history `(tenant_id, store_id, legal_entity_id nullable, effective_from, bound_by, bound_at, reason)`; current = latest `effective_from`; `version` per store in a small `store_binding_head` row |
| `core/0005` | `certificate` | the 20 metadata properties of E7b D4; `secret_blob` bytea (envelope-encrypted JSON of `{ pkcs12Base64, passphrase }`), `secret_key_ref`, never selected by any list query; unique `(tenant_id, fingerprint_sha256)` |
| `core/0006` | `caf` | the 15 metadata properties; `secret_blob`, `secret_key_ref`; unique `(tenant_id, fingerprint_sha256)`; EXCLUDE: ranges of one `(legal_entity_id, environment, type_code, series)` do not overlap (`CAF_RANGE_OVERLAP`) |
| `core/0007` | `instance` | `instance_id`, `kind` (`local`, `standby`, `cloud`), `store_id` nullable (cloud), `legal_entity_id` (null only for kind `cloud`, which serves every entity of the tenant; CHECK `kind = 'cloud' OR legal_entity_id IS NOT NULL`; a partial unique index allows one `cloud` row per tenant), `state` (`provisioning`, `active`, `revoked`, `decommissioned`); M12 adds its tables referencing it |
| `core/0008` | `fiscal_audit` | hash-chained per tenant: `seq`, `at`, `actor`, `operation_id`, `resource_id`, `outcome`, `previous_hash`, `hash`; no UPDATE or DELETE grant |
| `core/0009` | `idempotency_record` | `(tenant_id, key)`, `request_hash`, `response` jsonb, `created_at`; purged after 24 hours |
| `numbering/0100` | `lease` | `lease_id`, `instance_id`, `caf_id`, `legal_entity_id`, `environment`, `type_code`, `series`, `first`, `last`, `held_range int8range` (equals `[first, last]`, shrinks on return), `issued_at`, `expires_at`, `state`, `last_reported_number`, `used_count`, `version`; CHECK `first <= last`; unique `(lease_id, first, last)`; **EXCLUDE USING gist (legal_entity_id WITH =, environment WITH =, type_code WITH =, coalesce(series,'') WITH =, held_range WITH &&)** (extension `btree_gist`) |
| `numbering/0101` | `ledger_entry` | `(legal_entity_id, environment, type_code, series, number)` unique; `lease_id`, `lease_first`, `lease_last` with composite FK `(lease_id, lease_first, lease_last)` to `lease(lease_id, first, last)` and **CHECK `number BETWEEN lease_first AND lease_last`** (R-1 b); annulments of numbers with no lease use a nullable lease and a separate CHECK |
| `numbering/0102` | `alert`, `alert_settings` | per E7b D4 |
| `numbering/0103` | `ledger_event_seen` | `(tenant_id, event_id)` primary key, `body_hash`, `outcome`, `received_at`; the idempotency record of `applyLedgerEvents` (D6); no UPDATE or DELETE grant |

The two database constraints are tested by raw SQL that bypasses the service (an overlapping lease insert fails with SQLSTATE 23P01; a ledger entry outside its lease fails with 23514; a duplicate ledger number fails with 23505). `btree_gist` is created by the migrator in `core/0003`; the Postgres 16 Alpine image ships contrib modules (checked in task 3.1; if absent the changeset uses `CREATE EXTENSION` guarded by a documented fallback: an application-level advisory-locked check plus a trigger, recorded as a finding).

### D3. Envelope encryption (`cloud-kit/src/envelope/`)

`EnvelopeCipher.encrypt(plaintext: Uint8Array, aad: { tenantId, legalEntityId, purpose }) -> { keyRef, wrappedDataKey, iv, ciphertext, tag }` and `decrypt`. AES-256-GCM with a fresh 256-bit data key and a 96-bit random IV per object; the data key is wrapped through the `KeyWrapService` port (AWS KMS in M07, a software fake with an in-memory master key here); AAD is the canonical JSON of the three ids, so a blob moved to another tenant or purpose fails to decrypt. A decrypt result is returned inside a callback (`withPlaintext`) and zeroed afterwards (`Buffer.fill(0)`; best effort in JavaScript, recorded as accepted risk RK10). Plaintext is never logged. No function returns the plaintext to an HTTP handler.

### D4. Entities, import and validation (service rules)

- Legal entity: `taxId` validated by the profile (`CL` RUT check digit rule of the bridge `rut.ts`, imported through `signing-cl`'s copy is not possible without the whole package; a small `rut` check is written here and tested against the bridge vectors for 20 RUTs); `countryCode` must have a plug-in (`CL`), else `COUNTRY_PROFILE_UNSUPPORTED`.
- Issuer fields (S-1 amendment A-18): `createLegalEntity` and `updateLegalEntity` accept `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate` (all optional, bounds of E7b D4; `PATCH` leaves an omitted member as it is and sets `null` or `[]` explicitly), and every read returns all six (null or empty when unset). **Bind rule (Chile profile, data in the profile table of the service)**: `bindStoreToLegalEntity` requires `giro`, `comuna`, `resolutionNumber` and `resolutionDate` on the entity; when one is null, the answer is 422 `VALIDATION_FAILED` with `details.missing` listing the E7b member names (one pointer per member) and nothing is written. `branchCode` and `acteco` are not part of the bind rule (M02 refuses them at signing time with `VALIDATION_ERROR`). Whether the SII requires each field is UNCONFIRMED (fallback: members stay optional in the schema). An update that clears a required member of an entity that already has bindings is allowed and does not unbind; the next bind of another store is refused.
- Certificate import: `pkcs12Base64` decoded size at most 65,536 bytes, request at most 262,144 bytes, 10 imports per minute (E7b D11). Parse with `node-forge`; wrong passphrase gives `CERTIFICATE_INVALID` with `details.reason: wrong_passphrase`; no private key gives `no_private_key`; `notAfter` in the past gives `CERTIFICATE_EXPIRED`; the same DER fingerprint gives `CERTIFICATE_ALREADY_IMPORTED`. The 20 metadata properties are filled from the certificate; the signatory tax id is read from the subject serial number as the bridge does (`certificate.service.ts`); nothing derived from the private key is stored in clear (E7b R5). The secret blob is `{ pkcs12Base64, passphrase }` encrypted by D3. The new certificate is `pending`; activation is rotation (M12).
- CAF import: `readCafMetadata(xml)` (own code with `fast-xml-parser` 5.12.1) reads `RE`, `TD`, `D`, `H`, `FA` and checks the RSASK and RSAPUBK pair match (`bad_signature`); the FRMA signature is checked only when `SII_CAF_PUBLIC_KEY_PEM` is configured (OQ-M04-4: the SII key is not sourced; with none, the check is skipped and the audit event says `frma_unchecked`). Type must have a Chile type code (`39`, `33`, `61` or the other bridge types stored but not leasable by default: `type_unsupported` otherwise for codes outside the bridge list). `expiresAt` = `authorizedAt` plus `cafValidityMonths` (profile data, default 6 `[V S-SII-14]`, UNCONFIRMED reconciliation with S-SII-12), or null when the profile value is null. A CAF whose RE differs from the legal entity tax id is `CAF_INVALID`. Range overlap with another CAF of the same entity, environment, type and series is `CAF_RANGE_OVERLAP`. The secret blob is the CAF XML encrypted by D3.
- Writes record an audit event in the same transaction (actor `sub`, operation id, resource id, outcome), never a secret.

### D5. Leases

The `cloud` instance row (M03 finding F-2, accepted: E7b has no operation for it): `ensureCloudInstance(tenantId)` in `services/fiscal-config/src/instances/cloud-instance.ts` inserts the one `cloud` row of the tenant (id deterministic, UUIDv5 of `tenant_id` and the string `cloud`, state `active`, idempotent) and is registered in the `onTenantActivated` hook list of M03 (`src/k1/hooks.ts`). The credentials of that instance toward the outbox and fiscal-config (audiences `mfl-outbox` and `mfl-fiscal-config`, A-23) are minted by the M03 CLI, not by an HTTP route. Fallback if an operation is wanted later: a later E7b amendment whose handler body is this function. The server side of `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` (A-16) is provisioning code of M12 (`src/provisioning`); it reads this `instance` row and the active leases of the cloud instance through the repository functions of this change (`listActiveLeasesOfInstance`), and nothing else here depends on it.

`grantLease` (`fiscal.lease.manage`): lock the CAF rows of the (entity, environment, type, series) with `SELECT ... FOR UPDATE` in id order, compute `free = caf ranges - held ranges - annulled`, call `allocate(free, size)`, insert the lease, schedule the delivery through `DeliveryScheduler` (fake here, M12 real), all in one transaction. No CAF with room gives `NO_NUMBERING_CAPACITY` and opens a `low_balance` alert for the entity (critical). `allowCafSplit` (profile data, default true, user statement of round 3, UNCONFIRMED): when false the allocator refuses a CAF that already has a lease to another instance. An instance may hold one active lease per (type, series) (`LEASE_CONFLICT`).

Defaults (OQ-M04-1, placeholders, labelled): size when the tenant default is null: 10,800 numbers (doc 3 section 7.4 example recomputed: 6 terminals x 500 documents x 3 days x 1.2 = 10,800; illustrative, not a requirement); life: 604,800 s (7 days) for `local` and `standby` (the stricter lease of the TPM-substitute row in `architecture.md` "Gates and defaults"), 2,592,000 s (30 days) for `cloud`. The request may override `expiresAt`.

`requestLease` (domain function): same as grant for the calling instance, with `consumption` handled first (D6).
`returnLease`: the instance reports `lastNumberUsed` and `usedCount`; `held_range` shrinks to `[first, lastNumberUsed]` (or empty), the tail becomes available; numbers in `[first, lastNumberUsed]` that the ledger has not seen are `skipped` candidates (gaps). `expired` without a return (OQ-M04-2): the lease keeps its full held range; the tail is not available until the instance returns or an administrator annuls it with `annulNumbers` (allowed for `skipped`, `orphan` and `available` in no active lease: an expired lease is not active, so the administrator may annul the tail; the console shows the amount). This is the conservative default of doc 3 section 7.4: "The fiscal configuration service decides what to annul".
`revokeLease`: `active`, `expired` or `exhausted` to `revoked`; the held range stays held.
Expiry job (`evaluateLeases(now)`, a scheduled Lambda and a CLI): sets `expired` when `expires_at <= now` and `state = active`, opens `lease_expiring` alerts inside the lead time and `unused_balance_at_expiry` at expiry.

### D6. Ledger and the feed (S-1 amendment A-17; OQ-M04-6 and finding F-1 resolved)

`ledger_entry` rows exist only for numbers that left `available`. Writers: (1) `returnLease` and `requestLease.consumption` create `assigned` entries for the used count, marking unknown numbers `skipped` only when the feed has confirmed the instance reported none; (2) the `LedgerFeed` domain function `apply(events)` in `services/fiscal-config/src/ledger/`, whose real transport is the E7b operation **`applyLedgerEvents`** (`POST /v1/ledger/events`). The outbox (M09, another database) is the producer.

- **Handler and route**: written here (not in `src/provisioning`, which is M12's): `src/ledger/apply-ledger-events.handler.ts` validates the closed request (1 to 200 `LedgerEvent` of `{ eventId, type, legalEntityId, typeCode, series, number, at, data }`), verifies `instanceCredential` through M03 `verifyInstanceCredential({ audience: 'mfl-fiscal-config', subjectKind: 'outbox', requiredScope: 'fiscal.ledger.write' })` (A-23; another audience is 401 `UNAUTHENTICATED`, another subject kind or scope is 403 `SCOPE_VIOLATION`), runs `requireActiveTenant`, calls `apply` under `withTenant`, and answers 200 `LedgerEventResults` (one `{ eventId, outcome, code }` per event in order, `outcome` `applied`, `duplicate` or `rejected`, `code` `INVALID_ITEM` or `SCOPE_VIOLATION` when rejected). The route is registered by this change in the fiscal-config router; M12 does not register it.
- **Idempotent per `eventId`**: `ledger_event_seen` (`numbering/0103`) holds `(tenant_id, event_id, body_hash)`. A repeat with the same body answers `duplicate` and changes nothing; the same `eventId` with another body is `rejected` `INVALID_ITEM`. Events apply in request order, in one transaction per event, and a rejected event does not stop the others.
- **Event to ledger mapping** (the `data` members are fixed here as the consumer side of the E7b free-form `data`, at most 4,096 bytes; M09 produces them): `NumberAssigned` (`data`: `environment`, `instanceId`, `signingKey`, `documentId`) creates or confirms the `assigned` entry, with the lease found by number range; `SubmissionChanged` (`data`: `environment`, `status` one of `submitted`, `accepted`, `rejected`, optional `trackId`) moves the entry along the ledger state machine; `OrphanDetected` (`data`: `environment`, `instanceId`) sets `orphan` and opens `orphan_detected`; `NumberSkipped` (`data`: `environment`, `reason`, optional `linkedSigningKeys`) sets `skipped` (the former `NumberAnnulled` of the AN-1 withdrawal path of M10 with reason `duplicate_sale_key` travels as `NumberSkipped`; the administrator then annuls it through `annulNumbers`, so the central annulment stays an explicit console act); `AlertRaised` (`data`: `alertType`, optional `severity` and `subject`) opens the alert of that type through the alert rules of D7. `data.environment` is required where it is listed because `LedgerEvent` has no environment member; the ledger key needs it (an event whose `data.environment` is missing or differs from every environment of the entity is `INVALID_ITEM`).
- **Rejections**: `INVALID_ITEM` for an unknown legal entity, a number outside every lease and ledger of the entity, a transition the ledger state machine does not allow, or a bad `data`; `SCOPE_VIOLATION` for a legal entity of another tenant (the row is invisible under RLS, so a test uses a second tenant fixture).
- **Test seam**: the `LedgerFeed` port and its in-memory fake stay for the unit tests of `apply` and of the instance-side flows; the real adapter is the handler above, covered by a contract test that replays the E7b examples `applyLedgerEvents.success` and `applyLedgerEvents.alert_raised`.

`getLedgerSummary`: `byState` sums to `total` by range arithmetic (`available` is computed, E7b D4). `annulNumbers` is all or nothing (E7b): any number not in `skipped`, `orphan` or available-in-no-active-lease gives `LEDGER_STATE_CONFLICT` with at most 20 conflicts; it records the annulment and does not perform it with the SII (doc 3 section 7.4 state diagram).

### D7. Alerts

The ten alert types of E7b D4: the eight of doc 3 section 7.4, `certificate_expiring` and `outbox_oldest_unsent`; the service owns them all. `outbox_oldest_unsent` and `duplicate_number_rejected` arrive as `AlertRaised` events (A-17, `data.alertType`). Rules and default thresholds (null settings mean the profile default, OQ-M04-5, placeholders): `low_balance`: warn when remaining is at most 20 percent of the lease size, critical at 5 percent (for a 10,800 lease: 2,160 and 540); `authorization_expiring`: 30 days before `expiresAt`; `lease_expiring`: 24 hours before; `certificate_expiring`: 30 days; `unused_balance_at_expiry`, `gap_detected`, `orphan_detected`, `duplicate_number_rejected`, `clock_anomaly`, `outbox_oldest_unsent`: on event (`duplicate_number_rejected` and `outbox_oldest_unsent` arrive through `applyLedgerEvents`; no E7b operation carries `clock_anomaly` from an instance, see the report). Opening is idempotent on `(type, subject key)` while one is open; resolving happens when the condition clears. The console only acknowledges.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Two simultaneous grants race | overlap | `FOR UPDATE` order plus the EXCLUDE constraint as the last line |
| CAF split not allowed by the SII (OQ-3) | all leases invalid | `allowCafSplit` false gives one CAF per instance; no code change |
| Expired lease tail never returned | numbers stuck | administrator annulment path and alert `unused_balance_at_expiry` |
| `btree_gist` missing | no exclusion constraint | task 3.1 checks the image; fallback recorded |
| Plaintext in memory | RK10 accepted | callback scope, zeroing, no logging |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M04-1 | Lease size and life | D5 placeholders |
| OQ-M04-2 | Expired lease never returned | tail held until return or annulment |
| OQ-M04-3 | CAF validity months | 6, profile data, UNCONFIRMED |
| OQ-M04-4 | CAF FRMA key | check only when configured |
| OQ-M04-5 | Alert thresholds | D7 placeholders |
| OQ-M04-6 | Ledger feed transport | Resolved by A-17: E7b `applyLedgerEvents`; the port and fake stay as the testing seam |
