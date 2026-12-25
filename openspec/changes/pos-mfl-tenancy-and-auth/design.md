# Design: MFL tenancy and auth (M03)

## Context

TENANT_ADMIN (Phase 1, after E2) already has the plumbing: a router, `tenant-transaction.ts` that sets `app.tenant_id` per transaction, a K2 verifier for user tokens (`src/auth/verify-tenant-token.ts`), a K1 consumer (`src/k1/*`) and the tenant-table template with forced RLS. `architecture.md` "Placement decisions" says to copy them into both new repos, with a header naming the source, and to promote them to a shared package after Phase 2 (R-12). E1 adds the device access token to K2.

## Goals / Non-Goals

**Goals**: one `cloud-kit` that every MFL cloud service imports; a tenant that exists only after `tenant-activated` and stops working on `tenant-suspended`; tokens verified with the K2 rules; isolation proven by the shared harness; credentials for the cloud instance toward the outbox and fiscal-config and for the outbox toward fiscal-config (two audiences, A-23).
**Non-Goals**: LAN proof verification (M06); user interfaces; business routes; AWS messaging adapters (the K1 source is a port with a JSONL adapter and catch-up, as in Phase 1).

## Decisions

### D1. Copy list and provenance

`cloud-kit/src/` folders: `http/` (7 files), `db/` (4), `auth/` (3 copied, plus new files in D2), `config/` (2), `lambda/` (the `api.ts` pattern generalised: `toLambdaHandler(router, deps)`), `errors/` (the E7b envelope). Every copied file starts with `// Copied from ../CC_SUIT_TENANT_ADMIN/<path> at <commit>; see PROVENANCE.json`. `PROVENANCE.json` lists `{ path, source, sourceSha256, commit }`. A test (sibling present) recomputes the source hashes and prints a **warning** (not a failure) when the sibling moved on; a test fails when a header or an entry is missing. Edits after the copy are expected (envelope, codes): `PROVENANCE.json` marks each file `copied` or `adapted`.

Differences from the source: error envelope is `{ error: { code, message, correlationId, details } }` (E7b D2, with `details` null or object) not the TENANT_ADMIN `{ error: { code, message } }`; the `X-Correlation-Id` header is echoed or generated; every response has `Cache-Control: no-store`; body cap 1,048,576 bytes by default and a per-route override (E7b D11).

### D2. Token verification

Two verifiers, one JWKS client.

| Token | Checks | Result |
|---|---|---|
| user (`userToken`) | RS256 or ES256 per `kid`; header `typ` `JWT`; `iss` equals configured issuer; `aud` `cc-suite`; `nbf` and `iat` within 60 s skew; `exp` without skew; `ver` 1; `tenant_id` present; **no `node_type` claim** (E1 D8: a device token on a user route is `UNAUTHENTICATED`) | `UserPrincipal { tenantId, sub, roles, scopes }` |
| device (`deviceAccessToken`) | same, plus `node_type` in the route's accepted list (`terminal`, `branch_server`), `store_id` present, `generation` integer at least 1, `cnf.jkt` present, role matches node type (`terminal` with `terminal`, `branch-relay` with `branch_server`); `sub` equals a path id when the route says so | `DevicePrincipal { tenantId, storeId, nodeType, nodeId, generation, jkt }` |

JWKS client: https only (a config value with `http:` fails startup except `localhost` in stage `local`), fetch timeout `JWKS_TIMEOUT_MS` 3,000, size cap `JWKS_MAX_BYTES` 65,536, cache lifetime from `Cache-Control: max-age` capped at 300 s (K2 contract), at most one forced refetch per 30 s on an unknown `kid`, and a stale-while-error rule: a cached set is used for up to 1,200 s past expiry when the fetch fails (K2 key rotation keeps a retiring key published for token life plus max-age, 900 + 300 = 1,200 s, `docs/contracts.md` K2). Numbers are placeholders except 300 and 1,200, which come from the K2 contract text. A request with no usable key set answers `AUTH_UNAVAILABLE` (503), never accept-all.

