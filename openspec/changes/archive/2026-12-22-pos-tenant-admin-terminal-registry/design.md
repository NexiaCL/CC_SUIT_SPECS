# Design: Terminal registry and PIN enrolment in the tenant administration unit

Target repo: `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`). Sources: `answers.md` (decisions
round 5 and its analyst note), `docs/pos-platform/01-functional-architecture.md` sections 1.4, 2.2, 9.8,
`02-technical-architecture.md` sections 2.3, 3.2, 3.3, 3.4 (K3), 8.1 and 8.8 (PIN security),
`pos-tenant-admin-store-registry/design.md` (data model template, outbox, roles, audit, K1 snapshot),
`pos-admin-tenant-lifecycle` (K1 `max_terminals`, K2).

## Context

Before round 5 the documents placed the terminal and device registry in the POS unit and described an
enrolment code issued by the POS. Round 5 moved terminal creation to `CC_SUIT_TENANT_ADMIN` and made the
terminal identify itself at start by a unique 10-digit PIN. The POS keeps the device identity on the
device and the terminal side of the handshake. Rules that bind this change (Deliverable 3 section 3.3):

- Tenant and store ids come from their registries and are immutable, terminal ids too.
- Entitlement limits are enforced at creation, here, and never block selling. This unit is not in the sale
  path, so no operation of this change can block a sale by a terminal that is already enrolled.
- Events carry an id, a tenant id, a version and a schema version and consumers are idempotent on id.
- The tenant comes from a verified source (the token, or the PIN lookup), never from a request body.

## Goals / Non-Goals

**Goals**

- A tenant administrator can create terminals in a store within the limit, see them, rename and retire them.
- A new terminal enrols by typing a PIN once and receives a device credential; the PIN is then spent.
- The weakness of a 10-digit PIN is mitigated in the design, tested, and stated openly.
- The POS (Phase 2) and the fleet dashboard can read the terminals through K3 and the registry tables.

**Non-Goals** (later changes, see open questions)

- Angular console (change `pos-tenant-admin-console-web`), POS side of the enrolment, device credential issuance, device profiles and peripherals,
  branch server registration, fleet status, AWS deployment.

## Decisions

### D1. Handlers over ports, local dev server

As in `pos-tenant-admin-store-registry` D1: plain handlers over ports (`Clock`, `IdGenerator`,
`EventPublisher`, `TokenVerifier`, `ServiceCallerAuthenticator`) and a small `node:http` dev server so the
mandatory curl tests run locally. New ports: `RandomSource` (the only source of PIN digits, a fake gives
fixed values in tests), `PinHasher` (keyed hash with a key id, fake key in tests), `DeviceCredentialIssuer`
(issue and revoke, a fake in tests, OQ-T2), `SourceKeyer` (turns the caller address into an opaque key).
Responses follow `docs/backend-standards.md`: `{ data, message }` and `{ message, code }`. REST bodies are
snake_case like the store API, K3 events are camelCase.

### D2. Data model (Liquibase, one changeset per table, tenant-table template)

Changeset numbers continue after the highest one of the store registry change (0008 there).

| Table | Scope | Notes |
|---|---|---|
| `tenant_ref` (altered) | tenant | New columns `max_terminals` (int, null until a K1 event carries it) and `terminal_event_seq` (bigint, default 0). The K1 consumer is extended to store `max_terminals`. A separate counter keeps the store feed free of gaps (see D7). |
| `terminal` | tenant | `tenant_id`, `terminal_id` (uuid), `store_id`, `code`, `name`, `status`, `version`, `credential_generation` (int), `pin_issued_at`, `pin_expires_at`, `pin_failed_attempts`, `pin_locked_until`, `enrolled_at`, `retired_at`, `created_at`, `updated_at`. PK `(tenant_id, terminal_id)`. Foreign key `(tenant_id, store_id)` to `store`. Unique `(tenant_id, store_id, lower(code))` including retired rows. A trigger rejects any update of `tenant_id`, `terminal_id` or `store_id`. |
| `terminal_event` | tenant | K3 outbox and permanent log, same columns as `store_event` with `terminal_id`. Unique `(tenant_id, tenant_seq)`. Never deleted. |
| `terminal_audit` | tenant | Append-only (D11). |
| `terminal_pin_lookup` | operations (allowlisted, no tenant column) | `pin_hash` (bytes, primary key), `key_id`, `tenant_id`, `terminal_id`, `expires_at`. The only way to find a terminal from a PIN. Holds no PIN. Column-level privileges (D4). |
| `enrolment_attempt` | operations | `attempt_id`, `source_key`, `outcome`, `reason`, `terminal_id` (null for an unknown PIN), `attempted_at`. Input for rate limits. Short retention. No PIN, no address. |
| `source_lockout` | operations | `source_key` (primary key), `locked_until`, `lock_count`. |

