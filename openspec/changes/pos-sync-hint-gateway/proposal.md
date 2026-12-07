# POS sync hint gateway (P16): WebSocket gateway, hint source, K9 forwarding

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P16 of `architecture.md`. Roadmap increment 2.10, cloud half (hint channel and heartbeat over the outbound connection). S-2 group B. OQ-22 default: the gateway belongs to POS. OQ-K3 (socket protocol) is answered here.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.10.
- **Wave**: 2, lane L5, last change of the lane (order P12, P05, P13, P16).
- **Depends on**: E1 contract (device token claims), `vendor/k9` (K9 copy), and by lane order P12 (`packages/cloud-kit`: router, `withTenant`, device token verifier). `architecture.md` lists only E1 and vendor K9; see finding F-8.
- **Depended on by**: P17 (the branch server connects to this gateway), P18 (terminal without a server connects too), P21, P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-fleet-status-contract` as built in `../CC_SUIT_TENANT_ADMIN/contracts/k9/` and, copied by the orchestrator, `vendor/k9/` of POS: schemas `heartbeat`, `hint`, `heartbeat-ack`, `heartbeat-rejected`; `README.md` (transport section: outbound connection only, the cloud never opens a connection to a node, HTTP fallback `POST /k9/v1/heartbeats`, no hint over HTTP, latest-only relay rule); `src/fleet-contract/{hint,limits,types,version}.ts` (`buildHint`, `checkHintSize`, `DEFAULT_WIRE_LIMITS`: heartbeat 2,048 bytes, hint 512 bytes, minimum interval 1,000 ms, `negotiateSchemaVersion`); `consumer/hint-gateway.expect.json`; `test-support/k9/{gateway,receiver}.ts` as reference behaviour.
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D5 (token claims), D7 (revocation bound), D10 (K9 ingestion accepts device access tokens only, a socket connection that outlives the token gets `UNAUTHENTICATED` and the node reconnects), fixtures `vendor/k2/` (the POS copy of ADMIN `contracts/k2` made by the orchestrator at the end of wave 0, S-1 amendment A-20; this change never creates it).
  - `openspec/changes/pos-terminal-scaffold` (E3): `services/gateway` stub, `db/changelog/core/` range 0001 to 0099, `pos_gateway` and `pos_gateway_app`, port `GATEWAY_PORT` 3301, isolation harness, `vendor/k2/` (A-20).
  - `openspec/changes/pos-sync-ingest-service` (P12): `@cc-suit/cloud-kit` (`withTenant`, `verifyDeviceToken`, `createJwksKeySet`, `createApiHandler`, config loader, `signTestToken`).
  - Provider code on `main`, read only: `../CC_SUIT_MAESTRA/src/http/feed/routes.ts` (route `GET /feed/v1/tenants/{tenantId}/stores/{storeId}/head` guarded by `x-service-key`, answer `{latestSeq, committedAt}`), `../CC_SUIT_MAESTRA/contracts/k4/fixtures/head.json`, `../CC_SUIT_TENANT_ADMIN/src/fleet/ingest-handlers.ts` and `serverless.yml` routes `/k9/v1/heartbeats` and `/k9/v1/heartbeats:batch`.
- **Owned paths** (lane L5, `parallel-plan.md` section 6): `services/gateway/**`.

## Why

A price saved in the master must reach every online terminal within 20 seconds (PP-1). Polling alone cannot meet that with a cheap interval, and a store has no inbound port, so the cloud needs a place where nodes keep an outbound connection and receive a hint that carries only a sequence number. The same connection carries node heartbeats up. Nothing like it exists in the repository: the K9 reference gateway is an in-memory test class that is never shipped.

## What Changes

- **WebSocket gateway** on API Gateway WebSocket with Lambda routes (`$connect`, `$disconnect`, `$default`), connection registry in PostgreSQL (`pos_gateway`), device token authentication at connect (header or subprotocol), token-bound connection lifetime.
- **Hint source and push**: a leader-elected poller that asks the master for the head of each store that has an open connection every second, builds the K9 hint with the vendored `buildHint`, and sends it to every open connection of the store; the current hint is also sent on connect.
- **Heartbeat forwarding**: a heartbeat frame is checked for size and rate, forwarded over HTTP to the TENANT_ADMIN K9 ingest with the node's own token, and the ack or rejection frame is returned on the socket. Nothing is buffered.
- **Packaging**: `services/gateway/serverless.yml` (frameworkVersion 3, nodejs22.x), per-stage params, local dev server on 3301 (with `ws`), tests, three tables and three platform-scoped SQL functions.

No change in the master, in K9 or in TENANT_ADMIN. No real AWS deployment, no node client (P17 and P18).

## Capabilities

### New Capabilities

- `gateway-connections`: connect, authenticate, registry, limits, expiry, disconnect, origin rule.
- `hint-source-and-push`: poller and lease, head polling, hint building and push, monotonic rule.
- `heartbeat-forwarding`: frame checks, forward to the ingest, answers, no buffering.
- `gateway-database-and-packaging`: tables, definer functions, token sealing, serverless config, local server.

### Modified Capabilities

None.

## Impact

- `services/gateway/package.json` gains dependencies `pg`, `ws` (local server only) and `@aws-sdk/client-apigatewaymanagementapi` (adapter, used with a stub in tests); the lockfile is the orchestrator's.
- The gateway holds one secret that grants read of every tenant's feed head (`FEED_SERVICE_KEY` of the master) and one key that seals tokens at rest; both come from SSM or the environment, never from source.
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P16-1 sub-minute poller on Lambda; OQ-P16-2 token on the socket; OQ-P16-3 browser authentication by subprotocol; OQ-P16-4 hint cost per store; OQ-P16-5 connection limits. Findings F-1 to F-8: the minute floor of schedules, header limits of browser sockets, cross-tenant reads under RLS, the master service key, the stored token, the K9 README gap, vendor import path, the dependency on P12. The former F-9 (K2 fixture copy) is resolved by S-1 amendment A-20.
