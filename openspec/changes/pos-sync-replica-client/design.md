# Design: POS replica client (P03)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L2, wave 1. Sources: `architecture.md` (D-3 K4 consumer notes, R-4, gate rows), `docs/pos-platform/02-technical-architecture.md` sections 6.4 and 6.9, `docs/pos-platform/04-roadmap.md` section 6 (criteria 10 and 11), `../CC_SUIT_MAESTRA/contracts/k4/README.md` (rules for a client), `../CC_SUIT_MAESTRA/tests/support/mock-terminal-client.ts` (the executable rule), `../CC_SUIT_MAESTRA/docs/terminal-feed.md` (routes), and E4 design D3.

## Context

K4 gives three routes with the device access token: `GET /v1/stores/{storeId}/snapshot?pageToken=`, `GET /v1/stores/{storeId}/changes?cursor=`, `GET /v1/stores/{storeId}/feed/head`. Pages carry `contentHash` (SHA-256 of the canonical page body without the hash). The client applies a page in one local transaction, only for rows whose `rowVersion` is higher than the held one, retries a page whose hash fails up to a bound, and stops without changing state when the bound is reached. A cursor older than the retained window gets `mode: "SNAPSHOT"` with `reason` `CURSOR_TOO_OLD` (or `CURSOR_AHEAD`) and the first snapshot page inside. A client below the served schema range gets 426 `UPGRADE_REQUIRED` with `details.servedVersions`. The branch server relays K4-shaped pages (E-plan D-5), so this logic must run unchanged in P15.

## Goals / Non-goals

**Goals**
- The real client is equal to the mock on every scripted history (differential test) and also survives a kill at every write.
- The replica never becomes empty because of a reset, a failed page or a 426.
- The cashier sees the age of the data and whether the terminal is too old; the tenant policy can block selling.

**Non-goals**
- Hint handling, poll interval, backoff and heartbeat sending (P18), assembling the client in the app (P07), the branch server relay (P15), measuring the 20 s propagation (P23), any write to the master.

## Decisions

### D1. Package shape (`packages/replica-client`)

Pure TypeScript, browser-safe (`tsconfig.browser.json`, `types: []`), no timers, no `Date.now`, no `fetch` import (all injected).

```ts
interface FeedResponse { status: number; headers: Readonly<Record<string, string>>; body: unknown }
interface FeedTransport {
  snapshot(pageToken: string | undefined): Promise<FeedResponse>;
  changes(cursor: string | undefined): Promise<FeedResponse>;
  head(): Promise<FeedResponse>;
}
createReplicaClient(deps: {
  store: LocalStore; transport: FeedTransport; sha256: Sha256Hex; clock: ClockPort;
  storeId: string;                          // from the device credential, never from a page
  supportedSchemaVersions: { min: number; max: number };      // { min: 1, max: 1 } today
  policy: ReplicaPolicy;                    // D6
  onApplied?: (event: AppliedEvent) => void;
}): ReplicaClient
interface ReplicaClient {
  syncOnce(): Promise<SyncResult>;          // one full catch-up: pages until hasMore is false
  requestSync(): Promise<SyncResult>;       // coalesced, D4
  checkHead(): Promise<HeadResult>;         // one GET of the head, never writes
  status(): Promise<ReplicaStatus>;         // from the store and the in-memory last attempt
  report(): Promise<{ cursor: number; schemaVersion: number; reportedAt: IsoTimestamp }>;  // fields of the K4 heartbeat (K4 D11), used by P18
}
```

`createHttpFeedTransport({ baseUrl, storeId, fetch, authorize, maxSchemaVersion, timeoutMs, maxBodyBytes })` with `fetch: FetchLike`, declared here as `type FetchLike = HttpPort['fetch']` (type-only import from `@cc-suit/device-ports`, amendment A-8; no 3-line duplicate remains, and the global `fetch` and the `HttpPort` fake are both assignable): three GETs, each with `Accept: application/json`, `X-Feed-Max-Schema-Version: <maxSchemaVersion>` and the headers returned by `authorize({ method, pathAndQuery, bodyBytes: empty })`. The hook type is declared here as `type Authorize = (request: { method: string; pathAndQuery: string; bodyBytes: Uint8Array }) => Promise<Record<string, string>>`; it is satisfied by `DeviceAuth.authorizer('CLOUD' | 'LAN')` of P04 (bearer token on the cloud, bearer plus device proof on the LAN, E1 D13) and the LAN base fetch can be `createLanFetch` of P04. P03 builds **no** LAN proof, hashes no body for `bh` and calls no key registration (amendment A-2); on a LAN 401 the assembly (P07) calls `recoverLanAuth()` of P04 and `syncOnce` again. It aborts after `timeoutMs` (default 10,000) and refuses a body larger than `maxBodyBytes` (default 16,777,216) with a `TRANSPORT_ERROR` result, both placeholders (OQ-P03-5). A thrown `fetch` becomes `{ status: 0 }`. The transport never logs a header or a body.
Paths are built from `storeId` by encoding it as a path segment; the page token and the cursor are query values encoded with `encodeURIComponent`. A `storeId` that is not a UUID text is refused at construction.

