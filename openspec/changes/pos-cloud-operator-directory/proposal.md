# POS cloud operator directory (P05): operators, roles, PIN verifiers, permission snapshot, device revocation list. No UI.

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P05 of `architecture.md`. Roadmap increment 2.1 (the cloud half of "roles and offline credentials"). S-2 group B.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.1.
- **Wave**: 2, lane L5, third change of the lane (lane order is P12, P05, P13, P16, see "Depends on").
- **Depends on**: E3 `pos-terminal-scaffold` (the `services/sync` stub, Liquibase master with the `operators/` folder, range 0200 to 0299, `vendor/k2/`). E1 contract (device token claims, user token without `node_type`). By lane order it also uses what P12 `pos-sync-ingest-service` builds first: `packages/cloud-kit` (router, `withTenant`, K2 verifier, Lambda wrapper) and the `services/sync` handler wiring. `architecture.md` lists only E3 and E1 as dependencies; see finding F-1 of `design.md`.
- **Depended on by**: P06 (terminal local verifiers, snapshot expiry, revocation list), P15 (branch relay of the snapshot and of the device revocation list), P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-device-credential-k2-extension` (E1): design D5 (device access token claims, `generation`, `cnf`), D8 (token confusion: a user token has no `node_type`, a device token has it), D13 (LAN model, revocation list left to P15).
  - `openspec/changes/pos-terminal-store-contract` (E4): `OperatorSnapshot` (including `roleDefinitions`, amendment A-4), `RoleDefinition`, `OperatorRecord` (design D3). The snapshot API answers exactly those member names.
  - `openspec/changes/pos-terminal-scaffold` (E3): `services/sync` stub, `db/changelog/operators/` with its `ranges.json` (0200 to 0299), tenant isolation harness, `check:service-changelogs`, and `vendor/k2/` (the K2 device credential fixtures copied from ADMIN `contracts/k2` by the orchestrator at the end of wave 0, amendment A-20; this change never creates it).
  - `openspec/changes/pos-sync-upload-contract` (E5): design D3 `CallerContext` is reused for the device routes (same four fields), nothing else.
  - Provider code on `main`, read only: `../CC_SUIT_TENANT_ADMIN/src/auth/principal.ts` (role `tenant_admin`, the pattern `requireTenantAdmin`), `../CC_SUIT_TENANT_ADMIN/db/templates/tenant-table.sql` (tenant table template).
- **Owned paths** (lane L5, `parallel-plan.md` section 6): `services/sync/src/operators/**`, `services/sync/db/changelog/operators/**` (range 0200 to 0299), `services/sync/contracts/operator-verifier/**` (new, inside `services/sync/**`), and, as part of the L5 service ownership, the route and function entries of `services/sync/serverless.yml` and the registration of its tables in the isolation harness of `services/sync`. No other path.

## Why

Cashiers sign in on a terminal that may be offline for hours (doc 3 section 8.5). The terminal needs a local verifier per operator and a permission snapshot with an expiry, and it needs the list of devices that must be refused on the LAN. Round 7 decided that the identity of cashiers is a POS-owned directory with no UI in Phase 2, while the identity of staff and tenant administrators stays in `CC_SUIT_ADMIN`. Nothing in the repository holds that directory today.

## What Changes

- **Operator directory API** (`/pos/v1`): create, list, read, change, reset PIN, deactivate and reactivate operators, and manage role definitions and the snapshot lifetime. Called with a K2 tenant-user token that has the role `tenant_admin` (no UI: the API is the interface).
- **PIN verifier**: the cloud receives a PIN once over TLS, derives a salted scrypt verifier (format, parameters and test vectors fixed here) and stores only the verifier. The verifier format is the contract with P06.
- **Permission snapshot API**: `GET /pos/v1/stores/{storeId}/operator-snapshot` for a device token of that store, in the member names of E4 `OperatorSnapshot`, plus `roleDefinitions` (a member of E4 `OperatorSnapshot` since amendment A-4), with `ETag` and 304.
- **Device revocation list**: a versioned list of revoked device credentials (node id and generation) per store, written by the tenant administrator API, read by the branch server (P15). It exists because no frozen contract carries revocations to the LAN (finding F-3).
- **Persistence**: 7 tenant tables in `services/sync` (`operators/` folder, 0200 to 0299) with forced row-level security.

No UI, no terminal code, no hashing on the terminal (P06), no K3 consumer, no ADMIN change.

## Capabilities

### New Capabilities

- `operator-directory-api`: operator and role administration, limits, audit, tenancy.
- `operator-pin-verifier`: verifier format, parameters, PIN rules, vectors, no secret in logs.
- `operator-snapshot-api`: snapshot content, expiry, revoked ids, version and ETag, device authorisation.
- `device-revocation-list`: revocation entries, versioned read, tenant administrator write.

### Modified Capabilities

None.

## Impact

- `services/sync` gains 7 tables and 15 routes (13 administrator routes, 2 device routes). `services/sync/package.json` gains no runtime dependency: scrypt is `node:crypto`.
- P06 reads `services/sync/contracts/operator-verifier/vectors.json` as a frozen input once this change is merged.
- Tax and SII statements: none. Where a number is a guess it is marked UNCONFIRMED in `design.md`.

## Open questions and findings (defaults in `design.md`)

OQ-P05-1 snapshot lifetime default; OQ-P05-2 PIN length and trivial PIN list; OQ-P05-3 scrypt parameters on weak terminals; OQ-P05-4 store scope of an operator; OQ-P05-5 permission names; OQ-P05-6 automatic fill of the device revocation list from K3. Findings F-1, F-3 and F-4: the dependency on P12, the missing source of device revocations, the verifier contract with P06. The former F-2 (role definitions in E4) and F-5 (K2 fixture path) are resolved by S-1 amendments A-4 and A-20.
