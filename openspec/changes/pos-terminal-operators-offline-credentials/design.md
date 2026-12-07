# Design: POS terminal operators and offline credentials (P06)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L9, wave 3. Sources: `docs/pos-platform/02-technical-architecture.md` sections 8.4 (local credential verifiers) and 8.5 (offline credentials table), `docs/pos-platform/04-roadmap.md` section 6 (criterion 7, risk R7), `architecture.md` ("Placement decisions", OQ-P2-4), and the frozen inputs of `proposal.md`, in particular `pos-cloud-operator-directory` D1 to D5. Numbers marked placeholder are not recommendations. Tax statements: none.

## Context

P05 serves, per store, a snapshot with the active operators (display name, roles, a scrypt verifier for the login PIN and, optionally, one for a supervisor PIN), the ids revoked in the last 30 days, and the role definitions (permissions and limits). Its lifetime is `snapshot_ttl_hours` (72 by default, 1 to 720): `expiresAt = issuedAt + ttl`. E4 gave `OperatorRepository` a minimal shape (`replaceSnapshot`, attempt counters). Doc 3 section 8.5: after snapshot expiry "the terminal asks for reconnection before a new sale starts"; supervisor approvals offline are checked locally, "limited by amount and by time, listed in a report at reconnection"; a user revocation takes effect at the next connection, bounded by the snapshot expiry.

## Goals / Non-goals

**Goals**
- A cashier signs in offline with a PIN; a supervisor approves offline within limits; both are audited and reported on reconnection.
- A revoked or removed operator stops at the next snapshot, and every operator stops at snapshot expiry (criterion 7).
- Refusals reveal nothing beyond "not accepted".

**Non-goals**
- Creating or editing operators (P05, no UI). Staff identity (ADMIN). Biometrics. Card or badge login. A two-person rule beyond the supervisor approval. The permission names (P01).

## Decisions

### D1. Module layout

`packages/pos-core/src/operators/` (pure; ports injected): `snapshot.ts` (shape validation and state), `sync.ts`, `pin.ts` (scrypt port, verifier parser, constant-time compare), `lockout.ts`, `session.ts`, `broker.ts` (approvals), `errors.ts`, `index.ts`. `apps/terminal/src/app/features/operator-login/`: `operator-login.routes.ts`, `operator-login.providers.ts`, `operator-login-page.component.ts`, `approval-dialog.component.ts`, `scrypt.adapter.ts` (the `@noble/hashes` adapter), `operator-login.tokens.ts` (the P06 tokens only). Strings `operator.*` (lane L9 owns the top-level key).

### D2. Snapshot sync

