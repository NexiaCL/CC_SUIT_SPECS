# POS sync ingest service (P12): cloud tenancy and auth, `sync-store-pg`, ingest rules, quarantine answers, high-water mark

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P12 of `architecture.md`. Roadmap increment 2.4 (cloud half of "sync up"). S-2 group B. Risk R-3 (exactly-once sales), layer L5 of doc 3 section 6.10.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.4.
- **Wave**: 2, lane L5, first change of the lane (order P12, P05, P13, P16). Largest change of group B (size L).
- **Depends on**: E5 `pos-sync-upload-contract` (contract and conformance suite), E3 `pos-terminal-scaffold` (skeleton). The device token claims come from E1 (contract only; the issuer is not needed, tests sign tokens with a helper).
- **Depended on by**: P05, P13, P16 (same lane, they use `cloud-kit` and the `services/sync` wiring), P15 (imports `packages/sync-store-pg`), P20, P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-sync-upload-contract` (E5): all of it. `contracts/sync-v1/` (routes, schemas, examples, `MANIFEST.json`), `packages/sync-core/src/contract/` (constants, key helpers, codes), `packages/sync-core/conformance/` (`runSyncConformance`, `SyncServerUnderTest`, hooks `failNextCommit`, `restart`, `storedCount`, `alerts`, `flushAlerts`, `setNow`, `storedWriteCount`), design D2 (routes), D3 (`CallerContext`), D4 to D11 (keys, answers, ack levels, quarantine, high-water mark, matrix, durability, errors), `duplicate-layers.json` (layer L5).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): design D5 (device access token claims), D8 (token confusion), fixtures `vendor/k2/examples/device-golden-tokens.json` and `vendor/k2/examples/jwks.json` (the POS copy of ADMIN `contracts/k2` made by the orchestrator at the end of wave 0, S-1 amendment A-20; this change never creates it).
  - `openspec/changes/pos-terminal-scaffold` (E3): `services/sync` stub and `db/changelog/core/` (range 0001 to 0199), `packages/{cloud-kit,sync-store-pg}` stubs, `docker/initdb/01-roles.sql` (`pos_sync` and `pos_sync_app`), isolation harness, `check:service-changelogs`, `vendor/k2/` (A-20), `jose` installed in `services/sync` (A-22 d; this change adds no `jose` dependency of its own, the verifier uses `node:crypto`), port `POS_SYNC_PORT` 3300, the neutral handler type of `services/branch-server/src/http/neutral.ts` (OQ-E3-4 is answered here, design D2).
  - E5 amendment A-12 (inside the E5 entry above): `SALE_BODY_KINDS`, the reject code `BODY_KIND_INVALID`, `saleKindValidator` of the conformance fixtures; the real validator is built here.
  - `openspec/changes/pos-terminal-store-contract` (E4): only the type `UploadEntry` and `canonicalJson` of `@cc-suit/store-ports`.
  - Provider code on `main`, read only and copied with a header comment: `../CC_SUIT_TENANT_ADMIN/src/http/{router,types,body,cors,correlation-id}.ts`, `src/db/{tenant-transaction,pool,tenant-id}.ts`, `src/auth/verify-tenant-token.ts` (with the E1 `verifyDeviceToken`), `src/handlers/api.ts` (Lambda wrapper), `src/config/index.ts`, `db/templates/tenant-table.sql`. Copy source: the commit after E1 and E2 are merged (job rule R-12).
- **Owned paths** (lane L5, `parallel-plan.md` section 6): `packages/cloud-kit/**`, `packages/sync-store-pg/**`, `services/sync/**` outside the folders of other changes of the lane (`src/operators/`, `db/changelog/operators/` belong to P05, `src/events/`, `db/changelog/events/` and `contracts/k5/**` to P13, `db/changelog/reporting/` to P20), that is `services/sync/src/{core,http,handlers,config}/**`, `services/sync/db/changelog/core/**` (0001 to 0199), `services/sync/serverless.yml`, `services/sync/serverless/params.*.yml`, `services/sync/tests/**`.

## Why

The cloud receiver is the system of record for sales (ack level 2). Three lanes build against one contract (E5); this change is the real PostgreSQL receiver that must pass the same suite as the in-memory server, and it creates the plumbing (`cloud-kit`) that the operator directory, the K5 events and the hint gateway need. If ingest is wrong a sale is lost or counted twice, which is the highest-severity data risk of the platform.

## What Changes

- **`packages/cloud-kit`** (new code, copied pattern): neutral HTTP types and router, `withTenant`, config loader, Lambda wrapper, K2 verifier for user tokens and device tokens (JWKS over https only, timeout, size cap, `typ` and `iss` checks), and a test token signer. Browser-free, no AWS SDK.
- **`packages/sync-store-pg`**: the PostgreSQL receiver of the six matrix rows, the real sale body validator (identity members and the root `kind` `SALE` or `RETURN`, reject code `BODY_KIND_INVALID`, amendment A-12), the status query, high-water mark, gap confirmation and alert records, plus the neutral HTTP handlers of the four receiver routes that the cloud and the branch server both use. Four tenant tables with forced RLS.
- **`services/sync`**: `serverless.yml` (frameworkVersion 3, nodejs22.x), one `api` function with six `httpApi` events (4 receiver routes, 2 patterns that answer 404 `NOT_SUPPORTED` for the recall routes), per-stage params files, local dev server on 3300, tests.
- **Conformance**: the real receiver passes `runSyncConformance` in role `CLOUD` (all blocks, both chaos transports) and the layer proof L5.

No terminal client (P14), no branch relay (P15), no K5 events (P13), no operator directory (P05), no reporting (P20), no real AWS resource.

## Capabilities

### New Capabilities

- `cloud-kit-tenancy-auth`: the shared cloud plumbing and the K2 token verifier modes.
- `sync-store-pg`: tables, rules in SQL terms, concurrency, alerts, durability, conformance.
- `sync-ingest-http-api`: the HTTP adapter, headers, errors, limits, packaging and the dev server.

### Modified Capabilities

None.

## Impact

- `package-lock.json` is orchestrator-owned: this change adds dependencies only to its own workspaces (`pg`, `ajv` already in the root, `zod` if the config loader uses it) and reports them; `worktreeDeps` is `install` for this lane.
- `packages/cloud-kit` is copied again into `CC_SUIT_MFL` by M03 (three copies become five, risk R-12). A provenance file lists the source commit and file hashes so the copies can be compared.
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P12-1 sale body validator; OQ-P12-2 alert delivery; OQ-P12-3 isolation of the alert sink when the batch rolls back; OQ-P12-4 `cloud-kit` copy provenance; OQ-P12-5 body storage as text plus generated jsonb. Findings F-1 to F-5 and F-7: where the shared HTTP handlers live, the sale body shape, no read role for reporting, the branch DDL copy, loopback JWKS in local stage, the extension points P15 needs. The former F-6 (path of the K2 fixture copy) is resolved by S-1 amendment A-20.