Roles (names are working names; `tadmin_migrator`, `tadmin_app` and `tadmin_relay` exist):
`tadmin_enrol` is new, created in `docker/initdb/03-enrol-role.sql` like the relay role. It can read
`terminal_pin_lookup`, write `enrolment_attempt` and `source_lockout`, and nothing else. `tadmin_app`
gets `INSERT`, `DELETE` and a column-level `SELECT (tenant_id, terminal_id)` on `terminal_pin_lookup`
(it never reads `pin_hash`). `tadmin_relay` also gets read and the two-column update on `terminal_event`.
No role has `BYPASSRLS`. The three operations tables are added to the harness allowlist with the reason
"lookup by a secret before the tenant is known" and have their own privilege tests.

### D3. The PIN and its weakness (decision implemented, risk carried)

The user's decision is implemented as written: the PIN identifies the terminal. The analyst note is carried
as a design risk. Ten decimal digits are 10 to the power 10 values, about 33.2 bits. Because the PIN alone
identifies the terminal it is unique across all tenants, so a random guess is valid when it equals any
currently valid PIN: with A valid PINs one guess succeeds with probability A divided by 10 to the power 10
(analyst arithmetic, not a measurement). Mitigations built in, each with tests:

| # | Mitigation | Where |
|---|---|---|
| M1 | Single-use exchange for a device credential. After it, the terminal starts with the credential, not the PIN. | D8 |
| M2 | Expiry of the PIN (example 72 hours, configurable [U]). Only `pending_enrolment` terminals hold a valid PIN, which keeps A small. | D6 |
| M3 | Rate limiting per source and a global limit. | D9 |
| M4 | Lockout of a source that keeps failing, with growing duration. A global failure rate alert. A terminal lock after repeated bad requests with a valid PIN. | D9 |
| M5 | Binding to the store. The PIN maps to one terminal in one store for life. The caller may state the store it expects and a mismatch is refused. A closed store accepts no enrolment. | D8 |
| M6 | CSPRNG generation, uniform over the full range, collisions retried. | D5 |
| M7 | Keyed hash storage with a key id. | D5 |
| M8 | Show once, no caching, never in logs, events or audit. | D5, D11 |
| M9 | One uniform failure answer. | D8 |
| M10 | Audit of every attempt that can be attributed, counters for the rest. | D11 |
| M11 | Optional administrator approval after a valid PIN. **Not built here**: it adds a state and a console step. It is offered as OQ-T1. | OQ-T1 |

Residual risk, stated to the user: a distributed guessing attack that stays under the global threshold
for a long time; an administrator who reads the PIN to the wrong person; the hash key (with the key, 10 to
the power 10 values can be tried offline). The PIN being typed at every start (instead of once) would break
M1. This design needs the user's confirmation: **OQ-T1**.

### D4. Finding a terminal from a PIN under forced RLS

Forced row-level security means a lookup by PIN cannot run without a tenant. The lookup table
`terminal_pin_lookup` maps `pin_hash` to `(tenant_id, terminal_id)` and is reachable only by the narrow
role `tadmin_enrol`. The exchange has two steps: (1) as `tadmin_enrol`, find the pair from the hash and
write the attempt; (2) as `tadmin_app` inside `withTenant(tenantId)`, run the single-transaction exchange
of D8. The application role never reads `pin_hash`. The primary key on `pin_hash` is also what makes a PIN
unique across tenants. A collision on insert is retried with a new PIN, so the PIN of another tenant is never revealed.

Isolation of the lookup table does not depend on the callers (security review round 1, M-5): `terminal_pin_lookup`
has `ENABLE` and `FORCE ROW LEVEL SECURITY` with two policies. `tadmin_app` sees, inserts and deletes only rows whose
`target_tenant_id` equals `app.tenant_id` of the transaction. `tadmin_enrol` may only `SELECT` (all rows, `USING (true)`),
because it looks a PIN up before the tenant is known. A tenant session therefore cannot delete or plant the lookup row
of another tenant even with a wrong `terminal_id` filter. The table is registered in the isolation harness as
tenant-scoped for `tadmin_app` with a probe, and is no longer one of the allowlisted tables without a policy.

### D5. PIN generation, hash and display

- Ten digits from `RandomSource`, uniform over 0 to 9,999,999,999 by rejection sampling (no modulo bias),
  leading zeros kept. No pattern is excluded, because excluding patterns would bias the distribution.
