# Design: POS cloud operator directory (P05)

Sources: `docs/pos-platform/02-technical-architecture.md` sections 8.4 (local credential protection), 8.5 (offline credentials, snapshot, revocation list); `architecture.md` "Placement decisions" (operator records), D-4, OQ-P2-4; round 7 of `factory/jobs/003-pos-platform-discovery/answers.md` (POS-owned directory, no UI); frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

The terminal verifies a cashier PIN against a local verifier (doc 3 section 8.4: salted, memory-hard hash) and stops starting new sales when the permission snapshot has expired (8.5). E4 fixed the terminal side shape (`OperatorSnapshot { meta { snapshotVersion, issuedAt, expiresAt, receivedAt }, operators[], revokedOperatorIds[], roleDefinitions[] }` with `RoleDefinition { roleId, permissions, limits: Record<string, string> }` since amendment A-4, `OperatorRecord { operatorId, displayName, roles[], verifier, supervisorVerifier, active }`). This change builds the cloud side that produces that shape. The hashing on the terminal and the lockout policy are P06.

## Goals / Non-goals

Goals: an API a tenant administrator can drive with curl, a snapshot a terminal can store without translation, a verifier format two lanes can implement from vectors, a revocation list the branch server can pull.
Non-goals: a screen (no UI in Phase 2), the terminal verification code, the K3 consumer, staff identity, the permission catalogue (P01 owns the names), the branch relay (P15).

## D1. Routes (all under `/pos/v1`, JSON, UTF-8, `apiVersion` is the path)

| # | operationId | Method and path | Caller | Notes |
|---|---|---|---|---|
| 1 | `createOperator` | `POST /pos/v1/operators` | tenant admin | 201. Body `{displayName, roles[1..8], storeIds[0..200], pin, supervisorPin?}`. `storeIds` empty means every store of the tenant |
| 2 | `listOperators` | `GET /pos/v1/operators?limit&cursor&status` | tenant admin | `limit` 1 to 200, default 50; ordered by `displayName`, `operatorId`; no verifier in the answer |
| 3 | `getOperator` | `GET /pos/v1/operators/{operatorId}` | tenant admin | `ETag` is the row version |
| 4 | `updateOperator` | `PATCH /pos/v1/operators/{operatorId}` | tenant admin | `If-Match` required (428 without it, 412 on mismatch). Fields `displayName`, `roles`, `storeIds` |
| 5 | `resetOperatorPin` | `POST /pos/v1/operators/{operatorId}/pin` | tenant admin | 204. Body `{pin?, supervisorPin?, clearSupervisorPin?}` at least one |
| 6 | `deactivateOperator` | `POST /pos/v1/operators/{operatorId}/deactivation` | tenant admin | 200, repeat answers 200 with the same state |
| 7 | `reactivateOperator` | `POST /pos/v1/operators/{operatorId}/reactivation` | tenant admin | 200; removes the id from the revoked list |
| 8 | `putRole` | `PUT /pos/v1/roles/{roleId}` | tenant admin | Body `{permissions[0..200], limits{0..5}}`; `roleId` `^[a-z][a-z0-9_]{1,31}$` (lowercase, the pattern P06 validates; the ids of the P01 default table are `cashier`, `supervisor`, `manager`); limit names from the closed set of 5 in D3, values decimal strings |
| 9 | `listRoles` | `GET /pos/v1/roles` | tenant admin | at most 50 roles |
| 10 | `getDirectorySettings` / `putDirectorySettings` | `GET`, `PUT /pos/v1/settings` | tenant admin | `snapshotTtlHours` integer 1 to 720, default 72 (OQ-P05-1) |
| 11 | `getOperatorSnapshot` | `GET /pos/v1/stores/{storeId}/operator-snapshot` | device | terminal or branch server of that store |
| 12 | `listDeviceRevocations` | `GET /pos/v1/stores/{storeId}/device-revocations?since=<version>` | device | branch server or terminal of that store |
| 13 | `createDeviceRevocation`, `liftDeviceRevocation` | `POST /pos/v1/device-revocations`, `POST /pos/v1/device-revocations/{revocationId}/lifting` | tenant admin | 201 and 200 |

