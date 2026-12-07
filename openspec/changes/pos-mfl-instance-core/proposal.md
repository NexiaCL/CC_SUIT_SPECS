# MFL instance core (M05): one-transaction sign flow, key idempotency, limits, time rule, audit chain

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M05 of `architecture.md`. Roadmap increment 2S.3 (engine half), acceptance criteria 2 (counter durability) and 8 (port conformance). Risk R-1 guard (c); risk R-5 (no key in a log).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.3 (engine; the Docker image is M06).
- **Wave**: 2, lane L6, first change of the lane (order M05, M06). Database lane (`mfl_local`).
- **Depends on**: M04 (lease shape and defaults), E7 (`FiscalPort`, conformance suite, plug-in interfaces), E6 (ports, fakes, `SigningStore` conformance), M02 (Chile plug-in, used in the swap test), M01 (seeded material for the swap test).
- **Depended on by**: M06 (server), M07 (the same engine in Lambda), M08, M09, M10, M11.
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): `design.md` D4 (five operations and their fields), D5 (signing key, payload hash, canonical JSON), D6 (guarantees 1 to 7), D7 (32 error codes with status and `retryHint`), D8 (plug-in interfaces), D10 (63 conformance cases, `ConformanceControl`), `packages/fiscal-port` once released as `fiscal-port-v1.0.0`.
  - `openspec/changes/pos-mfl-scaffold/` (E6): `design.md` D3 (`SigningStore`, `KeyCustody`, `Clock`, `Signer`, `Submitter`, `RegistryClient`, the audit hash, the 16 `SigningStore` cases SS-1 to SS-16), D4 (extension host and capabilities), D8 (`mfl_local` roles and `audit/` changelog range 0100 to 0199), D10 (`pg` only in `packages/mfl-core/src/pg/**` and `services/*/src/db/**`).
  - `openspec/changes/pos-mfl-numbering-and-leases/` (M04): `design.md` D5 (lease defaults), D2 (lease columns).
  - `openspec/changes/pos-mfl-country-plugin-chile/` (M02): `design.md` D2, D4 (payload split, `KeyAccess` is the `KeyHandle`).
  - `docs/pos-platform/02-technical-architecture.md` sections 7.2 (transaction, time, audit, limits), 7.3, 7.4; ADR-004, ADR-007 layer 1.
- **Owned paths** (lane L6, restricted to this change): `packages/mfl-core/src/{engine,audit,limits,pg}/**` and `services/local-instance/**` except `src/extensions/**` and `openapi/**` (this change adds only `services/local-instance/db/changelog/**` and `services/local-instance/tests/engine-swap/**`; the server and the container are M06).

## Why

Everything the terminal trusts is decided in one function: given a verified caller and a signing request, either one number, one document, one key record, one outbox row and one audit entry exist, or none of them does (acceptance criterion 2). The same function runs in the local instance and the cloud instance (doc 3 section 7.2: "no duplicated business logic"), so it takes its differences through the six ports of E6 and stays free of transport.

## What Changes

- **Engine** `packages/mfl-core/src/engine/`: `createFiscalEngine(options): FiscalPort` implementing the five operations of E7 with the guarantees of D6; steps in a fixed order; plug-in composition; registry check by capability; error mapping to the 32-code catalogue.
- **Limits** `src/limits/`: per-credential amount limit, rate limit (in-memory token window behind a `RateLimiter` interface), allowed kinds.
- **Audit** `src/audit/`: chain append, `verifyAuditChain`, refusal audit policy.
- **PostgreSQL store** `src/pg/`: `PgSigningStore` implementing `SigningStore`, canonical schema SQL (`src/pg/schema/*.sql`), atomic counter in one statement, submission-status columns, restore-ready flags; passes the 16 `SigningStore` cases.
- **Local instance database**: Liquibase changesets of `mfl_local` (`core/`, `audit/`) that include the canonical schema, tables with forced RLS and harness registration.
- **Conformance target** `mfl-core-engine`: in-process target with a test-only `ConformanceControl` passing the 59 cases of E7 that need the capabilities base, lease, clock, limits, scope, revocation, registry-check and outbox-control (63 minus 3 http-binding cases and 1 deterministic case).
- **Counter durability test** (R-1 c): 100 random kills of a child process plus fault injection at each step.
- **Swap test**: the fake signer replaced by the Chile plug-in and a seeded test custody, in `services/local-instance/tests/engine-swap/`.

Not built: HTTP server, device registration, relay, container (M06); cloud adapters (M07); standby (M08); central registry and outbox (M09, M10).

## Capabilities

### New Capabilities

- `instance-sign-flow`: the sign, consult, folio status, reconcile and submission status flows, idempotency, registry check, conformance.
- `instance-limits-time-audit`: limits, time rule, restore guard, revocation, audit chain and refusal audit.
- `instance-pg-store`: the PostgreSQL `SigningStore`, schema, atomic counter, durability tests.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written.
- Tables (database `mfl_local`, tenant-scoped with forced RLS, harness registered): `instance_lease`, `signing_key_record`, `signed_document`, `outbox_row`, `instance_flags`, `audit_entry`.
- Findings for the S-3 reviewer (not added here): F-1 the E6 `SigningStore` has no place for the last trusted time or the instance flags (revoked, restore pending), so they are engine options and adapter methods outside the frozen port (design D5); F-2 the canonical schema is written once here and copied by M07 into the cloud changelog (parity test); F-3 E7 D6.3 says an error stores nothing, while E6 `AuditDraft.result: 'refused'` implies audit rows for refusals: this change audits a short list of security-relevant refusals in a separate transaction (design D6); F-4 `submissionStatus` beyond `queued` depends on relay results that M06 and M09 write.
- Tax and SII statements: none asserted. Time and lease limits are configuration.

## Open questions (defaults taken, see `design.md`)

OQ-M05-1 signing inside the transaction; OQ-M05-2 default limits; OQ-M05-3 maximum clock skew; OQ-M05-4 key record retention; OQ-M05-5 which refusals are audited; OQ-M05-6 engine options for time anchor and flags.