- Hash: HMAC-SHA-256 with a server-side key from the secret store (`PIN_HASH_KEY`, with a key id), stored as
  bytes with the key id. A salted slow hash cannot be used because the lookup is by PIN alone. During a key
  rotation the exchange tries the current key and the previous one. [U analyst: the algorithm choice is an
  assumption, OQ-T5.]
- Display: the PIN is in the body of the create and reissue responses only, with `Cache-Control: no-store`.
  Reads return `has_valid_pin` and `pin_expires_at` and never the PIN. The input of the exchange accepts
  digits with optional spaces or hyphens and normalises them (grouping is a console concern).
- The PIN is never written to a log, an event, an audit record, an error message or a test log (a scan test
  proves it).

### D6. Terminal states, immutable id and store

`pending_enrolment` (created or reissued, PIN valid until `pin_expires_at`) then `enrolled` (exchange done)
then `retired` (terminal state, no reopen, no edit). A reissue is allowed in `pending_enrolment` (new PIN,
same state) and in `enrolled` (the device credential is revoked through the port, `credential_generation`
increases, the state returns to `pending_enrolment`, because a device that lost its credential is enrolled
again). `retired` revokes the credential, removes the lookup row and keeps the code reserved. `version` starts
at 1 and increases by 1 for every change of a field that is in the K3 payload (code, name, status). A reissue
on a `pending_enrolment` terminal changes none of them: no event, no version bump, an audit record. A
request body with `terminal_id`, `tenant_id`, `store_id`, `status`, `version` on create is rejected 422
`UNKNOWN_FIELD`. A terminal cannot move to another store: retire it and create a new one (Deliverable 2
section 2.2), which keeps journals and fiscal history clean.

`code`: 1 to 20 characters `A-Z`, `0-9`, `-`, unique per store and compared case-insensitively, never reused
including retired (assumption, the same rule as store codes, OQ-T3). `name`: 1 to 100 characters after trimming.

### D7. Entitlement limit and K3 sequence

- Limit rule: creation is refused when `count(terminal where status <> 'retired')` for the tenant is
  greater than or equal to `max_terminals`. A retired terminal frees a place (assumption, the same as OQ-S6).
  A `max_terminals` lowered below the count closes nothing. `max_terminals` null (no K1 event with it yet)
  gives 409 `TENANT_NOT_PROVISIONED`, fail closed.
- Serialisation: the create transaction runs `SELECT ... FROM tenant_ref FOR UPDATE` first, then counts,
  then inserts, as for stores. The same lock allocates `terminal_event_seq`.
- Separate counter, decision: the store feed promises a sequence without gaps per tenant. Sharing one
  counter with terminal events would create gaps in each feed and break that promise, so terminal events use
  their own counter `terminal_event_seq` and their own table. The cost is that a consumer sees two ordered
  streams and must tolerate a terminal event for a store whose event it has not applied yet (it holds it and retries).
- Suspended tenant: create, change, reissue and retire are refused 403 `TENANT_SUSPENDED`. Reads work. The
  enrolment exchange of an already created terminal is also refused for a suspended tenant (uniform failure).
- A closed store: creating a terminal there gives 409 `STORE_CLOSED` and an exchange for a terminal of a
  closed store fails (uniform). Closing a store that has terminals is not blocked by this change (OQ-T6).

### D8. Enrolment exchange (the device side)

`POST /device/v1/enrolments` with `pin`, `device_public_key` and optionally `expected_store_id`. No user
token. Body shape is validated first (422, independent of the PIN, so no oracle). Then in order: source
lockout check, rate limit, PIN lookup (D4), and a transaction as `tadmin_app` under `withTenant`:

1. Lock the terminal row `FOR UPDATE`.
2. Require status `pending_enrolment`, `pin_expires_at` in the future, `pin_locked_until` not in the
   future, the tenant `active`, the store `active`, and `expected_store_id`, if given, equal to the store.
3. Call `DeviceCredentialIssuer.issue` for tenant, store, terminal, public key and the next generation. The
   call happens while the row is locked, so a second exchange waits and then fails (trade-off: a lock held for
   one bounded call, only on one terminal). A timeout or an issuer failure rolls everything back and the PIN
   stays valid, with 503 `ISSUER_UNAVAILABLE` (not uniform, because it does not depend on the PIN).
4. Set status `enrolled`, increment `credential_generation`, set `enrolled_at`, delete the lookup row, write
   the audit record and the `terminal-changed` event, all in the same transaction.
5. Answer 201 with `terminal_id`, `tenant_id`, `store_id`, `device_credential` and its expiry.

