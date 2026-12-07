# POS terminal signing journal client (P24): fiscal client, bounded wait and query, journal recovery, no key on the terminal

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P24 of `architecture.md`. Roadmap increment 2S.4 (terminal journal). Phase 2S acceptance criteria 3 (terminals hold no key) and 7 (no instance reachable, no document, sale blocked), risks R-2 (terminal half, one instance), R-5, R-9.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2S.4.
- **Wave**: 4. Lane L15 (first of P24, P25, P19).
- **Depends on**: E7 (the vendored fiscal port, its HTTP client `createHttpFiscalPort`, the error catalogue, `assertFiscalGrade`, the test signer for tests), P01 (`FiscalGateway` contract), P02 (SQLite adapter and runner), P10 (the request flow and the journal writes it already makes), P04 (single owner of `createLanFetch`, `lanHeaders`, `recoverLanAuth` and `DeviceAuth`, S-1 amendment A-2; this change builds no proof), E4 (as amended by A-6, A-8 and A-10).
- **Depended on by**: P25 (failover composes the single-instance clients of this change), P19 (in-doubt data), P23 (criteria 3 and 7 of Phase 2S, risk R-2).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-mfl-fiscal-port` (E7): `FiscalPort`, `createHttpFiscalPort({baseUrl, fetch, headers, timeoutMs})` (no retry, no failover, no journal: those are this change and P25), `PortResult`, `PortError` with `retryHint` and `origin`, the catalogue of 32 codes, `UNSUPPORTED_API_VERSION` with `supportedVersions`, `X-Fiscal-Port-Version`, `assertFiscalGrade`, operations `sign`, `consult`, `reconcile` (500 entries, `answered`, `in_doubt`, `pending`), the test signer and its fault control (`dropResponseAfterCommit`, `REQUEST_TIMEOUT`, `TRANSPORT_ERROR`).
  - `openspec/changes/pos-mfl-admin-api-contracts` (E7b): `getLocalHealth` and `getCloudHealth` (`GET /instance/v1/health`, public, `HealthResponse`), `getLocalStatus` and `getCloudStatus` (`InstanceStatus` with `signing.ready` and `blockers`), extracted into `vendor/fiscal-port/fiscal-port/terminal-api/terminal-api.v1.json`.
  - `openspec/changes/pos-terminal-store-contract` (E4): `FiscalJournalRepository` (`appendRequest`, `markInDoubt(idempotencyKey, {at, reason})`, `recordResponse` (from `REQUESTED` and from `IN_DOUBT`), `get`, `findBySale`, `listUnanswered` (both unanswered states, oldest `requestedAt` first)) with `FiscalJournalEntry.state` `REQUESTED` | `IN_DOUBT` | `ANSWERED`, `inDoubtAt`, `inDoubtReason` (amendment A-6), `HttpPort` (amendment A-8), the pre-created `packages/store-sqlite/src/adapter/repositories.ts` (amendment A-10), `EventLogRepository`, `ClockPort`, `SecureRandomPort`, `STATUS_SLOT`.
  - `openspec/changes/pos-sync-upload-contract` (E5): kind `SIGNING_JOURNAL`.
  - `openspec/changes/pos-device-credential-k2-extension` (E1): by name, the auth of the LAN and cloud calls (through P04).
  - Same-repo changes of earlier waves: `pos-terminal-sale-domain` (P01: `FiscalGateway`, `recordUploadedEventIn`), `pos-terminal-tender-and-receipts` (P10: `requestDocument`, the journal order of effects, `FISCAL_POLICY`), `pos-terminal-enrolment-and-identity` (P04), `pos-terminal-local-store-sqlite` (P02).
- **Owned paths** (lane L15, `parallel-plan.md` section 6): `packages/fiscal-client/**`, `apps/terminal/src/app/features/supervisor/**` (the provider file, the signing status slot and the `supervisor/signing` route; P19 adds the attention page later in the lane), `packages/store-sqlite/src/repositories/fiscal-journal.sqlite.ts` (replaces the E4 stub in place; `src/adapter/repositories.ts` is never edited, amendment A-10), `packages/store-sqlite/src/migrations/fiscal/**` (range 7xx), the i18n key `supervisor` (shared with P19, same lane).

## Why

The terminal never holds a key and never signs: it asks an instance, waits a bounded time, and when the answer is lost it asks again by key before it dares to ask for a second number. This change builds the terminal's side of that rule for one instance: the client with its timeouts and version window, the readiness that the pay screen reads, the journal that survives a crash, the recovery at start, and the proofs that no key material ever reaches the terminal. Choosing between several instances is P25.

## What Changes

- **`@cc-suit/fiscal-client`**: `createFiscalClient` for one instance target over an injected authenticated `HttpPort['fetch']` (the fetch returned by `createLanFetch` of P04 for LAN targets, a bearer fetch for the cloud; no own proof): `sign` (bounded wait, no retry), `consult` (bounded query with 3 attempts), `reconcile` window, version window (`UNSUPPORTED_API_VERSION`, `X-Fiscal-Port-Version`), a result shape that `FiscalGateway` of P01 accepts structurally. No dependency on `pos-core` and no signing code.
- **Readiness and level**: health probe every 10 s and on demand, status call for the blocker, `readiness()` with reason, detail and `updateRequired`, a freshness bound of 30 s, level `N0` or blocked for one instance.
- **Journal recovery**: at start and every 60 s, unanswered journal entries (`listUnanswered`, both states) are queried by key, answered ones are recorded, the sale is completed by the P10 flow; an entry still `REQUESTED` after the bounded wait is marked with `markInDoubt` (explicit `IN_DOUBT` state, S-1 amendment A-6); `SIGNING_JOURNAL` events for in doubt and resolved.
- **Reconcile**: on demand, the journal window is sent to `reconcile` and the results update the in-doubt marks.
- **SQLite**: `fiscal-journal.sqlite.ts` (stub replaced in place) and migration `fiscal/700-fiscal-journal.sql`, conformance block `fiscal-journal`.
- **No key on the terminal**: dependency test, key-marker scans of storage, logs, journal and a heap snapshot after 100 signings, bundle test, production guard.
- **Terminal feature**: the provider of the gateway, the status slot (instance kind and level), the `supervisor/signing` page listing in-doubt entries with "check now".

No choice between instances, no failover, no device registration with the instance (P25), no attention page (P19), no credit note rule, no certificate or CAF code of any kind.

## Capabilities

### New Capabilities

- `fiscal-client-core`: the client, timeouts, bounded wait and query, versions, results.
- `fiscal-readiness-and-level`: probes, readiness, level, the slot.
- `journal-recovery-and-reconcile`: recovery at start, in-doubt events, reconcile, the signing page.
- `fiscal-journal-sqlite`: table, triggers, conformance.
- `no-key-on-terminal`: the R-5 guards.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `packages/fiscal-client` imports the vendored fiscal port and the types of `@cc-suit/store-ports` and `@cc-suit/device-ports` (`HttpPort`); it imports no signing, certificate or XML-signature library (E3's `check:no-key-deps` already guards the whole graph).
- The default gateway of P01 stays in force until the provider of this change is installed, so a build without it cannot issue.

## Open questions and findings (defaults in `design.md`)

OQ-P24-1 timeouts; OQ-P24-2 probe interval and freshness; OQ-P24-3 consult retry schedule; OQ-P24-4 recovery cadence; OQ-P24-5 where the in-doubt mark lives (resolved by amendment A-6: explicit `IN_DOUBT` state); OQ-P24-6 the reconcile trigger.
Findings resolved by S-1 amendments (A-2, A-6, A-8, A-10, A-27) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