The service wires 15 `httpApi` events: 13 administrator events (rows 1 to 10 with `settings` as two methods, and row 13 as two paths) and 2 device events (rows 11 and 12). A test lists the events of `serverless.yml` and checks the count and the split.

Authentication. Administrator routes: `Authorization: Bearer <K2 user token>`, verified by the cloud-kit verifier of P12: `aud` `cc-suite`, `tenant_id`, role `tenant_admin`, and the token has no `node_type` (E1 D8). The tenant is the token's `tenant_id`, never a body or path value. Device routes: a K2 device access token (E1 D5), `node_type` `terminal` or `branch_server`, and `store_id` equal to the path `storeId` (403 `STORE_MISMATCH` otherwise). A device token on an administrator route and a user token on a device route are 401 `UNAUTHENTICATED`.

## D2. Tables (changelog folder `operators/`, files `0200` to `0299`; every table is tenant scoped with forced RLS, template `tenant-table.sql`)

| Table | Purpose | Key columns |
|---|---|---|
| `pos_operator` | One row per cashier or supervisor | `tenant_id`, `operator_id` uuid pk part, `display_name` (1 to 64), `roles` text[], `verifier` text, `supervisor_verifier` text null, `active` bool, `row_version` int, `created_at`, `updated_at`, `deactivated_at` null |
| `pos_operator_store` | Store scope (empty set means all stores) | `tenant_id`, `operator_id`, `store_id` |
| `pos_role` | Role definitions | `tenant_id`, `role_id`, `permissions` text[], `limits` jsonb, `row_version` |
| `pos_directory_state` | One row per tenant: counter and settings | `tenant_id` pk, `snapshot_version` bigint >= 0, `snapshot_ttl_hours` int, `device_revocation_version` bigint >= 0 |
| `pos_operator_revocation` | Deactivated or removed operator ids kept for the revoked list | `tenant_id`, `operator_id`, `revoked_at` |
| `pos_device_revocation` | Revoked devices | `tenant_id`, `revocation_id` uuid, `store_id`, `node_id`, `node_type`, `generation` int >= 1, `revoked_at`, `reason` (max 120) null, `lifted_at` null, `version` bigint |
| `pos_directory_audit` | Append-only audit | `tenant_id`, `audit_id`, `at`, `actor_sub`, `action`, `target_id`, `detail` jsonb (names and ids only, never a PIN, a verifier or a token). A trigger refuses UPDATE and DELETE |

Seven tables. A tenant has at most 5,000 operators (409 `OPERATOR_LIMIT_REACHED`), 50 roles, 200 device revocations that are not lifted (409 `REVOCATION_LIMIT_REACHED`).
`pos_directory_state.snapshot_version` increases by one in the same transaction as any change that alters a snapshot: create, update, PIN reset, deactivate, reactivate, role put, settings put. `device_revocation_version` increases with each create or lift.

## D3. Snapshot content (route 11)

```
200 { apiVersion: "1",
      meta: { snapshotVersion, issuedAt, expiresAt },      // E4 names; receivedAt is set by the terminal
      operators: [ { operatorId, displayName, roles, verifier, supervisorVerifier|null, active: true } ],
      revokedOperatorIds: [ ... ],
      roleDefinitions: [ { roleId, permissions, limits } ] }   // E4 RoleDefinition (amendment A-4)
```
`issuedAt` is the server clock at the answer; `expiresAt = issuedAt + snapshot_ttl_hours`. `operators` holds the active operators whose store scope is empty or contains `storeId`. `revokedOperatorIds` holds ids in `pos_operator_revocation` whose `revoked_at` is within the last 30 days (OQ-P05-1: at least the longest accepted TTL of 720 h = 30 days), so a terminal with the longest snapshot still learns of a revocation. `roleDefinitions` holds the roles used by the returned operators, one `RoleDefinition { roleId, permissions: string[], limits: Record<string, string> }` each, the member names and types of E4 (amendment A-4). `limits` names are the five that the terminal evaluates (P01 `LIMIT_OF`, P06 `policyTableFrom`): `maxDiscountPercent`, `maxLineVoidAmount`, `maxCashMovement`, `maxReturnAmount`, `maxVarianceAmount`; values are `DecimalString` (`^-?\d+(\.\d+)?$`, E4), so `PUT` refuses an integer JSON number. The role write refuses any other limit name (422 `LIMIT_NAME_UNKNOWN`), so P06 never counts an unknown name for data that P05 produced. A limit that a role does not set is absent, and P06 treats it as zero. The snapshot list is empty when no operator is returned. A 304 never moves `expiresAt` (the terminal asks unconditionally after half of the lifetime, P06 D2).
`ETag` is `"<snapshotVersion>-<storeId>"`. `If-None-Match` equal gives 304 with no body; `Cache-Control: no-store` on 200 (the body holds verifiers). A snapshot of 5,000 operators is about 2 MB (about 0.4 KB per operator: two verifiers of 89 characters, a name of up to 64, roles and punctuation), under the 6 MB Lambda response limit. The route answers 413 `SNAPSHOT_TOO_LARGE` when the serialised body would exceed 4 MiB, instead of failing in the platform. The limit of 5,000 operators keeps that unreachable, so a unit test exercises the guard with a lowered limit.

