# Design: POS terminal signing journal client (P24)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L15, wave 4. Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.2 (journal written before sending and before printing), 6.8 (crash recovery rows for the journal), 7.2 (signing flow, "no operation exports a key"), 7.6.3 layers 1 and 2 (sale-derived key, bounded wait and query), 7.8 (levels, no N2), 8.4; `docs/pos-platform/04-roadmap.md` section 7 (2S.4, criteria 3 and 7); `architecture.md` (R-2, R-5, "N2 contingency"); E7 design D2 to D7, D9 and D12; E7b `instance-companion-api`; P01 design D12 (`FiscalGateway`); P10 design D3. Timeouts and probe numbers are labelled placeholders for the acceptance run (OQ-16), not requirements. Tax statements: none; the instance decides every fiscal rule.

## Context

P10 already writes the journal around the sign call and handles the error classes, including a `consult` after an unknown outcome. What it does not own is how long the terminal waits, how it talks to a real instance over an authenticated link, whether an instance is ready before the first tender, what happens to an unanswered journal entry after a crash, and the proof that the terminal holds no key. The gateway contract (`FiscalGateway`: `sign`, `consult`, `readiness`) is an abstract class of `pos-core` (P01 D12); `packages/fiscal-client` stays independent of `pos-core` (architecture D-1: it depends only on the vendored fiscal port) and satisfies the contract structurally, and the app wiring provides it.

## Goals / Non-goals

**Goals**
- One instance, a bounded wait for every call, a bounded query by key before anything is treated as in doubt, and a readiness the pay screen can trust.
- A crash between request and response, or response and completion, is repaired at the next start without a second number.
- Provably no key, certificate or numbering material on the terminal.

**Non-goals**
- Choosing between instances, failover, sticky level, registration with the local instance, the in-doubt registry protocol on the terminal (P25). Receipt printing (P10). Any signing, XML or certificate code (MFL). Annulment.

## Decisions

### D1. Package shape

`packages/fiscal-client/src/`: `client.ts`, `consult.ts`, `probe.ts`, `readiness.ts`, `recovery.ts`, `reconcile.ts`, `types.ts`, `index.ts`. It imports `@cc-suit/fiscal-port` (vendor alias, E7), `@cc-suit/store-ports` (types), `@cc-suit/device-ports` (type `HttpPort` only, A-8) and nothing else of this repository; a test asserts its `package.json` dependencies and its import graph. `apps/terminal/src/app/features/supervisor/`: `supervisor.providers.ts` (provides `FiscalGateway` with the client, `STATUS_SLOT` with the signing status slot), `signing-status-slot.component.ts`, `signing-page.component.ts` (route `supervisor/signing`), `in-doubt-list.component.ts`. Strings `supervisor.signing.*`.

### D2. `createFiscalClient`

