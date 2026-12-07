# POS terminal operators and offline credentials (P06): local verifiers, snapshot expiry, supervisor approvals, revocation

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P06 of `architecture.md`. Roadmap increment 2.1 (roles and offline credentials). Acceptance criterion 7, risk R7 of the roadmap (stale or revoked credentials used offline), doc 3 sections 8.4 and 8.5.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.1.
- **Wave**: 3. Lane L9 (with P14 and P18), after lane L1 is merged (the plan: `operator.sqlite.ts` "range 6xx, after L1 merged").
- **Depends on**: P01 (`evaluatePermission`, `Approval`, `recordApproval`, `recordUploadedEvent`), P04 (`DeviceAuth`, the lease, `createLanFetch`, `recoverLanAuth`, `FetchLike` (alias of `HttpPort['fetch']`, A-8), the credential; P04 is the single owner of the LAN proof, A-2), P05 (the snapshot route and the verifier format), P01 `checkout/context.ts` (the abstract classes `OperatorContext`, `SaleStartGate` and `ApprovalRequester` that this change implements), E4 (`OperatorRepository` with `getRoleDefinitions` and `OperatorSnapshot.roleDefinitions`, A-4; the pre-created `src/adapter/repositories.ts`, A-10), E3 (`@noble/hashes` installed, A-22 b), P02 (SQLite adapter and runner).
- **Depended on by**: P19 (offline-approvals view reads the events written here), P23 (criterion 7 acceptance).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-terminal-store-contract` (E4): `OperatorRepository` (`replaceSnapshot`, `getSnapshotMeta`, `getOperator`, `listOperators`, `getRoleDefinitions`, `isRevoked`, `getAttemptState`, `recordFailedAttempt`, `clearAttempts`), `OperatorSnapshot` (with `roleDefinitions`), `RoleDefinition`, `OperatorRecord`, `AttemptState`, `HttpPort['fetch']` (through P04's `FetchLike`), `ClockPort`, `SecureRandomPort`.
  - `openspec/changes/pos-sync-upload-contract` (E5): the `AUDIT_EVENT` kind and key rule (through P01 `recordUploadedEvent`).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): the device token and LAN proof used by the snapshot request (through P04).
  - `openspec/changes/pos-cloud-operator-directory` (P05, group B, written in parallel, not an S-1 contract): D1 route 11 `GET /pos/v1/stores/{storeId}/operator-snapshot`, D3 snapshot content (`meta`, `operators`, `revokedOperatorIds`, additive `roleDefinitions`), `ETag` `"<snapshotVersion>-<storeId>"`, D4 verifier format `scrypt$N=32768,r=8,p=1$<salt>$<hash>` and `services/sync/contracts/operator-verifier/vectors.json`.
  - `openspec/changes/pos-branch-server-sync-relay` (P15, group B): the branch server serves the same snapshot path on the LAN.
- **Owned paths** (lane L9, `parallel-plan.md` section 6): `packages/pos-core/src/operators/**`, `apps/terminal/src/app/features/operator-login/**`, `packages/store-sqlite/src/repositories/operator.sqlite.ts` (replaces the E4 stub in place; `src/adapter/repositories.ts` is not edited, A-10), `packages/store-sqlite/src/migrations/identity/650-operator.sql` and `651-operator-attempt.sql` (range 650 to 699 of the identity folder, owned by L9 in the E3 lane rows; P04 uses 600 to 649), the i18n key `operator`.

## Why

A cashier signs in with a PIN that must be checked with no connection, a supervisor must be able to approve a discount or a return with a second PIN, and a person who left the company must stop being able to do either. The roadmap bounds the exposure with a snapshot that expires, local lockout, and approvals limited by amount and time that are reported on reconnection (doc 3 section 8.5). The cloud side (P05) produces the verifiers and the snapshot; this change verifies, stores, expires and audits on the terminal.

## What Changes

- **Snapshot sync**: `syncOperatorSnapshot` (conditional GET with `If-None-Match` while the snapshot is young, unconditional after half its life so the expiry is renewed), shape validation, one transaction that replaces the operators and the role definitions through `replaceSnapshot`, state `VALID`, `EXPIRING`, `EXPIRED`.
- **PIN verification**: scrypt through a port, the P05 vectors, constant-time comparison, local lockout (5 failures, then 30 s doubling to 900 s), one refusal text, separate attempt counters for the login PIN and the supervisor PIN.
- **Supervisor approvals**: an approval broker that checks the approver's snapshot status, role limits (through P01), different person, 300 s validity, single use, marks the scope `ONLINE` or `OFFLINE`, and records an `AUDIT_EVENT` of type `APPROVAL_GRANTED` for the report on reconnection.
- **Sign-in and session**: operator list with type-ahead, PIN entry, session in memory, idle lock after 300 s, forced sign-out after a revocation once the open sale ends, `canStartSale` combined with the lease of P04 as the `SaleStartGate`.
- **Role policy**: `loadPolicyTable` reads `getRoleDefinitions()` and `policyTableFrom` builds the P01 `PolicyTable` served by `OperatorContext.policy()`; `DEFAULT_POLICY_TABLE` is only the fail-closed default when no definition is stored.
- **SQLite repository** `operator.sqlite.ts` with migrations 650 and 651 (five tables including `operator_role`) and the conformance block `operator`.

No cloud code (P05), no UI to manage operators (none in Phase 2), no change to the E4 ports, no new fiscal rule.

## Capabilities

### New Capabilities

- `operator-snapshot-sync`: fetch, validate, store, expire, revoke.
- `operator-pin-verification`: scrypt port, vectors, lockout, uniform refusal.
- `supervisor-approvals`: broker, limits, scope, audit event.
- `operator-login-and-session`: screen, session, idle lock, tokens for P07 and P08, `canStartSale`.
- `operator-sqlite-repository`: tables, migrations, conformance.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `pos-core/src/operators` is pure (ports and injected `fetch`). The scrypt adapter for the terminal uses `@noble/hashes`, which E3 installs in `apps/terminal` and `packages/pos-core` (amendment A-22 b).
- A PIN of 4 to 8 digits can be guessed offline by someone who holds a copy of the snapshot; the local store is encrypted and the lockout is local. This limit is P05's OQ-P05-3 and is repeated in the report.

## Open questions and findings (defaults in `design.md`)

OQ-P06-1 lockout numbers; OQ-P06-2 (resolved by A-4); OQ-P06-3 renewal of the expiry; OQ-P06-4 approval validity; OQ-P06-5 idle lock; OQ-P06-6 scrypt time on the reference terminal; OQ-P06-7 the migration range (L9 owns 650 to 699, A-10).
Resolved by S-1 amendments A-2, A-4, A-8, A-10 and A-22 and the remaining open items: see `design.md` section "Resolved by S-1 amendments and still open".
