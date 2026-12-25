# Design: MFL instance core (M05)

## Context

E7 fixes what the instance must do (D4 to D6) and the 63 cases that prove it. E6 fixes the ports. M02 supplies the country behaviour. This change composes them. The architecture's sequence (doc 3 section 7.3): authenticate, check scope and limits, check key not seen, then **one transaction**: take next number, build and sign, write the journal copy, write the outbox row; respond after commit.

## Goals / Non-Goals

**Goals**: the guarantees of E7 D6 as tests; no duplicated logic between local and cloud; no key in any log or error; conformance for the capabilities this engine can show without HTTP.
**Non-Goals**: transport, device registration, relay, lease renewal, key custody adapters, standby, central registry.

## Decisions

### D1. Engine options (not ports, so E6 stays frozen)

```ts
export interface EngineOptions {
  readonly instance: { readonly id: string; readonly kind: 'local' | 'standby' | 'cloud' };
  readonly plugin: CountryPlugin;                // E7 D8
  readonly store: SigningStore;                  // E6
  readonly custody: KeyCustody;                  // E6
  readonly clock: Clock;                         // E6
  readonly registry?: RegistryClient;            // E6; present only when the capability is declared
  readonly limits: LimitsConfig;                 // D4
  readonly rateLimiter: RateLimiter;             // D4
  readonly flags: InstanceFlags;                 // { isRevoked(), restorePending() }
  readonly timeAnchor: TimeAnchor;               // { latestTrustedTime(): IsoDateTime | null }
  readonly settings: { maxClockSkewSeconds: number; failClosedOnInDoubt: () => boolean; lowBalanceThreshold: number };
  readonly sha256Hex: (text: string) => string;
}
export interface Caller { readonly tenantId: string; readonly storeId: string; readonly terminalId: string }
```

`createFiscalEngine(options)` returns `{ port: (caller) => FiscalPort }`: the transport (M06, M07) verifies the token and builds the `Caller`; the engine never sees a token. A caller outside the instance's tenant or store, or without a terminal id, is `SCOPE_VIOLATION` with a message that names no owner (E7 D7.2).

### D2. Sign flow (fixed order, each step has a test)