## D4. PIN verifier (capability `operator-pin-verifier`)

Format, 89 characters for the default parameters: `scrypt$N=32768,r=8,p=1$<salt>$<hash>` with salt 16 random bytes and hash 32 bytes, both base64url without padding (22 and 43 characters). Memory per derivation is 128 x 32,768 x 8 = 33,554,432 bytes (32 MiB). Node's default `maxmem` is exactly that and `crypto.scrypt` refuses it (`ERR_CRYPTO_INVALID_SCRYPT_PARAMS`, checked on Node 22), so the cloud passes `maxmem: 67108864`. One derivation took 83 ms on the author's development machine (informational, not a requirement).
Why scrypt: it is in `node:crypto` (no native module in a Lambda package), memory hard, and a pure TypeScript implementation exists for the terminal runtime (P06 chooses it; `@noble/hashes` is the candidate). The parameters live inside the string, so a later change raises them without a format change. A PIN has 4 to 8 digits, so the verifier protects against casual reading and not against offline guessing by a determined holder of the snapshot: the terminal store is encrypted (doc 3 8.4) and the lockout is local (P06). This limit is stated, not hidden (OQ-P05-3).
PIN rules (OQ-P05-2): digits only, length 4 to 8, not all the same digit, not a straight ascending or descending run of the whole length. 400 `PIN_REJECTED` with a reason code and no echo of the value.
`supervisorVerifier` uses the same format with its own salt, and its PIN must differ from the login PIN of the same operator (400 `PIN_REJECTED`, reason `SAME_AS_LOGIN_PIN`; compared by deriving with the stored salt).
Test vectors (`services/sync/contracts/operator-verifier/vectors.json`, committed, no real PIN): PIN `483920` with salt bytes 0x00 to 0x0f gives `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$zTXJLH7dC5ccu9ddBnpYBlNsSIonv8xACaTbuOeKKAc`, and PIN `0000` with the same salt (a low-level derivation: the PIN rules of the create route would refuse this PIN) gives `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$8lgyWvFmUnPn8WM87XfdGJ2fg3KkrluP7lNPb8UUrrQ` (both recomputed with Node 22 for this design; the build recomputes them and fails if they differ). The file also holds 4 invalid strings that a verifier must refuse (wrong prefix, `N` not a power of two, salt of 15 bytes, hash of 31 bytes).

## D5. Device revocation list (routes 12 and 13)

An entry blocks every access token of that device whose `generation` is at most the entry's `generation` (a re-enrolled device has a higher generation and is not blocked). Answer of route 12: `{apiVersion, version, entries: [{revocationId, nodeId, nodeType, generation, revokedAt, liftedAt|null}]}` with the entries whose `version` is above `since` (0 returns all, including lifted ones in the last 30 days so a branch server can drop them). `version` is `device_revocation_version`. Maximum 200 entries per answer; above that the answer carries `hasMore: true` and the client asks again with the last version.
Source of the entries (finding F-3): an administrator call (route 13). The automatic source would be a K3 `terminal-retired` consumer in POS, which `architecture.md` does not plan for Phase 2; the manual route is the Phase 2 default and the LAN bound without an entry is token life plus `LAN_TOKEN_GRACE_SECONDS` (E1 D13): 600 + 86,400 = 87,000 s, 24 h 10 min with the defaults (OQ-P05-6).

