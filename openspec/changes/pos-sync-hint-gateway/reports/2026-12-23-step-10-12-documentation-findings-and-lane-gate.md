# Steps 10 to 12 Report - No UI, Documentation, Findings and Lane Gate

- Date: 2026-12-23
- Change: pos-sync-hint-gateway (P16)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`, HEAD `6ce2823`)

## 10.1 Playwright: N/A

This change has no UI or screen. Playwright runs in wave 6 only.

## 11.1 and 11.2 Documentation

Commit `522f091` (`docs(gateway): write the README and the service rules, pin the store filter of the open connections`): `services/gateway/README.md` (protocol D1, registry, poller and lease, sealed token, frame checks, the variables table, local run, what is UNCONFIRMED) replaced the skeleton stub, and `services/gateway/CLAUDE.md` is new (no token in logs, tenant only from the token or the registry, definer functions return identifiers only, nothing buffered, the sealed token lives until `exp`, frozen inputs, database tests). It followed the shape of `services/sync/CLAUDE.md`.

## 11.3 Results to record

- **Spike on the subprotocol form (OQ-P16-3)**: confirmed locally only. Against the built dev server a `ws` client sending `Sec-WebSocket-Protocol: k9.v1, bearer.<token>` was accepted, the answer carried `Sec-WebSocket-Protocol: k9.v1` and not the token, and the registry row existed (step 9, case C). NOT confirmed: API Gateway WebSocket behaviour with the same list (whether it passes the `bearer.<token>` entry to `$connect` and accepts `k9.v1` as the answer). That needs a spike on AWS (no AWS call was allowed). Until then the README says a terminal without a branch server falls back to the HTTP heartbeat and polling.
- **The 12 golden tokens of E1**: `connect.test.ts` `accepts golden tokens 1 and 2 and refuses 3 to 12` passes; the real run added five refusal cases (no token, query string only, expired, user token, 4,097 characters), all `401` with an empty body, and the origin case `403`.
- **Timing of a store with 6 connections**: `ticker.test.ts` sends the hint to 6 connections in one tick with at most 10 sends in flight (25 connections: still at most 10 at once). The real run measured 484 ms from the head change to the hint on the client (one tick of 1 s granularity of the local poller, two connections). The spec's end-to-end bound is 2,000 ms.
- **Dependencies added** (in `services/gateway/package.json`, already present at the base of this session): `pg`, `ws`, `@aws-sdk/client-apigatewaymanagementapi`, `jose`, `zod`, and as dev dependencies `@types/ws`, `@types/pg`, `@types/aws-lambda`, `serverless`. This session added none and did not touch `package-lock.json`.
- **Variables the orchestrator must provision** (README table): `FEED_SERVICE_KEY` (the same value as in the master's stage; SSM), `GATEWAY_TOKEN_SEAL_KEY` (32 random bytes, base64; rotation is a deploy of a new key, rows expire within the token lifetime), `GATEWAY_ALLOWED_ORIGINS`, `GATEWAY_MANAGEMENT_ENDPOINT`, `MASTER_FEED_URL`, `K9_INGEST_URL`, `K2_JWKS_URL`, `K2_ISSUER` and the database parameters of `pos_gateway`.

## 11.4 Differences with `design.md`

Four, recorded in `design.md` ("Differences found by the build", B-1 to B-4) before any change, as `CLAUDE.md` section 7 requires:

| # | Difference | Status |
|---|---|---|
| B-1 | store cap: the spec says 503, the built registry evicts the oldest connection of the store | DECIDED 2026-12-23: option A, the spec follows the built behaviour (`design.md` B-1, `specs/gateway-connections/spec.md`). No code or spec text was changed |
| B-2 | the first connection of a store receives the hint twice | recorded, harmless |
| B-3 | the store filter of `openConnections` was pinned by no test | test added |
| B-4 | README stub and no `CLAUDE.md` | both written |

None touches a frozen contract (`vendor/k2`, `vendor/k9`, `contracts/**` untouched). The confirmation that the edits touch no frozen contract is the orchestrator's, so task 11.4 stays unticked, as 11.4 did in P12.

## 11.5 Inputs needed but not in a frozen input (D7)

| # | Input | What was done |
|---|---|---|
| F-1 | sub-minute head reads on Lambda | the 62 s loop with a 5 s lease (D4); tested with a fake clock and a real database lease, not measured on AWS |
| F-2 | a browser cannot set `Authorization` | the subprotocol form, proven locally; UNCONFIRMED on API Gateway (see 11.3) |
| F-3 | forced RLS hides rows from the poller and from `$default` | three platform-scoped `SECURITY DEFINER` functions returning identifiers only, tested for privileges, search path and shadowing |
| F-4 | the master head route needs `x-service-key` | `FEED_SERVICE_KEY` from the stage parameter; the value must be provisioned in both stages |
| F-5 | the ingest accepts device tokens only | the sealed token (AES-256-GCM bound to tenant and connection id), live until `exp` |
| F-6 | the K9 README leaves the protocol open | D1 chooses it; the K9 owner may record it (a documentation edit in TENANT_ADMIN, not done here) |
| F-7 | `vendor/**` import from a service | one re-export file, `src/k9.ts`, with a test that it resolves to the vendored functions |
| F-8 | `cloud-kit` is built by P12 | lane order; used as is |

## 12.1 Lane gate: ownership

`node scripts/check-lane-ownership.mjs L5 --base adac914` printed `27 paths checked, 0 outside` (exit 0). No `vendor/**`, no lockfile, no secret, certificate, key or token file in the diff; the throwaway scripts, logs and tokens of the real run live in the scratchpad, outside the repository.

## 12.2 `verify:fast`

Not green, for the reasons of the step 8 report (known red of the base plus one load-dependent timing test of `pos-core`). Stays unticked.