```ts
createFiscalClient(deps: {
  target: { kind: 'local' | 'standby' | 'cloud'; baseUrl: string };
  fetch: HttpPort['fetch'];               // already authenticated by the app: `createLanFetch` of P04 for LAN targets (A-2), a bearer fetch for the cloud; this package builds no proof and hashes no body
  clock: ClockPort; random: SecureRandomPort;
  timeouts?: { signMs: number; consultMs: number; healthMs: number; statusMs: number };   // 5000, 3000, 2000, 3000
  onEvent?: (e: ClientEvent) => void;     // for tests and the supervisor page, never carries a body
}): FiscalClient   // { sign, consult, consultOnce (added by P25), reconcile, probe, readiness }
```
Internally it uses `createHttpFiscalPort({ baseUrl, fetch, headers: {}, timeoutMs })` of E7 with one port per timeout class. It never retries `sign`: a timeout is returned as `REQUEST_TIMEOUT` (`retryHint: consult_first`) and a network failure as `TRANSPORT_ERROR`, both from the port. It adds nothing to the request except `requestId` (a UUID per attempt from `SecureRandomPort`) when the caller left it out; the `signingKey`, the `inDoubt` flag and the `document` are the caller's (P10). Responses are returned as the port returns them; the client only adds the **version window** and the **guard against unusable instances**:
- Version: the request carries `apiVersion: "1"`. An answer `UNSUPPORTED_API_VERSION` with `supportedVersions` that does not include `"1"` sets the client state `updateRequired` true (kept until a later answer succeeds) and the error is returned unchanged. A response header `X-Fiscal-Port-Version` with a major other than 1 on a success sets the same state and logs a client event `PORT_MAJOR_UNKNOWN` (the body is still handed to the caller: a minor difference is normal, E7 D11).
- Placeholders (OQ-P24-1): `signMs` 5,000 (ten times the local p95 target of 500 ms and three times the cloud's 1,500 ms), `consultMs` 3,000, `healthMs` 2,000, `statusMs` 3,000.
Worst case before an unknown outcome is declared by a single-instance flow: sign 5,000 + three consults of 3,000 with two gaps of 1,000 = 5,000 + 9,000 + 2,000 = **16,000 ms**, which the pay screen announces ("waiting for the signing service, up to 16 seconds") before the first retry.

### D3. Bounded query (`consult`)

`FiscalClient.consult(request)` calls `consult` of the port up to **3** times: the first at once, the second 1,000 ms after the first attempt ended, the third 1,000 ms after that, each bounded by `consultMs`. It stops at the first `ok: true` answer (any status: `signed`, `not_found`, `known_elsewhere`) or at an error that repeating cannot change (`SCOPE_VIOLATION`, `UNAUTHENTICATED`, `UNSUPPORTED_API_VERSION`, `VALIDATION_ERROR`); a `RATE_LIMITED` answer waits its `retryAfterSeconds` (capped at 3,000 ms) and counts as an attempt; transport failures and timeouts go to the next attempt. After 3 transport failures it returns the last error (`origin: client`). `consult` never writes, never consumes a number, and is safe to repeat (E7 D4.4). The attempt gaps are injected (`delay`), so tests run with a fake clock.

### D4. Probe and readiness

`probe()` calls `GET {baseUrl}/instance/v1/health` (unauthenticated, E7b) with `healthMs` and returns `HealthResponse` or a failure; when the answer is `degraded` it also calls `getLocalStatus` or `getCloudStatus` (authenticated, `statusMs`) to read `signing.blockers`. `readiness()` is a function of the **last probe** and the clock:

| Last probe | `ready` | `reason` | `detail` |
|---|---|---|---|
| `status: ok` with `"1"` in `supportedApiVersions`, at most 30,000 ms old | true | `OK` | null |
| `status: ok` but `"1"` not supported | false | `UNKNOWN` | `API_VERSION`, `updateRequired` true |
| `status: degraded`, blockers contain `lease_expired`, `lease_exhausted` or `no_lease` | false | `LEASE_EXPIRED` | the first blocker |
| `status: degraded`, other blockers (`custody_locked`, `database_unavailable`, `revoked`, `clock_anomaly`, `environment_unset`) | false | `UNKNOWN` | the first blocker |
| `status: unavailable`, timeout, transport failure, HTTP 5xx | false | `NO_INSTANCE` | null |
| no probe yet, or the last one older than 30,000 ms | false | `UNKNOWN` | `STALE` |

The probe runs every 10,000 ms while the checkout or pay screen is open (a timer owned by the terminal provider, not by the package) and **immediately** when the pay screen opens or when a sign answers with a `retryHint: other_instance` error, and the pay screen waits for it (at most `healthMs`) before deciding "no signing service". A `HealthResponse` carries no identifier, so the instance's id and kind are those of the configured target (`target.kind`) and of the last signed response. A 429 on the health route keeps the previous state and does not shorten the interval. The level reported with one instance is `N0` when `ready` and null otherwise; P25 adds `N1`. The value `N2` does not exist in this code (a test greps the package for `N2`).

### D5. Journal recovery at start and while running

`recoverJournal({ journal, store, client, complete, clock, now })`:
1. `journal.listUnanswered()` returns the entries `REQUESTED` and `IN_DOUBT` that have no response, oldest `requestedAt` first (E4, amendment A-6).
2. A `REQUESTED` entry younger than `inDoubtAfterMs` (20,000 ms: the 16,000 ms worst case plus a 4,000 ms margin) is still inside its bounded wait and is skipped. A `REQUESTED` entry that reached the expiry of the bounded wait (age at least `inDoubtAfterMs`) is marked **explicitly**: in one `store.transaction`, `journal.markInDoubt(signingKey, { at: now, reason: 'WAIT_EXPIRED' })` and the event `SIGN_IN_DOUBT` `{ signingKey, saleId, ageSeconds, reason }` through `recordUploadedEvent` with `eventId` from `deterministicEventId('SIGNING_JOURNAL', 'SIGN_IN_DOUBT:' + signingKey)`, so a repeated pass changes nothing (`markInDoubt` twice is a no-op, the event is idempotent). The state is stored, not derived from age (S-1 amendment A-6; OQ-P24-5 resolved). An entry already `IN_DOUBT` is never skipped for age.
3. For each remaining entry (`IN_DOUBT`, or just marked): `client.consult({ signingKey })`. `signed` with the instance's `payloadHash` equal to the hash of the journalled request's `document`: call the app callback `complete(saleId)` (the wiring runs P10's `requestDocument`, which sees the journal entry, records the consulted document with `recordResponse` (accepted from `IN_DOUBT`) and completes the sale; no second `sign`); then the event `SIGN_RESOLVED` `{ signingKey, saleId, via: 'CONSULT', instanceKind, number }`. `not_found` calls `complete(saleId)` which signs with the frozen body (the instance never saw it; same key, same payload, one number). `known_elsewhere` is P25's case (single instance: left `IN_DOUBT` with the elsewhere details in the event). Consult unreachable: left for the next pass. A hash that differs gives `PAYLOAD_HASH_DIFFERS`, left and flagged.
4. Cadence: at app start (before the sale screen accepts a new tender), then every 60,000 ms while the app runs, at most 20 entries per pass (oldest first).
The function never signs by itself and never records a response itself (P10 owns the journal order); it only decides what to ask and then hands the sale to P10, so the sequence "journal response before completion" has one implementation.
Doc 3 section 6.8 rows covered: stop between request and response (consult before any new request); stop after the response and before printing (the receipt is printed from the journal, P10); the response is never recorded twice (E4 `RESPONSE_ALREADY_RECORDED`).

### D6. Reconcile

`reconcileWindow({ journal, client, windowStart, windowEnd, complete: false })` builds up to 500 entries from the journal rows whose `requestedAt` is in the window (`signingKey`, `payloadHash` of the journalled document, `series` and `number` of the response or null, `state` `answered` for an `ANSWERED` entry, `in_doubt` for an `IN_DOUBT` entry (the stored state), `pending` for a `REQUESTED` entry), sets `complete: true` when the window holds no more than 500 rows, and sends one `reconcile` request. Results: `match` changes nothing; `signed_on_instance` marks the key for recovery (the next `recoverJournal` pass consults it); `missing_on_instance` for an `in_doubt` entry means the instance never saw it (recovery will sign it with the frozen body); `payload_mismatch` and `number_mismatch` are shown on the supervisor page and written as the event `SIGN_RECONCILE_DIFFERENCE` (identifiers only); `instanceOnly` documents (the instance signed for this terminal and the journal has no row) are shown and written as `SIGN_INSTANCE_ONLY` (the terminal lost journal rows: a terminal database loss, R-9). It writes nothing to the journal. Trigger (OQ-P24-6): on demand from the signing page ("reconcile today") and offered after a till close; the automatic daily run belongs to the integration (P23). A window with more than 500 rows is sent in pages of 500 with `complete: false` except the last.

### D7. SQLite journal

`fiscal/700-fiscal-journal.ts` (a TypeScript module exporting `{ id: 700, sql }`, the form `check:store-migrations` requires): `fiscal_journal(idempotency_key TEXT PRIMARY KEY, sale_id TEXT NOT NULL, request_body TEXT NOT NULL, requested_at TEXT NOT NULL, response TEXT, responded_at TEXT, state TEXT NOT NULL CHECK (state IN ('REQUESTED','IN_DOUBT','ANSWERED')), in_doubt_at TEXT, in_doubt_reason TEXT CHECK (in_doubt_reason IS NULL OR length(in_doubt_reason) BETWEEN 1 AND 64), CHECK ((state = 'ANSWERED') = (response IS NOT NULL)), CHECK ((response IS NULL) = (responded_at IS NULL)), CHECK (state <> 'IN_DOUBT' OR in_doubt_at IS NOT NULL)) STRICT`; indexes `fiscal_journal_by_sale ON fiscal_journal(sale_id, requested_at)` and `fiscal_journal_unanswered ON fiscal_journal(requested_at) WHERE state IN ('REQUESTED','IN_DOUBT')`; triggers `fiscal_journal_no_delete` (abort `FISCAL_JOURNAL_APPEND_ONLY`), `fiscal_journal_request_immutable` (a `BEFORE UPDATE` that aborts when `request_body`, `requested_at`, `sale_id` or the key change, or when a stored `in_doubt_at` or `in_doubt_reason` would change), `fiscal_journal_response_once` (aborts `RESPONSE_ALREADY_RECORDED` when a recorded response or its time would change; the request trigger aborts `FISCAL_JOURNAL_REQUEST_IMMUTABLE`). `fiscal-journal.sqlite.ts` implements the E4 methods: `appendRequest` with the same key and the same canonical body returns `{entry, outcome: 'EXISTING'}`, a different body throws `KEY_REUSED_DIFFERENT_PAYLOAD`; `recordResponse` once, the same response again is a no-op; `markInDoubt` (`REQUESTED` to `IN_DOUBT`, the same call again a no-op, `ANSWERED` throws `RESPONSE_ALREADY_RECORDED`, an unknown key `ENTRY_NOT_FOUND`, a reason outside 1 to 64 characters refused); `recordResponse` from `REQUESTED` and from `IN_DOUBT`; `listUnanswered` returns both states in `requested_at` order (ties by key). It replaces the E4 stub `fiscal-journal.sqlite.ts` in place and edits no adapter file: `src/adapter/repositories.ts` is pre-created by E4 (amendment A-10).

### D8. The terminal wiring and the signing page

`supervisor.providers.ts` builds the client from `TerminalConfig.fiscal` of P04 (`local`, `standby`, `cloud`; a null member gives no target; amendment A-27, "remaining notes" item 3) and the authenticated fetch (LAN: the fetch from `createLanFetch` of P04 created with `recoverOn401: false` because the key of a local instance is registered by `registerDevice` (P25), not by the branch server route that `recoverLanAuth()` calls, amendments A-1 and A-2; cloud: bearer), provides `FiscalGateway` with it (`useValue`), starts the probe timer and the recovery timer, registers the signing status slot on `STATUS_SLOT` (icon and text: `N0` and the instance kind, "no signing service" when not ready, "update required" when `updateRequired`), and provides `FISCAL_POLICY` of P10 as `{ requireFiscalGrade: true }` (the production default restated, so the test signer is refused). `supervisor/signing` lists the in-doubt entries (sale number, age, state, last consult result) with a "check now" button (one `recoverJournal` pass for that key), the reconcile button, the instance status (version, level) and the last probe time; keyboard-first, loading and error states, disabled buttons while running, announcements. A sale whose document is not obtained stays blocked and suspendable (P08); nothing here deletes a journal entry.

### D9. End-to-end specs (written by P23, listed here)

`signing-status-shows-n0`, `no-signing-service-blocks-payment`, `in-doubt-resolved-by-consult-after-restart`, `reconcile-today`, `update-required-state`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| A key or certificate reaches the terminal (R-5) | Fraudulent documents | No dependency (graph test), marker scans of storage, logs, journal and a heap snapshot, bundle test (`no-key-on-terminal`) |
| A retry of `sign` after a lost answer | Second number | `sign` is never retried here; unknown outcomes go through `consult` first (P10, D3) |
| Probe stale or wrong | Payment taken with no instance | 30 s freshness, probe on demand, pay screen waits for it, pre-flight is advisory and the `AWAITING_DOCUMENT` path exists |
| Recovery signs a second document | Duplicate sale | Consult first, frozen body, same key on the same instance replays (E7 D5.4) |
| Long wait at the till | Queue grows | 16 s worst case announced; cart suspendable; placeholders measured in P23 |
| Test signer in production | Non-fiscal documents | `requireFiscalGrade` default true, bundle test |
| Journal rows lost with the terminal database | Unreconciled documents | `reconcile` `instanceOnly`, events uploaded as `SIGNING_JOURNAL` |

## Resolved by S-1 amendments and remaining notes

1. **The in-doubt mark.** Resolved by S-1 amendment A-6: E4 `FiscalJournalEntry.state` is `REQUESTED` | `IN_DOUBT` | `ANSWERED` with `inDoubtAt` and `inDoubtReason`, and `markInDoubt` exists. The derived-from-age rule is removed: this change calls `markInDoubt` at the expiry of the bounded wait (D5) and keeps the deterministic `SIGNING_JOURNAL` events.
2. **`deterministicEventId` and the optional `eventId`** are P01 additions made for this change (P01 design D7).
3. **Instance endpoints.** Resolved by S-1 amendment A-27: the base URLs of the local instance, the standby and the cloud instance are `TerminalConfig.fiscal` (`{ local, standby, cloud }`, each a URL or null) of P04, which owns `TerminalConfig` (WebView key `cc-suit.terminal-config`, written by the advanced section of the enrolment screen). This change keeps no configuration object, no reader and no `src/config.ts`; `supervisor.providers.ts` reads P04's `TerminalConfig` and builds one `target { kind, baseUrl }` per non-null member. The earlier request to P04 for a new member is withdrawn.
4. **`FISCAL_POLICY`** is declared by P10; this change provides its production value.
5. **Terminal API file.** The probe and status types come from `vendor/fiscal-port/fiscal-port/terminal-api/terminal-api.v1.json` (E7b extract); `HealthResponse` and `InstanceStatus` are read as data, not generated into types by this change (hand-written minimal types checked against the schema in a test).
6. **Signing level strings** `N0` and `N1` come from the K9 schema (`signingLevel` allows `N2`, never emitted); this change shows only those two.
7. **LAN authentication and fetch type.** Resolved by S-1 amendments A-2 and A-8: LAN calls go through the fetch returned by `createLanFetch` of P04 (no proof code, no body hash, no key registration here), typed `HttpPort['fetch']`.
8. **SQLite wiring.** Resolved by S-1 amendment A-10: only the `fiscal-journal.sqlite.ts` stub is replaced; `src/adapter/repositories.ts` is not edited.

## Differences found by the build (sections 0 to 6)

1. **Where the code and the tests live.** The tests of `packages/fiscal-client` are under `src/tests/` (the package tsconfig, which this lane does not own, covers `src` only, and the root lint needs a tsconfig for every file). The SQLite journal tests, the 50-run kill test and the conformance block run from `src/tests/journal/` and `src/tests/crash/`, importing the support of `packages/store-sqlite/tests/support` by relative path, because the lane owns no path under `packages/store-sqlite/tests/`.
2. **Migration form.** `fiscal/700-fiscal-journal.ts` (a module exporting `{ id, sql }`), not a `.sql` file. The table also holds `CHECK ((response IS NULL) = (responded_at IS NULL))`, `fiscal_journal_by_sale` is on `(sale_id, requested_at)`, and the request trigger aborts with `FISCAL_JOURNAL_REQUEST_IMMUTABLE`.
3. **Integration lines outside the lane.** With the journal no longer a stub, six files that other lanes own must change, and one more test is added (list in tasks 3.4; ready patch `reports/3.4-integration.patch`, drop-in test `reports/wipe-fiscal-journal.test.ts`). The sixth, found when the patch was run: `tests/conformance/conformance-pattern.test.ts` pins the list of implemented blocks. The one that is a real defect, not a test count, is `src/adapter/wipe.ts`: it drops and restores the triggers of the append-only tables by name (`event_log`, `till_movement`, `tender`), so a wipe of a store that holds a journal row fails with `FISCAL_JOURNAL_APPEND_ONLY` until `fiscal_journal` is added to that list.
4. **Recovery wiring (D5).** `recoverJournal` does not import the core. It takes `events: { record(tx, { type, payload, discriminator }) }`, which the app wires to `recordUploadedEventIn` with `deterministicEventId('SIGNING_JOURNAL', discriminator)`, and `sha256Hex` for the payload hash. `SIGN_IN_DOUBT` is written when the wait expires and again, with the same id and the same payload, whenever a pass leaves the entry unresolved (its payload depends only on the stored mark: the age is `inDoubtAt - requestedAt`); a `known_elsewhere` answer writes its own `SIGN_IN_DOUBT` with the `elsewhere` details under the discriminator `SIGN_IN_DOUBT:<key>:ELSEWHERE`. `SIGN_RESOLVED` is written only when `complete` left the entry `ANSWERED`, with `via` `CONSULT` for a `signed` answer and `SIGN_AFTER_NOT_FOUND` for a `not_found` one. The outcomes of a pass are `RESOLVED`, `COMPLETE_PENDING`, `COMPLETE_FAILED`, `UNREACHABLE`, `HASH_DIFFERS`, `KNOWN_ELSEWHERE`.
5. **P10 signs again on the same key.** `requestDocument` of P10 sends the journalled body with `sign` before it consults, so `complete(saleId)` on an entry the instance already signed makes one more `sign` of the same key, which the instance replays (`replayed`, no new number). Recovery itself never signs (its client type has no `sign`); the "one number" guarantee rests on the idempotency of the instance (E7 D5.4), as the risk table already says.
6. **Reconcile window (D6).** The journal port has no range query, so `reconcileWindow` takes `listWindow(windowStart, windowEnd)` from the wiring (for example the sales of the day and `findBySale`). Events: `SIGN_RECONCILE_DIFFERENCE` for `payload_mismatch` and `number_mismatch`, `SIGN_INSTANCE_ONLY` for each `instanceOnly` document. An empty window still sends one request with `complete` true.
7. **Stopped instance after the tender.** A refused connection is `TRANSPORT_ERROR` (D2), so P10 returns `IN_DOUBT_UNRESOLVED` with that reason after the bounded query fails, not `RETRYABLE NO_INSTANCE` (spec of `fiscal-readiness-and-level` corrected).
8. **Version header.** The port drops response headers, so the client reads `X-Fiscal-Port-Version` of a 2xx answer through a thin wrapper of the injected fetch, per call.
9. **The no-key checks.** `check:no-key-deps` of E3 bans 4 names; the test of this change checks the 7 of the specification against `package-lock.json` by its own reachability walk. The heap scan runs in a child process (fresh heap, no marker in its source); it matches `p12` only as a word of its own and allows the catalogue code `CERTIFICATE_ERROR` as a name, and the canary the instance holds is allowed only when its retaining edge is the property `canary` of the signer's hash function.
10. **Not built in sections 0 to 6.** The provider (`supervisor.providers.ts`: cadence timer, `recoverOn401: false`, the `FISCAL_POLICY` value, the null-member rule), the status slot and the signing page are terminal code of the `supervisor` feature, which the user's design rework owns; tasks 2.2, 2.4 and 4.4 stay open. (Corrected 2026-12-23: `FISCAL_POLICY` is declared by P10 in `features/tender/tender.tokens.ts`; see item 11.)
11. **`FISCAL_POLICY` already defaults to production.** The token is declared with `providedIn: 'root'` and the factory `{ requireFiscalGrade: true }`, so the provider of D8 has nothing to provide or override for production; it only must not replace it with `{ requireFiscalGrade: false }`. Development and test wiring provide the false value.
12. **Client members.** P25 added `FiscalClient.consultOnce` (one consult attempt, additive); the member list of D2 is `{ sign, consult, consultOnce, reconcile, probe, readiness }`. The cadence constants (`PROBE_INTERVAL_MS` 10,000, `RECOVERY_INTERVAL_MS` 60,000, `RECOVERY_MAX_PER_PASS` 20, `IN_DOUBT_AFTER_MS` 20,000) are exported by the package and pinned by `src/tests/cadence-constants.test.ts` (lane `par4-c24`); the timers that use them belong to the provider.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P24-1 | Timeouts | 5,000 / 3,000 / 2,000 / 3,000 ms | Configuration of the acceptance run |
| OQ-P24-2 | Probe interval and freshness | 10 s and 30 s | Constants |
| OQ-P24-3 | Consult schedule | 3 attempts, 1 s apart | Constants |
| OQ-P24-4 | Recovery cadence | Start, then every 60 s, 20 per pass | Constants |
| OQ-P24-5 | In-doubt mark | Resolved by A-6: explicit `IN_DOUBT`, set by `markInDoubt` at the expiry of the bounded wait (20 s) | None |
| OQ-P24-6 | Reconcile trigger | On demand and after a till close | Daily automatic in P23 |
| OQ-P24-7 | `inDoubtAfterMs` (expiry of the bounded wait) | 20,000 | Derived from the timeouts |