1. Validate the request with the E7 schemas (closed request, `apiVersion`, size is the transport's): `VALIDATION_ERROR`, `UNSUPPORTED_API_VERSION`.
2. `flags.isRevoked()` gives `INSTANCE_REVOKED`.
3. Scope (D1), allowed kind (`DOCUMENT_KIND_NOT_ALLOWED`), amount (`LIMIT_AMOUNT_EXCEEDED`), rate (`RATE_LIMITED` with `retryAfterSeconds`).
4. Plug-in `documentBuilder.validate(draft)` (includes the five arithmetic checks): violations map to `VALIDATION_ERROR` or, for the five checks, `TOTALS_MISMATCH` with `check`, `declared`, `computed`.
5. `payloadHash` = `payloadHashOf(document, sha256Hex)` (E7 D5).
6. Key lookup (read): same key and hash gives the stored document with `result: "replayed"` (no number, no write); other hash gives `KEY_REUSED_DIFFERENT_PAYLOAD`.
7. Registry (capability `registry-check`): `lookup(signingKey)`: `known` gives `KEY_SIGNED_ELSEWHERE`; `unknown` gives `registryCheck: "checked"`; `unreachable` gives `unchecked`, except `inDoubt` true with `failClosedOnInDoubt()` true, which gives `REGISTRY_UNREACHABLE`. Without the capability: `not_applicable`.
8. Pre-checks that need no number: restore guard (`LEASE_EXPIRED` with reason `restore_pending_renewal`), time rule (D4), `offlinePolicy.decide` over `store.folio(kind, now)`: `LEASE_EXPIRED` (reason `expired`), `LEASE_EXHAUSTED`, `CLOCK_ANOMALY`.
9. `custody.open({ purpose: 'document_signing', id: legalEntityRef })`: `KeyUnavailableError` maps to `CERTIFICATE_ERROR` or `CAF_ERROR` (503, `other_instance`); nothing is stored.
10. **Transaction** (`store.transaction`): re-check the key inside (a concurrent request may have won: `KeyExistsError` or a found record gives the replay path), `takeNextNumber` (`no_lease`, `lease_expired`, `lease_exhausted` map to the codes of step 8: the SQL is authoritative, step 8 is a cheap early exit), `documentBuilder.build`, `documentSigner.sign` with `KeyAccess` = the handle, `documentSigner.verify` (a failed verify gives `SIGNATURE_ERROR` and rolls back), `saveSigned`, `enqueueOutbox`, `appendAudit`. Any throw rolls back all of it.
11. Build the response (`SignedDocumentView`, `instance`, `nonFiscal` false for `local`, `standby`, `cloud`), validate it against the E7 response schema in development builds, return after commit.

Signing inside the transaction (OQ-M05-1) is deliberate: a failed signature cannot leave a skipped number, and the counter row lock serialises signs per instance and kind for the duration of one signature. The cost is throughput per instance and kind (one signature at a time); acceptance of the 24-terminal reference store (`architecture.md` OQ-16 placeholders) is measured in task 8.5 and reported, not asserted.

`consult` reads by key and answers `signed`, `not_found`, or with the capability `known_elsewhere`; it works with an expired lease and never writes. `folioStatus` reads the lease and counts and computes `lowBalance` from `settings.lowBalanceThreshold`. `reconcile` follows E7 D4.6 over the caller's own terminal only. `submissionStatus` reads the local outbox row (D3).

### D3. PostgreSQL store (`packages/mfl-core/src/pg/`)

Canonical schema `src/pg/schema/0001-core.sql` and `0100-audit.sql` (parameterless, schema-qualified by the connection `search_path`), included by the local-instance changelog and copied byte-for-byte by M07 (parity test `assertSchemaEqualsCanonical`). The cloud instance serves many tenants in one database, so **every primary key, unique index, partial unique index and EXCLUDE constraint below has `tenant_id` as its first column** (harmless on the single-tenant local database). `PgSigningStore` is constructed per tenant transaction (`new PgSigningStore(client, tenantId)` inside `withTenant`), so the frozen `SigningStore` interface needs no tenant parameter.

| Table | Columns (all with `tenant_id`) | Constraints |
|---|---|---|
| `instance_lease` | `lease_id pk`, `kind`, `series`, `first`, `last`, `last_assigned`, `expires_at`, `state`, `installed_at` | CHECK `first <= last`, CHECK `last_assigned IS NULL OR last_assigned BETWEEN first AND last`; partial unique index on `(tenant_id, kind, coalesce(series,''))` where `state = 'active'`; EXCLUDE on `(tenant_id =, kind =, coalesce(series,'') =, int8range(first,last,'[]') &&)` (`btree_gist`) |
| `signing_key_record` | `(tenant_id, signing_key)` pk, `payload_hash`, `kind`, `series`, `number`, `lease_id`, `document_ref`, `signed_at`, `terminal_ref` | unique `(tenant_id, kind, coalesce(series,''), number)` |
| `signed_document` | `(tenant_id, document_ref)` pk, `legal_entity_ref`, `kind`, `type_code`, `series`, `number`, `issued_at`, `environment`, `document_hash`, `signed_bytes bytea`, `media_type`, `representation jsonb` | unique `(tenant_id, kind, coalesce(series,''), number)` |
| `outbox_row` | `outbox_id pk`, `(tenant_id, signing_key)` unique, `kind`, `series`, `number`, `document_hash`, `created_at`, `relayed_at`, `submission_status` (default `queued`), `attempts`, `last_error_code`, `authority jsonb`, `status_updated_at` | submission columns outside the E6 `OutboxRow` type (F-4) |
| `instance_flags` | one row per tenant: `revoked`, `restore_pending`, `last_trusted_time` | |
| `audit_entry` | `seq`, `at`, `event`, `kind`, `number`, `document_hash`, `terminal_ref`, `result`, `previous_hash`, `hash` | `seq` unique per tenant, no UPDATE or DELETE grant |

`takeNextNumber` is one statement: `UPDATE instance_lease SET last_assigned = coalesce(last_assigned, first - 1) + 1 WHERE kind = $1 AND state = 'active' AND expires_at > $2 AND coalesce(last_assigned, first - 1) < last RETURNING lease_id, series, last_assigned`; zero rows are classified by a second read into `no_lease`, `lease_expired` or `lease_exhausted`. The row lock held until commit serialises concurrent transactions on the same lease, and a rollback restores the counter. The table has no sequence, so a rollback never skips a number.

`installLease` rejects overlap with `LeaseOverlapError` (E6) and a first number not above the last number ever assigned in an overlapped lease.

The adapter exports `PgInstanceAdmin` (outside the port): `setRevoked`, `setRestorePending`, `setTrustedTime`, `applySubmissionResult`, `markRelayed`, used by M06 and M09 and by the conformance control.

### D4. Limits, time, restore, audit

- `LimitsConfig { maxAmount: Decimal | null, maxPerMinute: number | null, allowedKinds: DocumentKind[] }`, per credential. Placeholder defaults (OQ-M05-2): `maxAmount` `"10000000"`, `maxPerMinute` 60, all three kinds; the instance settings may override per terminal. Compare with exact decimal arithmetic on integers scaled by 10^6 (E7 D4.2). Rate limiter: sliding window of 60 seconds keyed by `terminalId`; `retryAfterSeconds` = seconds until the oldest hit leaves the window, at least 1.
- Time rule (E7 D6.4): `now = clock.now()`; `CLOCK_ANOMALY` `earlier_than_last_signature` when `now` is before the `signed_at` of the latest key record of the same kind; `far_from_trusted_time` when `|now - timeAnchor.latestTrustedTime()|` exceeds `maxClockSkewSeconds` (default 300, placeholder, OQ-M05-3) and an anchor exists. The document `issuedAt` is `now`, never the terminal's.
- Restore guard: `flags.restorePending()` makes every sign answer `LEASE_EXPIRED` with `details.reason: "restore_pending_renewal"` until M06 clears it after a new lease is installed (R-1 e, tested end to end in M06).
- Audit: `appendAudit` inside the sign transaction for each signature (`event` `document.signed`, or `document.signed.unchecked` when `registryCheck` is `unchecked`, so the count of unchecked in-doubt signatures of ADR-007 layer 8 is readable from the chain). Refusals (OQ-M05-5) of the classes `SCOPE_VIOLATION`, `LIMIT_AMOUNT_EXCEEDED`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `CLOCK_ANOMALY`, `INSTANCE_REVOKED`, `LEASE_EXPIRED`, `LEASE_EXHAUSTED`, `DOCUMENT_KIND_NOT_ALLOWED` are audited with `result: 'refused'` in a **separate** transaction after the request fails, at most one entry per (terminal, code) per 60 seconds, so a flood cannot grow the chain without bound. The chain hash is the delimiter form of E6 D3; `verifyAuditChain` returns the first bad `seq` or null.
- Key record retention (OQ-M05-4): records and documents are kept; no purge in Phase 2. E7 D5.4 requires at least the lease life plus the outbox retention; keeping all satisfies it. A purge policy is a later change with a retention source.

### D5. What the frozen ports do not carry (F-1)

`SigningStore` has no method for the last trusted time or for flags. They are engine options (`timeAnchor`, `flags`) backed in PostgreSQL by `instance_flags` through `PgInstanceAdmin`. The in-memory fakes of E6 get small test-only implementations of both interfaces in `packages/mfl-core/src/engine/testing/`. No E6 file changes.

### D6. Conformance target and kill tests

`mfl-core-engine` is a `ConformanceTarget` with `kind: 'local'`, capabilities `base, lease, clock, limits, scope, revocation, registry-check, outbox-control`, a `ConformanceControl` that writes to the store (setClock on a settable clock, lease hooks through `PgInstanceAdmin`, `setLimits`, `revokeInstance`, `useCredential`, `seedRegistry` on a fake registry, `advanceSubmission` through `applySubmissionResult`). It must pass the cases of those capabilities: 33 base + 8 lease + 1 clock + 3 limits + 3 scope + 1 revocation + 5 registry-check + 5 outbox-control = 59 cases; the 3 http-binding cases (M06) and the deterministic case (test signer only) are skipped. Recomputed from the E7 table (63 total: 33 + 8 + 1 + 3 + 3 + 1 + 5 + 5 + 3 + 1 = 63).

Kill test (R-1 c, acceptance criterion 2): a child process (`packages/mfl-core/src/pg/kill-tests/child.ts`) runs a loop of sign requests against PostgreSQL and prints a line per response; the parent kills it with `SIGKILL` after a seeded random delay of 0 to 200 ms, restarts it, and repeats 100 times with seeds 1 to 100. After each kill the invariant holds: `count(signed_document) = count(signing_key_record) = count(outbox_row) = count(audit_entry where event = 'document.signed') = last_assigned - first + 1`, no gap, and the audit chain verifies. A second test injects a failure after each of the 4 steps of the `SigningStore` faults plus "before commit" and "after commit, before response", then retries the same key: the result is one document and the same number.

### D7. Build differences found in run 4 (lane l6; artifacts updated before the code)

- **D7.1 Engine read interface (extends D1, D5).** `SigningStore` has no read for the last signature time, the documents of a terminal in a window or the submission row of a key. `EngineOptions` gains `reads: EngineReads` (`lastSignatureAt(kind)`, `documentsInWindow(terminalRef, from, to)`, `submissionOf(signingKeys)`), implemented by `PgInstanceAdmin` and by a fake in `engine/testing/`. No E6 file changes. `legalEntityRef` and `environment` come from the options (`instance.legalEntityRef`) and from `custody.describe(ref).environment`; the Chile swap test therefore uses `certification` (`test` is refused by M02 D4).
- **D7.2 Replay data (extends D3).** `StoredDocument` has no `currency`, `totals` or `registryCheck`. They are stored inside `representation` jsonb under the reserved members `view` (the full `SignedDocumentView` minus the signed data) and `registryCheck`, so the frozen shapes stay intact and a replay or consult rebuilds the view without the plug-in.
- **D7.3 Canonical schema and the changelog (extends D3).** The Liquibase container mounts only `services/`, so a changelog cannot include `packages/mfl-core/src/pg/schema/*.sql`. The canonical files are copied byte-for-byte as the body of `services/local-instance/db/changelog/{core/0001,audit/0100}`; a unit test proves byte equality, `assertSchemaEqualsCanonical` proves the migrated schema. The canonical files hold tables, constraints, indexes, enabled and forced RLS and one tenant policy per table that applies to PUBLIC (the application role has no BYPASSRLS); roles and grants are service-specific (`core/0002`, `audit/0101` for `mfl_local_app`; M07 adds its own). Numbers `core/0001-0009` are M05, M06 starts at `core/0010`.
- **D7.4 Concurrency (extends D3).** The audit append and the refusal audit take a tenant-level `pg_advisory_xact_lock` first (the chain is a single sequence while the lease row locks are per kind). The refusal throttle (one entry per terminal and code per 60 s) is checked under the same lock; `AuditDraft` has no code field, so the code is part of `event` (`refusal.<CODE>`). `KeyExistsError` is raised only for a 23505 on the `signing_key_record` primary key; the engine then rolls back and answers the replay from a fresh read. `takeNextNumber` runs before the in-transaction key re-check so the counter row lock serialises racing requests. `now` is always a parameter, never the database clock.
- **D7.5 Lease state and `used` (extends D3).** The conformance hooks `expireLease` and `exhaustLease` act on the lease row (`expires_at := now`, `last_assigned := last`); `used` is `sum(last_assigned - first + 1)` over all leases of the kind, so FP-S16 reads `used` before the hook and compares after the sign refusal, not across the hook. A renewal retires the previous active lease (`state := 'retired'`) before the new one is installed.
- **D7.6 Request validation (extends D2 step 1).** The E7 schemas are loaded with Ajv and the file system by `@cc-suit/fiscal-port/conformance/validators`, which a Lambda bundle cannot use. The engine carries a hand-written structural validator (`engine/request-validation.ts`), the same rule set as the test signer, and a unit test compares it with the schemas on the golden examples and on mutations. Request to the orchestrator: export one validator from `@cc-suit/fiscal-port` and delete the copy.

- **D7.7 Options as read per request, conformance on PostgreSQL (extends D1, D6).** `limits` and `settings.lowBalanceThreshold` are functions (`() => LimitsConfig`, `() => number`) because the instance settings and the conformance control change them while the engine runs; `failClosedOnInDoubt` already was one. `refusalAuditor` is a sixth engine option (`audit/`): `PgInstanceAdmin.record` checks the 60-second window under the chain lock, `createInProcessRefusalAuditor` serves the in-memory store. The E6 in-memory store has no way to expire or exhaust a lease, so the 59-case conformance run (task 4.1) uses the PostgreSQL store only; the engine unit tests (3.1 to 3.4) use the in-memory store through `engine/testing/test-kit.ts`. Chile swap (6.2): the plug-in refuses the generic suite draft in four cases, listed in `engine-swap.test.ts` (`FP-S09`, `FP-F03`, `FP-X01`, `FP-X02`).
- **D7.8 `folio` states.** `exhaustLease` sets the lease `state` to `exhausted` without moving the counter, so `used` (the sum of `last_assigned - first + 1` over all leases of the kind) does not change and FP-S16 holds. A new lease retires the active one of its kind and series in the same transaction as the insert; an overlap is checked first, so a refused install retires nothing.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Signing inside the transaction limits throughput | slow checkout at peak | measured in 8.5; extract signing out of the lock later (gap tolerated by the profile) as a spec update |
| Engine options drift from the ports | M06 and M07 diverge | one `createFiscalEngine`, options type exported, conformance run by both |
| Refusal audit grows | disk | one entry per (terminal, code) per 60 s |
| In-memory rate limiter in the cloud | limit not shared across Lambdas | M07 supplies a database-backed limiter |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M05-1 | Sign inside the transaction | yes |
| OQ-M05-2 | Default limits | 10,000,000 and 60 per minute, placeholders |
| OQ-M05-3 | Clock skew | 300 s placeholder |
| OQ-M05-4 | Retention | keep all |
| OQ-M05-5 | Audited refusals | list of 8 codes |
| OQ-M05-6 | Where time anchor and flags live | engine options and `instance_flags` |