Permissions (E7b D2, 13 names) and roles: `fiscal-admin` holds all 13; `tenant-owner` and `auditor` hold `fiscal.read` and `fiscal.outbox.read`; a write permission implies `fiscal.read`. `requirePermission(name)` returns `FORBIDDEN` (403) when absent; a token with no `fiscal.*` role gets `FORBIDDEN`, never `NOT_FOUND`. Scope of the three: a tenant token is tenant-wide (K2 1.0 issues the tenant scope only).

### D3. Tenant transaction

`withTenant(pool, tenantId, work)` opens a transaction, runs `SELECT set_config('app.tenant_id', $1, true)` (parameterised), runs `work` and commits. The tenant id is validated as a lower-case UUID before the call. No other path sets the setting. `tenantTransaction` of the sibling is copied with its test that two concurrent transactions of different tenants never see each other's rows.

### D4. K1 consumer and tenant state

The K1 logic is written once in `packages/cloud-kit/src/k1/` (pure `parseK1Envelope`, `decideTenantEvent`, `handleK1Batch` over a `TenantStateStore` port, `requireActiveTenant`, the replay-kit based test helpers) because the cloud instance (M07) and the outbox (M09) each keep their own tenant state in their own database and need the same rules. This service supplies the PostgreSQL `TenantStateStore` and the changelog; the other two copy the two changesets below into their own changelog folders (their lanes own those folders). `services/fiscal-config/src/k1/` holds only the store, the hooks and the wiring.

Tables (changelog `core/`, from the tenant-table template, `tenant_id` column, forced RLS, grants to `mfl_fiscal_app`, policy for `mfl_migrator`):

| File | Table | Columns |
|---|---|---|
| `0001-tenant-state.sql` | `tenant_state` | `tenant_id uuid PRIMARY KEY`, `status` (`active`, `suspended`), `country_code`, `country_profile_version`, `entitlements_version`, `last_k1_version`, `created_at`, `updated_at` |
| `0002-k1-event-seen.sql` | `k1_event_seen` | `event_id uuid PRIMARY KEY`, `tenant_id`, `version`, `received_at` |

`decideTenantEvent(event, current, alreadySeen)` is the pure rule of the sibling: duplicate event id gives `duplicate`; an event for an unknown tenant other than `tenant-activated` gives `reject UNKNOWN_TENANT`; `version <= last_k1_version` gives `stale`; otherwise `apply`. The batch handler runs each event in one transaction (insert seen row, upsert state) under `withTenant(event.tenant_id)`. Delivery is at least once and may reorder; the replay kit of `vendor/k1/` delivers each golden event twice and the state after two deliveries equals the state after one. Catch-up: when `last_k1_version` is behind, the consumer reads `GET /k1/tenants` (ADMIN, `X-Service-Key` locally) page by page (at most 100 per page, `docs/contracts.md`); the adapter is a port (`K1CatchUpSource`) with a fake. The tenant partition is the `tenant_state` row: other modules read defaults lazily (E7b `version: 0` convention) so activation creates one row, not a set of default rows (OQ-M03-5).

`requireActiveTenant(tenantId)`: no row gives `TENANT_NOT_ACTIVE`; `suspended` gives `TENANT_SUSPENDED` (both 403, E7b D9; a test reads the status from `services/fiscal-config/openapi/error-codes.v1.json`). It is applied to every route that has a user or device token. Suspension does not revoke leases (OQ-M03-4): new leases, new deliveries and signing in the cloud stop at once, a branch instance stops at its lease expiry or on a lease revocation done by the administrator; this is a stated residual risk of local signing (doc 3 section 7.4) and not a defect of this change.

### D5. Service credentials (OQ-AP-5, OQ-M03-3)

