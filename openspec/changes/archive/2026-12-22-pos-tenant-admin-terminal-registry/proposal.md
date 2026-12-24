# Tenant Administration Terminal Registry and PIN Enrolment (Terminals per Store)

## Why

Decisions round 5 (`factory/jobs/003-pos-platform-discovery/answers.md`, 2026-12-03): terminals are
created per store in `CC_SUIT_TENANT_ADMIN`, the same unit that owns the store registry. When the POS
starts, the terminal determines which terminal it is by a unique 10-digit PIN per terminal. Until now the
documents left the owner of terminals and of terminal enrolment open (`pos-tenant-admin-store-registry`,
OQ-S2). This change closes that question for the backend: the terminal registry, the PIN, its verification
at enrolment and the terminal events (K3).

The analyst note of the same round says that a 10-digit numeric PIN has about 33 bits of entropy, so it
needs rate limiting, lockout, expiry and binding to the store, and should be exchanged for a device
credential at first use instead of being the only credential at every start. This change implements the
user's decision (the PIN identifies the terminal) and builds those mitigations in as design requirements.
The residual risk and a question to the user stay explicit in `design.md` (D3, OQ-T1).

## What Changes

- **Terminal registry**: a terminal belongs to one store of one tenant, has a server-generated immutable
  id, a code unique per store, a name, and a state `pending_enrolment`, `enrolled` or `retired`. Created,
  changed and retired by the tenant administrator. No terminal is ever deleted. The store of a terminal
  never changes (a move is a retirement plus a new terminal).
- **Entitlement limit**: `max_terminals` from the K1 snapshot. Creating a terminal is refused when the
  number of non-retired terminals of the tenant equals the limit. Serialised per tenant. Never blocks reads
  and never blocks a terminal that is already enrolled.
- **PIN**: unique 10-digit PIN per terminal, generated from a cryptographically secure random source,
  stored only as a keyed hash, shown once on creation and on reissue, expiring, reissued with audit.
- **Enrolment verification API** for the POS at start: rate limiting, lockout, expiry, binding to the
  store, a single-use exchange for a device credential issued through a port (platform identity, K2, open
  in OQ-T2), a uniform failure answer, audit.
- **K3 terminal events**: `terminal-created`, `terminal-changed`, `terminal-retired` through a transactional
  outbox, at-least-once, idempotent on event id, versioned schemas and golden examples in `contracts/k3/`,
  a replay feed and replay command, as for stores. No event carries the PIN, its hash or a credential.
- **Audit**: append-only terminal audit in the same transaction as the change. Enrolment attempts that
  match no terminal go to an operations table with no PIN.
- **Liquibase** changesets for every table, local Docker PostgreSQL, tenant isolation tests, TDD tasks.

Out of scope, listed in the open questions of `design.md`: the Angular console (change `pos-tenant-admin-console-web`), the POS side of the
enrolment (Phase 2, `CC_SUIT_POS`), device credential issuance itself (the issuer is behind a port), device
profiles and peripherals, branch server registration, the fleet status read model (`pos-tenant-admin-fleet-dashboard`),
AWS deployment.

## Capabilities

### New Capabilities

- `terminal-registry`: terminal record, immutable id and store, code and name rules, states, the K1 limit.
- `terminal-pin`: generation, uniqueness, keyed hash, show once, expiry, reissue.
- `terminal-enrolment-exchange`: verification API, rate limiting, lockout, store binding, single use, device credential through a port, uniform failure.
- `terminal-events-k3`: event envelope, outbox, relay, schemas, replay feed and command for terminal events.
- `terminal-access-and-audit`: token roles, tenant isolation, the narrow enrolment role, append-only audit, secrecy of the PIN.

### Modified Capabilities

None. The K1 consumer of `pos-tenant-admin-store-registry` gains `max_terminals` through a new changeset
and tasks in this change (design D2), without editing that change.

## Impact

- **Target repository**: `../CC_SUIT_TENANT_ADMIN`, domain agent `cc-tenant-admin-agent`. Branch `main`.
- **Depends on**: `pos-tenant-admin-store-registry` (stores, `tenant_ref`, the K1 consumer, the outbox
  pattern, roles, harness; its task groups 1 to 8 at least) and `pos-admin-tenant-lifecycle` (K1 events
  with `max_terminals`, K2 token and key set).
- **Depended on by**: `pos-tenant-admin-fleet-dashboard` (terminals under each store), the Phase 2 POS
  enrolment, and the later terminal console.
- **Contracts published**: K3 terminal events and the device enrolment API. **Consumed**: K1, K2, the
  device credential issuer (port).
- **Data**: new tables `terminal`, `terminal_event`, `terminal_audit` (tenant scoped, RLS) and
  `terminal_pin_lookup`, `enrolment_attempt`, `source_lockout` (operations tables, allowlisted, no tenant
  column, reachable only by narrow roles). A changeset adds `max_terminals` and a terminal event counter to `tenant_ref`.
- **Legacy**: the legacy changes are archived and the platform is built from zero. This change edits nothing
  outside `openspec/changes/pos-tenant-admin-terminal-registry/`. Its open question OQ-S2 in
  `pos-tenant-admin-store-registry` is answered here, and a dependency note was added to that change in
  the same job.