Any failed check in steps 1 and 2 answers the same 401 `ENROLMENT_REJECTED`, whatever the reason, with the
same body and about the same work (the reason is in the audit record or the attempt row only). Two parallel
exchanges with one PIN produce one 201 and one 401. A lost response after a successful exchange cannot be
retried with the PIN: the administrator reissues (OQ-T7). The credential, its format, lifetime and renewal
belong to the issuer (OQ-T2). The terminal side (key pair generation, storage) is Phase 2.

### D9. Rate limiting and lockout

Round 1 security review changes (M-1, M-2, L-9). The limits below are unchanged in value; what changed is how they are applied:

- **Reserve first.** Every request that reaches the lookup first reserves its attempt, atomically, in one
  transaction that holds `pg_advisory_xact_lock(hashtext(source_key))`: it reads the lockout, counts the attempt rows
  of the source in the last minute (finished and `pending`) and, if allowed, inserts a row with outcome `pending`.
  The row is finished (`success`, `failure` or `error`) after the exchange. N parallel requests of one source
  therefore see each other and at most the per-source limit reaches the lookup.
- **Source key by network.** An IPv4 caller is keyed by the full address and an IPv6 caller by its /64 prefix, so an
  attacker with a /64 does not get a new source per request. An address that is not a valid IP is keyed as it is.
- **Global caps that block.** One counter row per scope and minute bucket (`enrolment_cap_counter`: scope kind
  `global`, `store` or `tenant`, scope key, bucket, count) replaces the global `count(*)`. A guess is counted at
  reservation (global, and the store named by `expected_store_id` when given) and given back when the exchange
  succeeds. When the global cap (`ENROL_GLOBAL_GUESSES_PER_MINUTE`) or the cap of the named store
  (`ENROL_STORE_GUESSES_PER_MINUTE`) is reached, every source gets 429 `TOO_MANY_ATTEMPTS` and the PIN is not looked up.
  When a PIN resolves, failures are also counted for its tenant (`ENROL_TENANT_GUESSES_PER_MINUTE`); over that cap the
  answer is the uniform 401 with the reason `TENANT_CAP` in the attempt row, so a 429 does not tell that a PIN exists.
  The cap is kept in the database, so it holds across Lambda instances. The log alarm remains as a signal for operators.
- **Constant minimum duration.** Every refusal that depends on the PIN (unknown, expired, spent, locked, store
  mismatch, rejected key) is answered no sooner than `ENROL_REFUSAL_MIN_MS` (default 300 ms) after the request began,
  so the duration does not separate an unknown PIN from a refused valid one, except that a rejected key adds the
  issuer call, which is documented residual risk.

All values are configuration. The examples below are used by the tests and are not requirements [U].

- Per source: at most 10 attempts per minute. A source is the opaque key of the caller address (HMAC of the
  address with a key, never the address itself). Over the limit: 429 with `Retry-After`.
- Lockout: 5 failures from one source within 10 minutes lock it for 15 minutes. Each repeat lockout doubles
  the duration up to 24 hours. A locked source gets 429 even for a correct PIN. A success does not clear
  `lock_count`.
- Global: more than 100 failures in a minute across all sources raises a WARN log and a counter, and halves
  the per-source limit until the rate falls (adaptive tightening).
- Terminal lock: 5 requests in a row with a valid PIN but a refused key or store mismatch set
  `pin_locked_until` 15 minutes ahead. A reissue clears it.
- The failure counters (source and terminal) are written in a small separate transaction, so a rolled-back exchange still counts its failure.
- Enrolment attempts are retained for a short period (example 7 days) by a cleanup command, then deleted.

### D12. Device credential claims (security review round 1, M-3)

The credential requested from `DeviceCredentialIssuer` and verified by the K9 channel carries, besides tenant, store,
node and expiry: `generation` (the `credential_generation` of the terminal after the exchange) and `cnf` (the SHA-256
thumbprint of the device public key given at enrolment). The issuer port request already carries both inputs
(`generation`, `devicePublicKey`). Rules of the contract that the real issuer (OQ-21, OQ-K2) must meet:
1. A verifier accepts a credential only when its `generation` equals the one stored for the node; a reissue or a
   retirement raises or clears it, so a revoked credential never verifies again, even after a later enrolment of the same terminal.
2. `cnf` binds the credential to the device key: a verifier that receives proof of possession (Phase 2, K9 socket)
   checks it, and a credential without `cnf` is refused by the dev verifier.
3. When the surrounding transaction does not commit after a successful `issue`, the unit calls `revoke` for that
   generation (best effort, errors ignored) so no orphan credential lives on.
The dev adapter implements 1 to 3 so the behaviour is tested here and does not become a weaker de facto contract.