`instanceCredential` is a compact JWS, header `{"alg":"ES256","typ":"mfl-instance+jwt","kid":<jkt>}`, payload `iss` `mfl-fiscal-config`, `aud`, `sub`, `tenant_id`, `scopes`, `iat`, `exp`, `jti`, and one of `instance_kind` or `subject_kind`. **One audience per credential, one credential per target** (S-1 amendment A-23, E7b scheme `instanceCredential`):

| `aud` | Target | `sub` and kind claim | `scopes` (subset of) | Used on |
|---|---|---|---|---|
| `mfl-outbox` | outbox (M09) | `sub` = `instanceId`, `instance_kind` `cloud` | `outbox.relay`, `outbox.registry.read`, `outbox.registry.write`, `outbox.status.read` | `relayDocuments`, `publishRegistryEntries`, `lookupRegistryKey`, `getSubmissionStatuses` |
| `mfl-fiscal-config` | fiscal-config (M04, M12 handlers) | `sub` = `instanceId`, `instance_kind` `cloud` | `fiscal.bundle.read`, `fiscal.bundle.acknowledge` | `getCloudProvisioningBundle`, `acknowledgeCloudProvisioning` (A-16) |
| `mfl-fiscal-config` | fiscal-config (M04 handler) | `sub` = `outbox`, `subject_kind` `outbox` (no `instance_kind`) | `fiscal.ledger.write` | `applyLedgerEvents` (A-17) |

The scope names of the `mfl-fiscal-config` rows are working names fixed here (E7b names the audience and the kind, not the scopes). A credential of one audience is refused with `UNAUTHENTICATED` by a verifier configured for the other; a credential with the right audience and the wrong kind or scope is 403 `SCOPE_VIOLATION`; the `sub` of an instance credential must equal the path `instanceId` of the operation. `verifyInstanceCredential(token, { audience, requiredScope, instanceKind? | subjectKind? })` checks signature, `iss`, `aud`, `typ`, `exp`, scope and the kind claim, and returns `InstancePrincipal`. Lifetime default 30 days (2,592,000 s) for each audience, placeholder. The signing key is an ES256 key of fiscal-config held in custody config (`MFL_SERVICE_SIGNING_KEY_REF`, resolved by a port; the key never reaches a log); verifiers hold only the public JWK from stage parameters (`MFL_SERVICE_VERIFY_JWKS`), the same set for both audiences. Verification is stateless so the outbox (another database) needs no call to fiscal-config. Revocation: expiry, plus rotation of the verification key (blunt, accepted for Phase 2; a denylist keyed by `jti` is the first extension if the security review asks, OQ-M03-3). Rotation re-mints every credential in use: the runbook lists three credentials per tenant (cloud instance toward the outbox, cloud instance toward fiscal-config, outbox toward fiscal-config) and the CLI mints one per call. Issuance is an internal function `mintInstanceCredential` of fiscal-config and a CLI `npm run credential:mint -w @cc-suit/fiscal-config -- --audience <aud>` (no HTTP route: E7b has none; finding F-2 accepted, see D5.3). A user token or a device token presented here is refused and the reverse.

D5.3 the `cloud` instance record (finding F-2, accepted: E7b has no operation for it; an internal function and the CLI create the record and the credentials; fallback: a later E7b amendment adds an operation whose handler body is the same function): M04 creates the `instance` table (leases reference it), so the function that inserts the single `cloud` instance row of a tenant (id deterministic: UUIDv5 of `tenant_id` and the string `cloud`) is written in M04 and called by the K1 handler of this change on `tenant-activated` **through a registered hook** (`onTenantActivated` list in `services/fiscal-config/src/k1/hooks.ts`, empty here, filled by M04). Default taken so that M03 compiles before M04.

### D6. Harness and roles