```ts
interface OperatorSnapshotWire {                      // P05 D3, closed by this client except roleDefinitions (additive)
  apiVersion: '1';
  meta: { snapshotVersion: number; issuedAt: IsoTimestamp; expiresAt: IsoTimestamp };
  operators: { operatorId: Uuid; displayName: string; roles: string[]; verifier: string; supervisorVerifier: string | null; active: true }[];
  revokedOperatorIds: Uuid[];
  roleDefinitions: { roleId: string; permissions: string[]; limits: Record<string, string> }[];
}
syncOperatorSnapshot(deps: { store; fetch: FetchLike; base: () => { url: string; lan: boolean }; storeId; clock; deviceAuth; lanFetch? }): Promise<SyncOutcome>   // FetchLike: P04's alias of HttpPort['fetch'] (A-8), imported from @cc-suit/pos-core identity
```
1. Request: `GET {base}/pos/v1/stores/{storeId}/operator-snapshot` with the K2 bearer (cloud, `deviceAuth.cloudHeaders()`) or the LAN headers (branch server): the request goes through `createLanFetch({ deviceAuth, baseFetch })` of P04, which adds the proof and, on a 401, calls `recoverLanAuth()` and repeats once (amendment A-2; this change builds no proof, hashes no body and calls no key registration), and `If-None-Match: "<snapshotVersion>-<storeId>"` **only while the held snapshot is younger than half of its life** (`now < issuedAt + (expiresAt - issuedAt) / 2`). After that it asks unconditionally, because a 304 does not move `expiresAt` and the terminal would otherwise expire 72 hours after its last change even though it is connected (OQ-P06-3; this is a client rule that P05 should also hold: a finding for the P05 writer).
2. Answers: 200 with the body; 304 (only after a conditional request): nothing changes, the state is re-evaluated; 401: `AUTH_REQUIRED` (on the LAN `createLanFetch` has already run `recoverLanAuth()` and repeated once; on the cloud the caller refreshes the token through `DeviceAuth` and repeats once); 403 `STORE_MISMATCH`: defect, no retry; 404, 410: defect; 413 `SNAPSHOT_TOO_LARGE`: defect shown to the administrator; 429, 5xx, status 0: `TRANSIENT`.
3. Validation before any write: `apiVersion` `"1"`; `meta.snapshotVersion` an integer at least 0; `issuedAt` and `expiresAt` UTC timestamps with `expiresAt > issuedAt`; each operator has a UUID, a display name of 1 to 64 characters, 1 to 8 roles, a `verifier` that parses (D4), a supervisor verifier that parses or null, `active` true; at most 5,000 operators; no duplicate `operatorId`; `revokedOperatorIds` UUIDs; each `roleDefinition` has a role id `^[a-z][a-z0-9_]{1,31}$` and at most 200 permissions and 20 limits with decimal-string values; every role named by an operator has a definition (else the operator is dropped and `ROLE_UNDEFINED` is counted in the result: a safe default, no permissions). Any other failure is `SNAPSHOT_INVALID` and nothing is written.
4. A snapshot with a **lower** `snapshotVersion` than the held one is refused with `SNAPSHOT_OLDER` unless the held one is expired (a cloud restore must not roll a terminal back to an older directory while the current one is valid; if it is expired a restored older snapshot is better than none).
5. Store, in one `store.transaction`: `operator.replaceSnapshot({ meta: { snapshotVersion, issuedAt, expiresAt, receivedAt: now }, operators, revokedOperatorIds, roleDefinitions })`. Resolved by S-1 amendment A-4 (OQ-P06-2): E4 `OperatorSnapshot` carries `roleDefinitions: RoleDefinition[]` (`{ roleId, permissions, limits }`) and `replaceSnapshot` stores them in the same transaction as the operators; `OperatorRepository.getRoleDefinitions()` reads them (an empty array when none). No replica record and no reserved name are used, so the replica is not involved at all.
6. The attempt counters and locks of operators that remain are kept; those of removed operators are left (harmless, 40 bytes each) and are cleared when the operator returns.
7. State: `snapshotState({meta, now, expiringWithinSeconds})` returns `NONE` (no snapshot), `VALID`, `EXPIRING` (21,600 s or less remain, placeholder) or `EXPIRED` (`now >= expiresAt`). A clock earlier than `issuedAt` leaves the state as computed and sets `clockSkew` (the operator can still sign in; the lease logic of P04 flags the jump).
8. Cadence: `OPERATOR_POLL_SECONDS` default 300 (placeholder), at start, and when the login screen opens with state `EXPIRING` or `EXPIRED`. The poll is owned by this change and uses `requestSync`-style coalescing: one request at a time.
9. Where it is called from: the branch server when `branchServerBaseUrl` is set (LAN, P15 relays the same path), otherwise the cloud sync service. If the first fails with a transport failure the other is **not** tried (the branch server is the store's single path; a store with a branch server and its server down is selling on the last snapshot).

### D3. Role policy from the snapshot

The policy table comes from the stored role definitions: `loadPolicyTable(operators: Pick<OperatorRepository, 'getRoleDefinitions'>)` reads `getRoleDefinitions()` (amendment A-4) and returns `policyTableFrom(definitions)`; it runs after every successful sync and at start, and the result is what `OperatorContext.policy()` serves to P01 `evaluatePermission`. `policyTableFrom(roleDefinitions)` builds the P01 `PolicyTable`: `permissions` from the definition (unknown permission strings are kept but never match a `Permission` of P01, so they are inert), `limits` mapped by name from the P05 limit names to the five of P01 (`maxDiscountPercent`, `maxLineVoidAmount`, `maxCashMovement`, `maxReturnAmount`, `maxVarianceAmount`); a limit that P05 does not give falls back to **zero** for that role, not to the placeholder of P01 (the stricter default; a tenant that configures roles chooses its numbers). When `getRoleDefinitions()` returns an empty array (no snapshot yet, or P05 without roles), the terminal uses `DEFAULT_POLICY_TABLE` of P01, which stays only as the fail-closed default (P01 D9), and shows a notice in the status slot (`operator.policy.default`). OQ-P01-3 is closed this way. The names of the five limits are P05 OQ-P05-5's open set, so a test pins them and a mismatch is reported as `LIMIT_NAME_UNKNOWN` per role, counted in the sync result.

### D4. PIN verification

```ts
interface ScryptPort { derive(password: Uint8Array, salt: Uint8Array, params: { N: number; r: number; p: number; dkLen: number }): Promise<Uint8Array> }
parseVerifier(text): { N: number; r: number; p: number; salt: Uint8Array; hash: Uint8Array }     // throws VERIFIER_INVALID
verifyPin(pin: string, verifierText: string, scrypt: ScryptPort): Promise<boolean>
```
Format (P05 D4): `scrypt$N=<int>,r=<int>,p=<int>$<salt base64url>$<hash base64url>`; `N` a power of two from 1,024 to 1,048,576, `r` 1 to 16, `p` 1 to 4, salt 16 bytes, hash 32 bytes; anything else is `VERIFIER_INVALID` (4 invalid strings of the P05 vectors file plus 6 more in this change's tests). `verifyPin` derives with the string's own parameters, compares with a constant-time loop over all 32 bytes (no early exit, no `===` on strings), and returns a boolean. It never throws for a wrong PIN; it throws `VERIFIER_INVALID` for a bad string (the operator is then treated as unable to sign in and the snapshot's other operators are unaffected). PIN input: 4 to 8 ASCII digits (P05 OQ-P05-2); other input is refused **before** hashing with the same message as a wrong PIN.
Vectors (computed and checked with Node 22 `crypto.scrypt`, and with Python `hashlib.scrypt`, for this design): PIN `483920`, salt bytes `0x00` to `0x0f` (`AAECAwQFBgcICQoLDA0ODw`) gives `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$zTXJLH7dC5ccu9ddBnpYBlNsSIonv8xACaTbuOeKKAc`; PIN `0000` with the same salt gives `...$8lgyWvFmUnPn8WM87XfdGJ2fg3KkrluP7lNPb8UUrrQ`. The tests read `services/sync/contracts/operator-verifier/vectors.json` of the same repository (P05, merged in wave 2) and also keep these two lines, so a change in either file fails a test.
Adapters: `scrypt.adapter.ts` uses `@noble/hashes/scrypt` (installed in `apps/terminal` and `packages/pos-core` by E3, amendment A-22 b) (`scryptAsync` with `asyncTick` so the UI thread yields), memory 128 x 32,768 x 8 = 33,554,432 bytes (32 MiB) per derivation. The test adapter in `tests/support/node-scrypt.ts` uses `node:crypto` with `maxmem` 67,108,864. The vectors run against both adapters (the second only in the Jest project, the first in Vitest). **Time**: the time of one derivation on the reference terminal is measured by a labelled test (`operator-pin-time`) with the printed value and the bound 2,000 ms as a placeholder that fails loudly rather than a requirement (Q8 open); if it fails, P05's OQ-P05-3 lowers `N` through its spec and the strings carry the new parameter (no code change here).

### D5. Lockout (local)

`AttemptState` of E4 (`failures`, `lockedUntil`, `lastFailureAt`) is kept by the store; the policy is here:
- A failure at time `t` first resets the count if `lastFailureAt` is more than 86,400 s before `t` (placeholder), then adds 1.
- With `n` failures: `n` 1 to 4 no lock; `n` 5 or more lock for `min(900, 30 x 2^(n-5))` seconds: 5 gives 30 s, 6 gives 60, 7 gives 120, 8 gives 240, 9 gives 480, 10 and above 900.
- While `now < lockedUntil` the attempt is refused **without hashing** with `LOCKED` and the seconds left; a clock moved back does not shorten the lock (the stored `lockedUntil` is compared with `max(now, lastFailureAt)`).
- A success clears the counter (`clearAttempts`).
- The login PIN and the supervisor PIN have separate counters: the supervisor counter is stored under the id `<operatorId>#sup`.
The numbers (5, 30 s, 900 s, 86,400 s) are labelled placeholders (OQ-P06-1). Offline this slows a guesser to 5 attempts, then 4 attempts per hour at the cap (3,600 / 900), per operator and per PIN; it does not stop an attacker who copies the encrypted store (P05 OQ-P05-3), and the report says so.
The refusal is **one text** (`operator.error.notAccepted`) for a wrong PIN, a malformed PIN and an operator that cannot sign in for a reason the cashier needs not know; `LOCKED` shows its own text with the countdown, because that is useful to the cashier and does not reveal whether the PIN would have been right.

### D6. Session

`OperatorSession { operatorId, displayName, roles, signedInAt, snapshotVersion }` held in memory (a signal). `signIn(operatorId, pin)` requires snapshot state `VALID` or `EXPIRING`, an operator that is in `operators`, not in `revokedOperatorIds` and not `isRevoked`, a parsed verifier, no lock; then `verifyPin`. `NONE` or `EXPIRED` is `SNAPSHOT_EXPIRED` with the text `operator.error.snapshotExpired` ("connect this terminal to refresh the operators").
- **Idle lock**: after `idleLockSeconds` (default 300, 0 disables; placeholder) with no key, pointer or scanner event the session becomes locked: the screen asks for the same operator's PIN again, the sale in progress stays in the store and on screen blurred (`aria-hidden`), nothing is lost. Switching operator requires sign-out, which is refused while a sale has a tender captured (the caller of P08 gives `saleOpen`).
- **Revocation during a session**: on each sync, if the signed-in operator is revoked or missing or inactive, the session state becomes `REVOKED`: the open sale may be completed (finish rule), `canStartSale` is false, and the app signs the operator out when the open sale ends (completed, cancelled or suspended).
- The gate: `SaleStartGate` (abstract class of P01 D12) is provided with the state `allowed` only when the device lease of P04 allows it, the snapshot state is `VALID` or `EXPIRING`, and the session is `ACTIVE`; otherwise `allowed` is false with the first reason in the order `NO_OPERATOR`, `SESSION_LOCKED`, `REVOKED`, `LEASE_EXPIRED`, `SNAPSHOT_EXPIRED`. P07 adds the replica and till conditions (`REPLICA_TOO_OLD`, `NO_REPLICA`, `NO_TILL`) on top of this state.
- Contracts provided (abstract classes of P01 `checkout/context.ts`, so no feature file of another lane is imported): `OperatorContext` (the session's `{operatorId, displayName, roles}` or null, and the `PolicyTable` of D3), `SaleStartGate` and `ApprovalRequester` (the broker and the dialog of D7). All three are bound in `operator-login.providers.ts` with `provide: <Class>, useValue`.

### D7. Supervisor approvals (offline-capable)

```ts
interface ApprovalRequest { permission: Permission; amount?: string; percent?: string; saleId: Uuid | null; requesterId: Uuid; context: 'DISCOUNT' | 'VOID' | 'RETURN' | 'TILL' | 'RECALL' | 'OTHER' }
createApprovalBroker(deps): { grant(request, approverId, supervisorPin): Promise<GrantResult>; consume(approvalId, request, now): ConsumeResult }
```
`grant` checks in order: snapshot state not `NONE` and not `EXPIRED` (`SNAPSHOT_EXPIRED`); the approver is in the snapshot, active, not revoked (`APPROVER_NOT_ALLOWED`); the approver is a different person from the requester (`APPROVAL_SELF`, P01); the approver has a `supervisorVerifier` (`APPROVER_NO_SUPERVISOR_PIN`); no lock on `<approverId>#sup`; `verifyPin` of the supervisor PIN; then `evaluatePermission(policy, approverRoles, request)` must be `ALLOW` for the approver (the approver must be allowed to do it within their own limits; `REQUIRES_APPROVAL` or `DENY` is `APPROVER_LIMIT`); and `approval.grant` must be among the approver's permissions. On success it creates an `Approval` of P01 with a fresh `approvalId`, `scope` `ONLINE` when the last confirmed authenticated reply of the terminal (replica `appliedAt`) is at most 60 s old (placeholder), otherwise `OFFLINE`, `limitSnapshot` of the request's amount or percent, and an in-memory expiry `approvedAt + 300 s` (placeholder, OQ-P06-4). It records `recordUploadedEvent({kind: 'AUDIT_EVENT', type: 'APPROVAL_GRANTED', payload: { approvalId, permission, approverId, requesterId, scope, context, saleId, amount?, percent? }})` of P01 **before** returning the approval, in one transaction, so an approval that can be used always has its audit event (and a failed write refuses the approval). A refused attempt is also recorded (`APPROVAL_REFUSED` with the reason code, no PIN, no verifier) as a plain event log entry that is not uploaded in Phase 2 (kept for the supervisor view of P19).
`consume(approvalId, request, now)` returns the approval once: `APPROVAL_EXPIRED` after 300 s, `APPROVAL_USED` on the second use, `APPROVAL_MISMATCH` when the permission, or the amount or percent above the granted one, differs. It is memory-only: a restart loses unused approvals (the supervisor approves again), never the audit events.
The report "offline approvals shown on reconnection" is the set of uploaded `APPROVAL_GRANTED` events with `scope` `OFFLINE`; the terminal view is P19, the cloud report is P20. A supervisor override within limits is thus recorded when it happens and reaches the cloud with the upload queue when a connection exists.
**Criterion 7**: a revoked user's offline approval after the lease expiry is refused: (a) after a sync the revoked approver is not in the snapshot, `APPROVER_NOT_ALLOWED`; (b) when the terminal never synced again, the snapshot expiry makes `grant` fail with `SNAPSHOT_EXPIRED` (the bound of exposure of doc 3 section 8.5); (c) lease expiry blocks new sales (P04) and, because an approval belongs to a sale, an expired lease with an unexpired snapshot still allows approvals inside an open sale (the finish rule) and refuses nothing here, which the test states explicitly so no one reads criterion 7 as "lease alone stops approvals". Whether the roadmap sentence means snapshot or lease is OQ-P06-8; the design takes the snapshot expiry as the control and the lease as the sale-start control.

### D8. Sign-in screen

Route `operator-login` (E3). Keyboard first: on load the operator filter has focus; typing filters the list by display name (case and accent insensitive, `Intl.Collator` with `sensitivity: 'base'`); ArrowDown and ArrowUp move; Enter selects and moves focus to the PIN field (`type="password"`, `inputmode="numeric"`, `autocomplete="off"`, `maxlength` 8); Enter submits; Escape returns to the filter. The list shows at most 50 names with a count of the rest ("type to narrow"). States: loading while the store opens, empty ("no operators yet: connect to download them"), snapshot `EXPIRED` (a message and a retry that calls the sync; selection disabled), `LOCKED` (countdown with `aria-live="polite"`), wrong PIN (one text, `role="alert"`), submit disabled while hashing and a visible "checking" indicator (hashing takes up to a second or two). The PIN is cleared after every attempt. The screen shows the snapshot state line ("operators updated 5 minutes ago, valid for 66 hours") and the connectivity of the last sync. All strings are `operator.*` keys in both catalogues. A success navigates to `checkout`.
The approval dialog (`approval-dialog.component.ts`) is opened by the broker's requester: it shows what is being approved (permission label, amount or percent), a filtered list of supervisors (operators with `approval.grant` other than the requester), the supervisor PIN field, the same lock and refusal texts, and returns `Approval | null`. It traps focus, closes on Escape, and restores focus to the control that opened it.

### D9. SQLite repository and migrations

`identity/650-operator.sql`: `operator_snapshot(id INTEGER PRIMARY KEY CHECK (id = 1), snapshot_version INTEGER NOT NULL CHECK (snapshot_version >= 0), issued_at TEXT NOT NULL, expires_at TEXT NOT NULL, received_at TEXT NOT NULL)`, `operator(operator_id TEXT PRIMARY KEY, display_name TEXT NOT NULL, roles TEXT NOT NULL, verifier TEXT NOT NULL, supervisor_verifier TEXT, active INTEGER NOT NULL CHECK (active IN (0,1)))`, `operator_revoked(operator_id TEXT PRIMARY KEY)`, `operator_role(role_id TEXT PRIMARY KEY, permissions TEXT NOT NULL, limits TEXT NOT NULL)` (JSON text of the `RoleDefinition` members, amendment A-4), all `STRICT`; `identity/651-operator-attempt.sql`: `operator_attempt(operator_id TEXT PRIMARY KEY, failures INTEGER NOT NULL CHECK (failures >= 0), locked_until TEXT, last_failure_at TEXT) STRICT`. `replaceSnapshot` deletes and inserts the four snapshot tables in one transaction step (a rollback restores the old directory). `operator.sqlite.ts` replaces the E4 stub **in place** and implements the nine methods of the port (`replaceSnapshot`, `getSnapshotMeta`, `getOperator`, `listOperators`, `getRoleDefinitions`, `isRevoked`, `getAttemptState`, `recordFailedAttempt`, `clearAttempts`; amendments A-4 and A-10); the role definitions are stored by `replaceSnapshot` in `operator_role` in the same transaction step as the other three snapshot tables, and `getRoleDefinitions` returns copies ordered by `role_id` (empty when none). The adapter wiring file `src/adapter/repositories.ts` is created by E4 and is not edited. The migration numbers 650 and 651 are the range 650 to 699 of the identity folder that lane L9 owns by the E3 lane rows (amendment A-10). verifier text is stored as received, and never returned by any list endpoint of this change's UI (only `getOperator` returns it, to the verifier). The `operator` conformance block runs against SQLite. The migration numbers 650 and 651 are an interpretation of section 6 (see below).

### D10. End-to-end specs (written by P23, listed here)

`login-with-pin-offline`, `wrong-pin-lock-countdown`, `expired-snapshot-blocks-new-sale`, `revoked-operator-stops-after-sync`, `supervisor-approves-discount-offline`, `approval-expires-after-300s`, `idle-lock-keeps-sale`. None records a PIN.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Offline guessing of a 4 to 8 digit PIN from a copied snapshot | Cashier impersonation | Encrypted store, local lockout, 72 h expiry, PIN reset by version, stated limit (P05 OQ-P05-3) |
| scrypt too slow on the terminal | Sign-in takes seconds | Measured test, P05 can lower `N`; hashing yields to the UI thread |
| 304 never renews the expiry | Terminal locks out after 72 h while connected | Unconditional fetch after half the life (D2 step 1) |
| Approval used twice or later | Unauthorised discount | Single use, 300 s, amount and permission match, event written first |
| Revoked supervisor approves offline | Fraud | Expiry bound, report on reconnection, per-approval limits |
| Role definitions missing or renamed | Everyone loses all limits, or gets the placeholder | Zero for a missing limit, notice for a missing table (the default stays fail-closed), pinned limit names |
| Idle lock hides a sale and loses state | Cashier loses work | The sale stays in the store; only the screen is covered |
| Session of a revoked operator keeps selling | Fraud until the sale ends | Open sale only, forced sign-out after it |

## Resolved by S-1 amendments and still open

Resolved by S-1 amendment (register in `factory/jobs/027-phase2-pos-and-signing/s1-review.md`):

1. Resolved by S-1 amendment A-4: role definitions are `OperatorSnapshot.roleDefinitions`, stored by `replaceSnapshot` and read with `OperatorRepository.getRoleDefinitions()`; the reserved record `REPLICA_POLICY:roles` is gone (D2 step 5, D3, D9).
2. Resolved by S-1 amendment A-8: `FetchLike` is the alias of `HttpPort['fetch']` exported by P04 from `identity`; this change imports it and does not redeclare it (D2).
3. Resolved by S-1 amendment A-10: `operator.sqlite.ts` replaces the E4 stub in place; the wiring file is created by E4; the migration numbers 650 to 699 of the identity folder are owned by L9 by the E3 lane rows, so no orchestrator decision remains (D9).
4. Resolved by S-1 amendment A-22 (b): `@noble/hashes` is installed by E3 in `apps/terminal` and `packages/pos-core`; there is no orchestrator prerequisite (D4, task 0.4).
5. Resolved by S-1 amendment A-2: the snapshot request through the LAN uses `createLanFetch` and `recoverLanAuth` of P04 and builds no proof (D2).

Still open:

6. **The context contracts** (`OperatorContext`, `SaleStartGate`, `ApprovalRequester`) are declared by P01 (design D12). If P01 changes a member, this change follows it (documents first).
7. **The snapshot route's conditional request and expiry.** P05 should state that a 304 does not extend `expiresAt` (or extend it through a header); this change assumes it does not (D2 step 1).
8. **The P05 limit names** (`maxDiscountPercent` and the four others) are P01's `RolePolicy` names; P05 OQ-P05-5 leaves limit names open (`^[a-z][a-zA-Z0-9]{1,31}$`, the same pattern as E4). The mapping is pinned in a test and must be agreed with the P05 role seed data. The E4 example scenario uses `CASHIER`, `SUPERVISOR` and a limit `discountPercentMax`, which this mapping would count as `LIMIT_NAME_UNKNOWN`; a finding for E4 (example text only).

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P06-1 | Lockout numbers | 5 failures, 30 s doubling to 900 s, 86,400 s memory | Constants |
| OQ-P06-2 | Where role definitions are stored | Resolved by A-4: `OperatorSnapshot.roleDefinitions` in the operator repository | None |
| OQ-P06-3 | Expiry renewal with 304 | Unconditional fetch after half the life | P05 header |
| OQ-P06-4 | Approval validity and single use | 300 s, once | Constants |
| OQ-P06-5 | Idle lock | 300 s, 0 disables | Setting |
| OQ-P06-6 | scrypt time on the reference terminal | Measured, 2,000 ms placeholder bound | P05 lowers `N` |
| OQ-P06-7 | Migration range | 650 to 699 of identity, owned by L9 (A-10, E3 lane rows) | Constants |
| OQ-P06-8 | Criterion 7 wording (lease versus snapshot) | Snapshot expiry controls approvals, lease controls sale start | Spec update of both |
| OQ-P06-9 | `OPERATOR_POLL_SECONDS` | 300 | Setting |