### D2. `syncOnce` algorithm and outcomes

1. Read `cursorState = replica.getCursorState()`.
2. If `cursorState` is null: request `snapshot(undefined)` (first install). If `mode` is `SNAPSHOT` with a `snapshot.nextPageToken`: request `snapshot(token)` (resume after a kill). Otherwise request `changes(cursor)`.
3. Verify the response: status 200 and a JSON object; recompute `contentHash` as `sha256Hex(canonicalJson(body without contentHash))` and compare. On a mismatch, discard the page and request the same URL again, up to 3 times (4 requests), counting each in `rejectedPages`; then stop with outcome `HASH_FAILED` and no state change.
4. Check the page: `storeId` equal to the client's (`STORE_MISMATCH`, nothing applied, nothing written), `schemaVersion` inside `supportedSchemaVersions` (else `UPDATE_REQUIRED`, nothing applied), every entry valid (`entityType` and `entityId` strings, `rowVersion` integer at least 1, `data` an object; else `INVALID_PAGE`, nothing applied).
5. Apply in **one** `store.transaction`: for each entry `putIfNewer({entityType, entityId, rowVersion, data, retired})` with `retired` true for `operation: "RETIRE"` or `data.status === "RETIRED"`; then `setCursorState`, whose state carries `appliedSeq` (D3). A delta page of 500 entries is 501 writes (500 records and the cursor state). Any error rolls back the page.
6. Delta page: new cursor is `nextCursor`; `mode` `DELTA`; `appliedAt` is `clock.nowIso()`; `appliedSeq` per D3. Snapshot page: while `hasMore` is true the state is `mode: SNAPSHOT`, `snapshot: { label, nextPageToken }`, cursor the page's `cursor` (the cursor at the label), and `appliedSeq` keeps the previously held value (0 on a first install, so the terminal still reads as never synced, D6); on the page with `hasMore` false the state becomes `mode: DELTA`, `snapshot: null`, and `appliedSeq = label`.
7. Snapshot reply (`mode: "SNAPSHOT"` with `reason`): verify the outer hash, verify the hash of the inner `snapshot` page, apply it as a snapshot page (step 6). It does not clear the replica (D5).
8. Repeat while `hasMore` is true. When a delta page has no entries and `hasMore` is false, the client still writes the cursor state with the new `appliedAt`, because a verified empty answer is the proof that the data is current (D6). It then returns `UP_TO_DATE`.
9. Resume failure: if a resumed snapshot token is refused with a 4xx other than 401, 403 and 426, the client restarts the snapshot once from the first page (state kept), then returns `TRANSPORT_ERROR` if that fails too.

`SyncResult.outcome`, closed set of 10: `UP_TO_DATE`, `APPLIED`, `RESET_APPLIED` (a snapshot reply was applied), `UPDATE_REQUIRED` (426, or a page version outside the window), `HASH_FAILED`, `STORE_MISMATCH`, `INVALID_PAGE`, `AUTH_REQUIRED` (401 or 403; the caller refreshes the token and calls again), `TRANSIENT` (status 0, 408, 425, 429, 500, 502, 503, 504, with `retryAfterSeconds` from the header when present), `TRANSPORT_ERROR` (other statuses and an unreadable body). `SyncResult` also carries `pages`, `records` (applied, not stale), `stale` (entries refused by the version rule), `rejectedPages`, `appliedSeq`. The result never contains a record body or a token.
On `UPDATE_REQUIRED` and every failure outcome the replica and the cursor are unchanged, selling continues with the held data (R-4: out-of-window nodes keep selling and show "update required").