`db/` grants: `mfl_fiscal_app` gets `SELECT, INSERT, UPDATE` on `tenant_state` and `INSERT, SELECT` on `k1_event_seen`, no `DELETE`; `mfl_migrator` owns. The harness registers both tables with `tenantColumn: 'tenant_id'`, row factories, and role `mfl_fiscal_app`. The audit test lists every table of the `public` schema of `mfl_fiscal` and fails on one that is not registered or lacks forced RLS. The leaky-runner self-test (a role without the policy sees rows) must fail the probe. The check runs with `--runInBand` through the slot script.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Copied plumbing diverges from the siblings | five variants | `PROVENANCE.json`, warning check, follow-up proposal after Phase 2 (R-12) |
| JWKS fetch abused | outage or SSRF | https only, host from config not from a token, timeout, size cap, refetch limit |
| Token confusion | device token acts as user | D2 refusals with a test per direction |
| 30-day service credential stolen | cloud instance impersonated | one audience and a scope set per credential (a stolen outbox credential does not open fiscal-config), key rotation runbook, short-term denylist option |
| K1 event lost | tenant never appears | catch-up port, `version` gap check logs and alerts |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M03-1 | JWKS numbers | D2 placeholders |
| OQ-M03-2 | K1 transport | port with JSONL adapter and catch-up, as TENANT_ADMIN |
| OQ-M03-3 | Credential lifetime and revocation | 30 days per audience, key rotation re-mints the three credentials per tenant |
| OQ-M03-4 | Suspension and leases | no automatic lease revocation |
| OQ-M03-5 | Meaning of "partition" | one `tenant_state` row |

## Build differences (MFL run 1, lane l4, 2026-12-25)

Found while building; the decisions above stay, these are the places where the build departs from the text.

1. **D1 copy list**: TENANT_ADMIN moved to `backend/` (Sequelize, layers, `utils`, `database`, zod) after this change was written. The named files `http/{body,cors,types}`, `db/{tenant-transaction,pool,tenant-id,errors}` and `auth/rsa.ts` no longer exist as such. Nothing was copied byte for byte: the files are `adapted` (router, correlation id, token verifier, K1 parser and decision, Lambda wrapper) or `new`, each with a `// Provenance:` header and an entry in `PROVENANCE.json`. There is no CORS file in `cloud-kit` (API Gateway answers CORS from `serverless.yml`) and no zod (plain checks).
2. **D2 user tokens**: `vendor/k2/` holds only device golden tokens, no golden tenant-user token. User-verifier tests sign run-time tokens with a generated key. The golden `missing-node-type` token (device claims, role `terminal`, no `node_type`) must be refused by the user verifier too, so the user verifier refuses any token that carries a device-only claim (`node_type`, `store_id`, `generation`, `cnf`), not only `node_type`.
3. **D4 tenant state**: the K1 consumer keeps no entitlement counters (`max_stores`, `max_terminals`); `tenant_state` holds the columns of the table only. The JWKS key set is read with `node:crypto`; no JOSE library is a dependency.
4. **D5**: the credential `kid` is the RFC 7638 thumbprint of the signing public key. The key port resolves `env:<NAME>` in stage local; the deployed resolver is not written (AWS).
5. **Database tests**: the root `db` project collects only the root folders, so `services/fiscal-config/jest.db.config.cjs` is the service project (run through the slot script). The shared harness is reached through a symlink `services/fiscal-config/test-support/shared` to the root `test-support/` because a relative import across a workspace root fails lint and the root `tsc` knows no alias. A `tsconfig.paths.json` alias would replace the link (request to the orchestrator).
6. **Serverless**: the routed `api` function is not added to `serverless.yml` because `tests/services/serverless.test.ts` (lane 0B) asserts that `health` is the only function. The handler `src/handlers/api.ts` exists; wiring it is a request to the orchestrator. Built `dist/src` does not bundle `@cc-suit/*` or `pg`: a bundling step for the routed function is also a request. **Resolved by the orchestrator (MFL run 1)**: the test allows `api` for fiscal-config only, `serverless.yml` declares it on `ANY /{proxy+}`, and `build-service.mjs` bundles `src/handlers/api.ts` with esbuild 0.25.12 into `dist/src/handlers/api.js`.
