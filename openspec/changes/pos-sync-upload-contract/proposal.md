# POS sync upload contract (E5): sync-v1 wire contract, ingest acceptance matrix, conformance suite, recall claim

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E5 of `architecture.md`. Roadmap increment 2.4 (base: contract only). S-1 frozen contract, part 2: three lanes (L5 cloud ingest P12, L9 terminal client P14, L10 branch relay P15) build against it in parallel.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.4 base (sync up: idempotency, acknowledgement). The client, the cloud ingest and the branch relay are NOT built here.
- **Wave**: 0, second change of lane 0A (order E3, E4, E5, decided in the S-1 review; third change of lane 0A).
- **Depends on**: E3 `pos-terminal-scaffold` (workspaces, `@cc-suit/sync-core` stub, aliases, lane guard, Ajv already installed). E4 `pos-terminal-store-contract`, merged first (`UploadQueueRepository` and its records, imported as types).
- **Depended on by**: P12, P14, P15 directly; P13 (K5 outbox position), P18, P23 (skew matrix, chaos test) indirectly.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-terminal-scaffold` (E3): the `packages/sync-core` and `contracts/` stubs, `tsconfig.paths.json`, `ownership.json` and `scripts/check-lane-ownership.mjs`, `ajv ^8` and `ajv-formats`, the 27 root script names, `eslint.boundaries.config.mjs`.
  - `openspec/changes/pos-terminal-store-contract` (E4): `UploadQueueRepository` (methods `enqueue`, `claimBatch`, `markAcknowledged`, `scheduleRetry`, `quarantine`, `releaseInFlight`, `purgeAcknowledged`, `list`, `counts`, `oldestPendingAt`), `UploadEntry` (`entryId`, `kind`, `idempotencyKey`, `body`, `state` `PENDING | IN_FLIGHT | QUARANTINED`, `ackLevel` `0 | 1 | 2`, `attempts`, `nextRetryAt`, `enqueuedAt`, `acknowledgedAt`, `quarantineReason`), `SaleRepository.raiseSequenceFloor`, the error code `KEY_REUSED_DIFFERENT_PAYLOAD`, `canonicalJson`. OQ-E4-5 (wire names of the ack levels) is answered here.
  - `openspec/changes/pos-device-credential-k2-extension` (E1): the device access token claims (`aud` `cc-suite`, `tenant_id`, `store_id`, `roles` `terminal` or `branch-relay`, `node_type` `terminal` or `branch_server`, `scopes` with one `store` item and, for a terminal, one `terminal` item). Used only to define the caller context; no token is parsed here.
  - Provider code on `main`, read only: `../CC_SUIT_TENANT_ADMIN/contracts/k9/heartbeat.v1.schema.json` and `heartbeat-ack.v1.schema.json` (checked: the heartbeat acknowledgement carries no per-key data, which is why this change adds a status query), the K4 compatibility header `X-Feed-Max-Schema-Version` of `../CC_SUIT_MAESTRA` (pattern for the sync version header).
- **Owned paths** (lane 0A, `parallel-plan.md` section 6): `contracts/sync-v1/**` (including `propagation-budget.vectors.json`), `packages/sync-core/{conformance,src/contract}/**` (including `src/contract/propagation-budget.ts`). Also, as part of the 0A skeleton and the root files it owns: `packages/sync-core/package.json` (an `exports` map and nothing else), the barrel `packages/sync-core/src/index.ts`, `scripts/check-sync-contract.mjs`, and the README of `contracts/sync-v1` and `packages/sync-core`. `packages/sync-core/src/{client,hint}/**` belong to lane L9 and are not written here.

## Why

Exactly-once sales (risk R-3, acceptance criterion 2 of increment 2) cross three hops built by three lanes at the same time: the terminal queue (P14), the branch relay (P15) and the cloud ingest (P12). If each lane reads section 6.3 and 6.5 of `docs/pos-platform/02-technical-architecture.md` alone, they will differ on the answer shapes, the name of an ack level, what a gap answer looks like, or what happens when the same key arrives with another body. A single wire contract, one acceptance matrix with fixed numbers, and one conformance suite that the in-memory server passes (and every real ingest must pass) removes that room. The suite also proves it can fail, using deliberately broken servers, so a green run means something.

## What Changes

- **Wire contract `contracts/sync-v1/`**: `apiVersion` `1`, routes under `/sync/v1`, JSON Schemas (closed), examples, a manifest with SHA-256 hashes and a checker. Same contract at both hops (terminal to branch, branch to cloud, terminal to cloud when a store has no branch server).
  - **Batch upload** (`POST /sync/v1/uploads`): up to 100 items, 1,048,576 bytes; four kinds (`SALE`, `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT`); the idempotency key is `kind` + terminal id + monotonic sequence + UUID.
  - **Per-key answers**: `ACCEPTED`, `ALREADY_KNOWN`, `ACCEPTED_WITH_GAP`, `REJECTED` with one of 9 codes (the 8 of the first version and `BODY_KIND_INVALID`, A-12).
  - **Ack levels**: wire names `NOT_ACKNOWLEDGED`, `BRANCH_ACKNOWLEDGED`, `CLOUD_ACKNOWLEDGED` for the E4 integers 0, 1, 2, plus the **status query** that tells a terminal the level a key has reached.
  - **High-water mark query** with the local counter reported by the terminal (counter recovery and the rollback alert), and **gap confirmation**.
  - **Quarantine reasons**: the exact string format stored in `UploadEntry.quarantineReason`.
  - **Recall claim** (store-wide recall of suspended sales, branch server only): publish, list, claim, release, complete, first claim wins.
  - **Errors, retry classes, limits, backoff constants and version skew** (`X-Sync-Api-Version`, `X-Sync-Max-Api-Version`, 426).
- **Ingest acceptance matrix**: the six rows (the five cases of the 6.3 table and the high-water-mark counter rule) with fixed example values, precedence, alerts and their severities.
- **Conformance suite and in-memory server** in `packages/sync-core/conformance/`: `runSyncConformance(name, factory, options)` with stable test ids, an in-memory server in two roles (`BRANCH`, `CLOUD`) plus a relay step, a chaos transport and a reference driver (test-only) that runs 200 scripted sales through it, and 8 deliberately broken servers (mutants) that must fail.
- **Duplicate protection layers**: `contracts/sync-v1/duplicate-layers.json`, a machine-checked map of L1 to L8 to the change that owns each layer and the test that proves it. L4 and L5 are proved by this suite.
- **Returns on the `SALE` kind (A-12)**: the body of a `SALE` item has the root member `kind` `SALE` or `RETURN`; the validator rejects other values with `BODY_KIND_INVALID`; no wire change.
- **Propagation budget function (A-13)**: `packages/sync-core/src/contract/propagation-budget.ts` (`propagationBudget`, `maxTerminalPollSeconds`) and `contracts/sync-v1/propagation-budget.vectors.json`, one owner (lane 0A) for P17 and P18.
- **Runtime constants** in `packages/sync-core/src/contract/` (browser-safe, no IO): key helpers, enums, ack level mapping, error and reject codes, limits, retry constants, TypeScript types generated from the schemas by hand-written types plus a schema/type consistency test.

No ingest service, no queue client, no relay, no SQL, no K5 schema, no UI. Those are P12, P14, P15, P13 and P14.

## Capabilities

### New Capabilities

- `sync-wire-contract`: version, routes, batch envelope, keys, kinds, answers, errors, limits, retry classes, skew.
- `sync-ack-and-high-water-mark`: ack level names, status query, high-water mark, gap confirmation, quarantine reasons, counter recovery.
- `sync-ingest-acceptance-matrix`: the six rows, precedence, alerts, tenant and store scoping, durability before ack.
- `sync-recall-claim`: store-wide recall claim protocol.
- `sync-conformance-suite`: in-memory server, suite, chaos transport, reference driver, mutants.
- `sync-duplicate-protection-layers`: L1 to L8 registry and its checks.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. No dependency is added (Ajv is installed by E3; the runtime constants use none).
- `packages/sync-core/src/contract` is bundled in the terminal, so it compiles under the browser profile (`lib: ["ES2022"]`, `types: []`). The conformance folder and the in-memory server are outside `src/` and never bundled.
- P12, P14 and P15 each add one test file that calls `runSyncConformance` against their implementation. A lane cannot ship an ingest that fails it.

## S-1 amendments carried (S-3 pass, 2026-12-04; additive, version stays 1.x)

A-12 returns on the `SALE` upload kind (`BODY_KIND_INVALID`, 9 reject codes, 20 quarantine strings); A-13 propagation budget function and vectors (consumers P17 and P18). See `design.md` "S-1 amendment log".

## Open questions and findings (defaults in `design.md`)

OQ-E5-1 the "six rows" of the plan against the five rows of the 6.3 table; OQ-E5-2 ack level wire names; OQ-E5-3 batch and item limits; OQ-E5-4 keys of the non-sale kinds; OQ-E5-5 same key with a different body; OQ-E5-6 terminal to store binding at ingest; OQ-E5-7 recall claim lease; OQ-E5-8 alert severities; OQ-E5-9 per-key acknowledgements outside the K9 heartbeat; OQ-E5-10 gap confirmation; OQ-E5-11 version scheme; OQ-E5-12 terminal id format; OQ-E5-13 subpath aliases of `sync-core`.
Inputs needed that no S-1 contract provides: see `design.md` section "Needed but not in a frozen input".