### D3. The applied sequence

Resolved by S-1 amendment A-3: E4 `ReplicaCursorState` has `appliedSeq: number` (integer >= 0, the greatest K4 feed sequence applied) and `setCursorState` requires it. The client writes it in the same `setCursorState` call as the page, so there is no reserved replica record, no `REPLICA_META:applied-seq`, no extra write and no write counter. A fresh store has `getCursorState() === null`; a reader that needs a number uses 0. `masterVersion()` of P01 reads `appliedSeq` and prints it as decimal text; `report().cursor` is `appliedSeq`.
Delta pages: `appliedSeq = max(held appliedSeq, max(entries.seq))`, except after `CURSOR_AHEAD`, where the new snapshot's label replaces it (it can be lower than the held value: the cursor state is overwritten, which `putIfNewer` of a record would not allow, so the rule needs no workaround). Snapshot mid pages keep the held `appliedSeq` (0 on a first install); the final snapshot page sets `appliedSeq = label`. A K4 entry whose `entityType` starts with `REPLICA_` is no longer special: the reservation existed only for the reserved records, and the client now writes none.

### D4. Coalescing

`requestSync()` returns the promise of the run in progress if one exists and records that another run is wanted; when the run ends it starts exactly one more run and resolves with its result. 50 calls during one run cause 1 run in progress plus 1 follow-up, never 50. `syncOnce()` called directly while a run is in progress rejects with `SYNC_IN_PROGRESS` (callers use `requestSync`). Runs are serialised so two transactions never interleave.

### D5. A reset never empties the replica

`CURSOR_TOO_OLD` and `CURSOR_AHEAD` apply the new snapshot over the held rows by the version rule. Rows that exist locally and not in the new snapshot stay (they are tombstones or rows the master retired and aged out; a retired row cannot be sold because P01 refuses retired barcodes). The alternative (clear, then fill) leaves an empty replica if the page fails midway on a store that is offline, which stops selling. `clear()` is called only by re-enrolment (P04), never by this client. OQ-P03-3.

### D6. Freshness

```ts
interface ReplicaPolicy { warnAfterSeconds: number; blockAfterSeconds: number | null }       // defaults 86,400 and null
evaluateFreshness(input: { cursorState: ReplicaCursorState | null; now: IsoTimestamp; policy }): { level: 'FRESH' | 'WARN' | 'BLOCK' | 'NEVER_SYNCED'; ageSeconds: number | null }
```
Age is `now - cursorState.appliedAt`, the time of the last **confirmed** poll (a page applied, or a verified empty delta). `NEVER_SYNCED` when `getCursorState()` is null, or when `mode` is `SNAPSHOT` and `appliedSeq` is 0 (a first snapshot that has not finished; a reset snapshot in progress on a terminal that already synced keeps its earlier `appliedSeq` above 0 and stays sellable). `WARN` when age is at least `warnAfterSeconds`; `BLOCK` when `blockAfterSeconds` is not null and age is at least it. A clock that moved backwards makes age negative: it is reported as 0 and the status carries `clockSkew: true` (doc 3 section 8.5, "a jump backwards raises a flag"; the flag only shows, P07 does not block on it). `canSell` is true for `FRESH` and `WARN`, false for `BLOCK` and `NEVER_SYNCED`. Update required never blocks. The default numbers are labelled placeholders (OQ-P03-2): the master's price horizon default is 7 days (OQ-F12, `parameters.priceHorizonDays` in the snapshot), so a replica older than the horizon is a stronger reason than a calendar day; the tenant policy source is not yet defined in K4 (configuration snapshot), so the numbers come from a local settings object until it is.
`behind` is `head.latestSeq - appliedSeq` (at least 0) after `checkHead()`, else null.

### D7. Status service and slot (`apps/terminal/src/app/features/replica-status`)