## D6. Audit and logs

Every write inserts one `pos_directory_audit` row in the same transaction. Logs carry `operatorId`, the route and the status, never a PIN, a verifier, a token or a request body (a test captures logs for a create with PIN `483920` and finds 0 occurrences of `483920`, of `scrypt$` and of the token).

## D7. Findings: needed but not in a frozen input

Resolved by S-1 amendment A-4: the former F-2 (role definitions and limits are `OperatorSnapshot.roleDefinitions` of E4). Resolved by S-1 amendment A-20: the former F-5 (K2 fixtures are read from `vendor/k2/`, copied from ADMIN `contracts/k2` by the orchestrator at the end of wave 0, gate W0; tests use `vendor/k2/` as the fixture path and the `signTestToken` helper of `cloud-kit` for claims the fixtures do not cover; this change does not create the folder). The numbers F-1, F-3 and F-4 are kept.

| # | Finding | Resolution here |
|---|---|---|
| F-1 | `architecture.md` lists P05 as dependent on E3 and E1 only, but the service needs `cloud-kit` and the handler wiring that P12 builds first in the same lane. | Dependency on P12 by lane order is written in `proposal.md`. If the orchestrator wants P05 earlier, `cloud-kit` must move into E3. |
| F-3 | No frozen contract delivers device revocations to the POS cloud or the LAN (E1 D13 and OQ-E1-11 leave the branch list to P15). | Route 12 and 13 (D5). |
| F-4 | The verifier format is a contract between P05 (producer) and P06 (verifier) that no S-1 change fixes. | D4 and the vectors file, to be vendored by P06 as a frozen input. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P05-1 | Snapshot lifetime | 72 hours per tenant, range 1 to 720. UNCONFIRMED against the stores' offline duration (Q8 open). Revoked ids kept 30 days |
| OQ-P05-2 | PIN length and trivial PINs | 4 to 8 digits, all-same and straight runs refused. UNCONFIRMED against the customer's policy |
| OQ-P05-3 | scrypt cost on cheap terminals | N 32768, r 8, p 1. P06 measures on the reference terminal and may ask for a lower N through a spec update (the string carries the parameters) |
| OQ-P05-4 | Store scope of an operator | Empty set means every store of the tenant; otherwise the listed stores |
| OQ-P05-5 | Permission and limit names | Permissions are free strings `^[a-z][a-z0-9_.-]{1,63}$` (the catalogue is `pos-core`, P01, and a later check can tighten validation). The hyphen is part of the class because the catalogue holds `return.retired-product`; the first pattern of this row left it out and the service refused that permission (found 2026-12-22 by the first real use of the tenant console screen). Role ids `^[a-z][a-z0-9_]{1,31}$`. Limit names are the closed set `maxDiscountPercent`, `maxLineVoidAmount`, `maxCashMovement`, `maxReturnAmount`, `maxVarianceAmount` (the names P01 and P06 use; closes P06 finding 6), values `DecimalString` |
| OQ-P05-6 | Source of device revocations | Administrator route; K3 `terminal-retired` consumer is a follow-up |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| A leaked snapshot allows offline PIN guessing (4 to 8 digits) | Cashier impersonation on a stolen copy | `Cache-Control: no-store`, TLS, encrypted terminal store, local lockout (P06), 72 h expiry, PIN reset invalidates by version. Stated as accepted |
| Revocation reaches a terminal only at its next sync | A revoked cashier works until then | Bounded by the snapshot expiry (doc 3 8.5); reported, not hidden |
| scrypt in a Lambda uses 32 MiB per derivation | Memory spike on a burst of creates | Function memory 512 MB, concurrency of the administrator function limited to 5 (infrastructure), one derivation per request except the pair (login and supervisor PIN) run in sequence |
| Forgotten device revocation entry | A retired terminal keeps LAN access until token life plus grace | Stated bound; follow-up K3 consumer |