### D10. K3 terminal events and replay

Envelope as for stores: `{ eventId, eventType, tenantId, occurredAt, version, schemaVersion: 1, data }`.
`data` for `terminal-created` and `terminal-changed` is the full state: `terminalId`, `storeId`, `code`,
`name`, `status`. For `terminal-retired`: `terminalId` and `storeId`. Never a PIN, a hash, a public key, a
credential or a generation. Transitions to `enrolled` and the return to `pending_enrolment` produce
`terminal-changed` (the POS needs to see them). The outbox, relay (the same relay role, extended), at-least-once publication,
replay feed `GET /k3/tenants/{tenantId}/terminal-events?after=&limit=`, full-state read
`GET /k3/tenants/{tenantId}/terminals`, `k3:replay` for terminals, golden examples in
`contracts/k3/terminal-*.json` and the replay kit follow `pos-tenant-admin-store-registry` D6 without change.

### D11. Authorization and audit

Writes need role `tenant_admin`, reads need any authenticated user of the tenant, the tenant comes from the
verified K2 token, another tenant's id gives 404 (same as the store API). The device enrolment API uses no
user token. `terminal_audit(id, tenant_id, terminal_id, action, actor_sub, correlation_id, changes jsonb,
occurred_at)` is append-only (application role `INSERT` and `SELECT`, triggers refuse update, delete and
truncate for every role). Actions: `terminal.created`, `terminal.changed`, `terminal.pin_reissued`,
`terminal.enrolled`, `terminal.enrolment_rejected` (attributable failures, with a reason code),
`terminal.retired`, `k3.replayed`. `changes` holds field names with old and new values of code and name
only. For the enrolment actions `actor_sub` is the string `device` and there is no PIN. Unattributable
attempts go to `enrolment_attempt`.

### D12. Mandatory OpenSpec steps

Curl testing is applicable (an HTTP API exists), including the device API with the fake issuer. Playwright is N/A
(no user interface). The report goes in `openspec/changes/pos-tenant-admin-terminal-registry/reports/`.

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Brute force of the PIN (about 33 bits, RK18 of Deliverable 3) | M1 to M10 above, tests for each, alert on failure rate, open question to the user (OQ-T1) |
| The hash key leaks | Key in the secret store, key id, rotation test, key never logged. With the key the PIN space is searchable offline |
| Lookup table crosses tenants | Narrow role, column-level privileges, no PIN stored, privilege tests, harness allowlist with a reason |
| Issuer call inside a transaction | Bounded timeout, lock on one terminal only, full rollback keeps the PIN valid |
| Credential issued but commit fails | Best-effort revoke of that generation, orphan credential is unbound from any enrolled terminal (OQ-T2) |
| Uniform failure hides real faults from the operator | Reasons in audit and attempt rows, metrics per reason |
| Two event streams | Separate counters keep both gap free, consumers tolerate an unknown store |
| Source address behind a gateway is not the real caller | OQ-T4, rate limits fail safe on a shared address |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-T1 | **For the user.** Keep the PIN as the only identifier (as decided) with M1 to M10, or add an administrator approval after a valid PIN (M11), or a store code typed with the PIN? Or must the PIN be typed at every start, which breaks single use? | PIN alone, single-use exchange, M1 to M10, no approval step |
| OQ-T2 | Who issues the device credential (the K2 issuer in the platform admin unit, or the POS device identity)? K2 issues tenant scope tokens only today | A port with a fake. The real adapter needs a K2 extension owned by `pos-admin-tenant-lifecycle` |
| OQ-T3 | Terminal code format and reuse | `^[A-Z0-9-]{1,20}$` unique per store, never reused |
| OQ-T4 | How the caller address is known behind the AWS gateway | Remote address of the connection in the dev server, behind a port |
| OQ-T5 | Hash algorithm and key management of the PIN (keyed HMAC proposed) | HMAC-SHA-256, key from the secret store, key id |
| OQ-T6 | May a store with active terminals be closed (extends OQ-S2 of the store registry) | Yes. Creation and enrolment in a closed store are refused |
| OQ-T7 | Retry of an exchange whose response was lost | None. The administrator reissues the PIN |
| OQ-T8 | Values of PIN lifetime, rate limits, lockout durations and retention | Examples in D9, configuration |
| OQ-T9 | Does the terminal list need device profile, serial number or model | No attributes beyond code and name, none are defined by the documents |
| OQ-T10 | Who counts as `tenant_admin` for terminals when store-scoped roles arrive | Role `tenant_admin` only, as for stores |
| OQ-T11 | Field-name convention (K1 snake_case, K3 camelCase) | As the store registry (OQ-S1) |