`ReplicaStatusService` (injectable, signals): `status`, `level`, `ageSeconds`, `behind`, `canSell`, `updateRequired`, `lastOutcome`, `lastAttemptAt`, with `refresh()` that re-reads `status()` from the client and is also called on `onApplied`. It reads the client through the token `REPLICA_CLIENT` declared in this feature; the provider of the client is supplied by P07 (OQ-P03-4). Without a provider the status is `NEVER_SYNCED` with `canSell` false and no error is thrown.
`ReplicaStatusSlotComponent` is registered on `STATUS_SLOT` (multi). It shows an icon, the text, and the age ("Prices updated 3 min ago"). The age text uses the thresholds: under 60 s "just now", under 3,600 s minutes, under 86,400 s hours, else days (rounded down). Levels have text and an icon as well as a colour (never colour alone), `role="status"` and `aria-live="polite"`, so a change from `FRESH` to `WARN` is announced once. An `updateRequired` flag adds a second line "Update required" that does not hide the age. All strings are keys under `replica.*` in `es-CL.json` and `en.json` (lane L2 owns the top-level key `replica`): `replica.status.fresh`, `.warn`, `.block`, `.neverSynced`, `.updateRequired`, `replica.age.justNow`, `.minutes`, `.hours`, `.days`, `replica.behind` (count). The `uxRules` apply: loading state while the first sync runs (`NEVER_SYNCED` with a run in progress shows "Loading prices"), a visible failure with its outcome code text and a retry button that calls `requestSync()`, the button disabled while a run is in progress.

### D8. Store binding for the app

`replica-status.providers.ts` provides `LOCAL_STORE` with `provideTerminalLocalStore()` exported by `@cc-suit/store-sqlite` (P02): on a native Capacitor platform it opens the SQLite store with the key-store-backed encryption and the production policy; in the browser it keeps the in-memory fake (development and tests, Q7 default) and logs nothing. A test checks both branches with a fake `Capacitor` object. This is the only place that binds the store (OQ-P03-4, see also "Resolved by S-1 amendments and still open").

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| A page applied without its cursor | Replay of the same page forever, or a gap | One transaction per page with a kill test at every write (501 cases) |
| Client differs from the master's rule | Silent price drift | Differential test against the vendored mock on scripted histories |
| Hash computed over different bytes | Every page rejected | The test uses the vendored `contentHashOf` and the fixtures' hashes |
| Reset empties the replica | Terminal cannot sell | D5, test that the count never drops during a reset |
| Wrong store served | Another store's prices | `STORE_MISMATCH` check before any write (criterion 9 support) |
| Clock jump makes the replica look fresh or ancient | Wrong warning | Age uses the stored `appliedAt` and the injected clock; skew flag |
| 426 treated as a failure that blocks | Terminal stops selling | `UPDATE_REQUIRED` keeps selling (R-4) |

## Resolved by S-1 amendments and still open

Resolved by S-1 amendment (register in `factory/jobs/027-phase2-pos-and-signing/s1-review.md`):

1. Resolved by S-1 amendment A-3: the applied sequence is `ReplicaCursorState.appliedSeq` (D3); the reserved record `REPLICA_META:applied-seq` and its write are gone.
2. Resolved by S-1 amendment A-8: `FetchLike` is the alias `HttpPort['fetch']` (D1); the duplicated structural type is gone.
3. Resolved by S-1 amendment A-2: the `authorize` hook is satisfied by `DeviceAuth.authorizer(...)` and `createLanFetch` of P04; this change builds no LAN proof (D1).
4. Resolved by S-1 amendment A-20 (for this change): nothing to vendor beyond the K4 copy already read; no `vendor/k2` file is used here.

Still open:

5. **Who assembles the client in the app.** The client needs the store, the transport, the credential's `storeId` and the authorize hook (P04), and a trigger (P18 later). No change in the list owns the assembly. Default: P07 (`features/checkout/checkout.providers.ts`) provides `REPLICA_CLIENT` and starts a fixed-interval trigger until P18 replaces it; P03 declares the token and owns the status UI. Orchestrator to confirm.
6. **The tenant policy for stale data** (maximum replica age, block yes or no) is not carried by K4 or by E4. Local settings object in this change (D6).

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P03-1 | Where the applied sequence lives | Resolved by A-3: `ReplicaCursorState.appliedSeq` (D3) | None |
| OQ-P03-2 | Stale warning and block thresholds | 86,400 s warn, no block (D6) | Settings values |
| OQ-P03-3 | Reset behaviour | Apply over, never clear (D5) | A clear-then-fill mode behind a flag |
| OQ-P03-4 | Who assembles the client and binds the store | P07 for the client, this change for the store (D8) | Moves to P18 or P23 |
| OQ-P03-5 | Request timeout and body cap | 10,000 ms, 16 MiB | Constants |
