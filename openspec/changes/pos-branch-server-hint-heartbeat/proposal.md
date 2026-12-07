# POS branch server hint and heartbeat (P17): outbound socket, LAN hint, K9 relay with the latest-only rule, 20 second budget

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P17 of `architecture.md`. Roadmap increment 2.10, store half. S-2 group B. Requirement PP-1 (20 seconds, doc 3 section 6.12).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.10.
- **Wave**: 3, lane L10, second change of the lane (order P15, P17).
- **Depends on**: P15 `pos-branch-server-sync-relay` (the service, LAN authentication, K4 puller, relay state, runtime registry) and P16 `pos-sync-hint-gateway` (the cloud end of the socket).
- **Depended on by**: P18 (terminal client of the LAN hint and heartbeat routes, same wave in another lane), P21, P23.
- **Frozen inputs** (consumed, never edited here):
  - `../CC_SUIT_TENANT_ADMIN/contracts/k9/` and its POS copy `vendor/k9/` (schemas `heartbeat`, `hint`, `heartbeat-ack`, `heartbeat-rejected`; README transport and relay rules: latest-only after an outage, a relay forwards a terminal heartbeat as received with the terminal's credential, a node never reports itself offline, no hint over HTTP; `src/fleet-contract/{hint,limits,version,types}.ts`; `liveness-vectors.json` is not used here; `test-support/k9/{relay,receiver}.ts` as reference behaviour; `consumer/fleet-read-model.expect.json`).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D5 (token), D7 (revocation bound), D10 (batch entries carry the terminal's access token, an entry past `exp` is refused `UNAUTHENTICATED`, "the relay must not hold a heartbeat longer than the token lifetime and should drop it instead of retrying", OQ-E1-5), D13 (LAN authentication, used through P15).
  - `openspec/changes/pos-sync-hint-gateway` (P16): design D1 (protocol: `/k9/v1/socket`, subprotocol `k9.v1`, header token, make-before-break, 2 connections per node), D4 (hint rule), D5 (heartbeat frames).
  - `openspec/changes/pos-branch-server-sync-relay` (P15): design D2 (runtime registry), D3 (LAN authentication chain, `CallerContext`), D6 (token manager), D8 (`queueStats`, `relayState`), D9 (`k4_state`, `pullNow`).
  - `openspec/changes/pos-sync-upload-contract` (E5) amendment A-13, design D16: `propagationBudget(input)`, `maxTerminalPollSeconds(input)` and `PROPAGATION_TARGET_SECONDS` (20) exported by `@cc-suit/sync-core` (`packages/sync-core/src/contract/propagation-budget.ts`), vectors in `contracts/sync-v1/propagation-budget.vectors.json`. P18 imports the same export (this change is built in wave 3 by lane L10, P18 in lane L9; both consume the E5 export, neither copies it).
  - `docs/pos-platform/02-technical-architecture.md` section 6.12 (budget table, poll fallback rule, numbers).
  - Provider code on `main`, read only: `../CC_SUIT_TENANT_ADMIN/src/fleet/{wire,propagation,policy}.ts` (how the dashboard computes lag from `feedCursor.appliedAt` and `clockOffsetMs`, `PROPAGATION_TARGET_SECONDS`), `../CC_SUIT_TENANT_ADMIN/serverless.yml` K9 routes.
- **Owned paths** (lane L10, `parallel-plan.md` section 6): `services/branch-server/**` (this change writes `src/extensions/{cloud-socket,hint,heartbeat,propagation}/**`, edits `src/extensions/index.ts`, `src/runtime.ts`, `src/config.ts`, `src/main.ts`, tests and docs). `src/server.ts` stays as E3.

## Why

Doc 3 section 6.4 and 6.12 make the branch server the hub of the 20 second price target: it is the only node in the store with an outbound connection to the cloud, it learns of a master change through a hint, pulls the delta, and tells its terminals over the LAN. It also relays the heartbeats of its terminals so the fleet dashboard can show a store. Without it a terminal in a store with a branch server has no hint and no heartbeat path.

## What Changes

- **Outbound cloud socket**: a `ws` client to the gateway of P16 with the branch token in the header, reconnect with jitter, rotation before the token expires, liveness check, HTTP fallback for the branch's own heartbeat. The process opens no new listener.
- **Hint to the LAN**: a hint from the cloud makes the branch pull at once; whenever the branch cursor advances the branch releases a K9 hint to every waiting terminal through a long-poll route (`GET /k9/v1/hint`).
- **Heartbeat relay**: the branch's own heartbeat, a LAN route `POST /k9/v1/heartbeats` for terminals, a latest-only batch relay to the K9 ingest, an ack with a clock estimate and a cloud-link header.
- **Propagation budget**: the poll rule of doc 3 section 6.12 as a startup check that calls the shared `propagationBudget` of `@cc-suit/sync-core` (no own function), step timings recorded per hint, and an in-process acceptance test of the branch's share of the 20 seconds.

No gateway code (P16), no terminal code (P18), no dashboard change, no new inbound listener, no data pushed by the hint.

## Capabilities

### New Capabilities

- `branch-cloud-socket`: the outbound connection, reconnect, rotation, liveness, no inbound.
- `branch-hint-to-lan`: hint handling, pull trigger, LAN long poll, release rules.
- `branch-heartbeat-relay`: own heartbeat, LAN heartbeat route, latest-only relay, ack basis.
- `branch-propagation-budget`: poll budget rule and check, recorder, in-process acceptance.

### Modified Capabilities

None.

## Impact

- `services/branch-server/package.json` gains `ws` (client). No new database table. New configuration variables listed in `design.md` D8.
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P17-1 poll interval while the socket is up; OQ-P17-2 signing level reported by the branch; OQ-P17-3 LAN hint by long poll instead of a LAN socket; OQ-P17-4 clock estimate on the terminal ack; OQ-P17-5 shared timing constants with P18 (resolved by A-13). Findings F-1 to F-4: LAN socket and browser headers, the LAN contract shared with P18 in the same wave, the branch state S1, the K9 heartbeat ack precision. The former F-5 (duplicated budget code) is resolved by S-1 amendment A-13.
