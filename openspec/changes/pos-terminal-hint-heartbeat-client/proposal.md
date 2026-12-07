# POS terminal hint and heartbeat client (P18): hint reaction, heartbeat, derived poll interval, own socket without a server

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P18 of `architecture.md`. Roadmap increment 2.10, terminal half. S-2 group B (listed in the group B range P12 to P18 of `parallel-plan.md` section 2; its lane is L9, shared with groups A changes P14 and P06).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.10.
- **Wave**: 3, lane L9, second change of the lane (order P14, P18, P06).
- **Depends on**: P03 `pos-sync-replica-client` (a pull trigger and the applied cursor, as ports), P14 `pos-terminal-sync-up` (queue figures, as a port; P14 is merged before this change in lane L9, its spec is written in parallel and this change depends on its names only through the ports declared in design D1), P04 `pos-terminal-enrolment-and-identity` (`DeviceAuth`, `createLanFetch`, amendment A-2), vendor K9. For the server side of the LAN routes it relies on the contract written in P17 (design D1), built in parallel in lane L10 (design D1a).
- **Depended on by**: P21 (real terminal in the fleet dashboard e2e), P23.
- **Frozen inputs** (consumed, never edited here):
  - `../CC_SUIT_TENANT_ADMIN/contracts/k9/` and its POS copy `vendor/k9/`: schemas `heartbeat`, `hint`, `heartbeat-ack`, `heartbeat-rejected`; examples; `consumer/fleet-read-model.expect.json`; README (a heartbeat is never buffered, a node never reports itself offline, no hint over HTTP, a node without a socket polls with an interval derived from the 20 second target); `src/fleet-contract/{hint,limits,version,types}.ts`.
  - `openspec/changes/pos-terminal-store-contract` (E4): `DeviceCredentialRecord` (`terminalId`, `storeId`, `tenantId`, `generation`, `lanServerPin`), `UploadQueueRepository.counts()`, `list(state, {limit, ackLevel})` (ordered by `enqueuedAt` ascending, amendment A-7), `oldestPendingAt()`, `ReplicaCursorState` with `appliedSeq` (amendment A-3), `EventLogRepository.append`, ports `ClockPort`, `SecureRandomPort` and `HttpPort` of `@cc-suit/device-ports` (A-8), `STATUS_SLOT` token and `core/providers.ts` merge rule from E3.
  - `openspec/changes/pos-sync-upload-contract` (E5): design D10 (retry classes and backoff constants, reused for the connection backoff), D6 (the terminal behaviour on 426 is a hold).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D5 (token), D10 (a token past `exp` makes a heartbeat `UNAUTHENTICATED`), D13 (LAN proof and registered key, items 2 and 6; built and registered only by P04, never here).
  - `openspec/changes/pos-sync-hint-gateway` (P16): design D1 (cloud socket protocol: path `/k9/v1/socket`, subprotocol `k9.v1`, the token in `bearer.<token>` for clients that cannot set headers), D5 (heartbeat frames).
  - `openspec/changes/pos-terminal-enrolment-and-identity` (P04): `createLanFetch({ deviceAuth, baseFetch })` and the `DeviceAuth` members `cloudHeaders`, `lanHeaders`, `recoverLanAuth` exported from `@cc-suit/pos-core` identity (amendments A-1, A-2). P04 is the single owner of the compact JWS proof, the body hash `bh` and the key registration; this change builds none of them.
  - `openspec/changes/pos-sync-upload-contract` (E5) amendment A-13, design D16: `propagationBudget`, `maxTerminalPollSeconds` and `PROPAGATION_TARGET_SECONDS` exported by `@cc-suit/sync-core`, vectors in `contracts/sync-v1/propagation-budget.vectors.json`; this change imports them and runs the same vector file.
  - `openspec/changes/pos-branch-server-hint-heartbeat` (P17): design D1 (LAN hint long poll and LAN heartbeat route, headers `X-Branch-Cloud-Link` and `X-K9-Clock-Basis`), whose table is copied verbatim into design D1a here (accepted risk, guard: the P23 parity test). P17 is built in wave 3 by lane L10 while this change is in lane L9; both import the same E5 budget export.
  - `docs/pos-platform/01-functional-architecture.md` section 9.1 (states S0 to S5 and who reports them); `docs/pos-platform/02-technical-architecture.md` sections 6.9, 6.12.
- **Owned paths** (lane L9, `parallel-plan.md` section 6): `packages/sync-core/src/hint/**`, `apps/terminal/src/app/features/fleet-heartbeat/**`, i18n keys `fleet.*` in `apps/terminal/src/assets/i18n/{es-CL,en}.json`. `packages/sync-core/src/client/**` belongs to P14 and is not edited here.

## Why

A terminal must learn of a master change within the budget (hint, then pull), must tell the fleet dashboard that it is alive and what it has applied (heartbeat, with the cursor time that the 20 second measurement needs), and must keep working when the hint path fails (derived poll interval). A store with no branch server has no relay, so the terminal opens its own connection. None of this exists in the terminal skeleton.

## What Changes

- **Core client in `packages/sync-core/src/hint/`** (browser-safe, no Node import, no Ajv): hint parsing, the LAN long-poll loop, the cloud socket loop for a store without a server, single-flight pull trigger, the poll scheduler with the budget rule (the shared `propagationBudget` of `@cc-suit/sync-core`), the heartbeat builder and sender, connectivity state derivation, the event-log entry `CONNECTIVITY_CHANGED` on every state change (read by P19), clock offset.
- **Terminal feature `fleet-heartbeat`**: Angular providers that start the client at app start, a browser `WebSocket` adapter, a fetch adapter, and a status-bar chip in the `STATUS_SLOT` showing S0 to S5 and "update required", with es-CL and en text.
- **Tests**: unit tests against fakes and the vendored K9 fixtures, a conformance check of every outgoing frame against the vendored schemas (in tests, with Ajv), the shared budget vector file (5 `propagationBudget` rows), and a Playwright spec written for wave 6.

No server code (P16, P17), no queue code (P14), no feed apply code (P03), no dashboard change.

## Capabilities

### New Capabilities

- `terminal-hint-reaction`: LAN long poll, own socket, hint validation, pull trigger, backoff, 401 handling.
- `terminal-heartbeat`: content, schedule, state derivation, clock offset, routes, outage state.
- `terminal-poll-fallback`: the budget rule, derived interval, configuration check.
- `terminal-connectivity-status-ui`: the chip, accessibility, text, providers.

### Modified Capabilities

None.

## Impact

- No dependency is added. The browser bundle contains no Ajv and no `node:*` import (a bundle test checks both).
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P18-1 direct socket authentication by subprotocol; OQ-P18-2 browser CORS for the HTTP heartbeat; OQ-P18-3 state reported after an outage; OQ-P18-4 oldest age of acknowledged-at-branch entries; OQ-P18-5 poll defaults. Findings F-4, F-6 and F-7: CORS of the K9 ingest, Ajv and CSP, who owns the poll timer. The former F-3 (the missing LAN base URL and gateway URLs) is resolved by amendment A-27: `branchServerBaseUrl` and `gatewayUrl` of the P04 `TerminalConfig`. The former F-1 (no owner of the LAN proof builder and key registration call), F-2 (no numeric seq in `ReplicaCursorState`) and F-5 (duplicated budget code) are resolved by S-1 amendments A-2 (with A-1), A-3 and A-13. The LAN hint and heartbeat table shared with P17 is copied in design D1a (accepted risk of P17 F-2, guard: the P23 parity test).
