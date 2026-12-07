# Design: POS fleet real-nodes e2e (P21)

Sources: roadmap 2.11 and 2.10; `docs/pos-platform/02-technical-architecture.md` 6.12; `docs/pos-platform/01-functional-architecture.md` 9.1; `../CC_SUIT_TENANT_ADMIN/web/e2e/fleet.spec.ts` and `web/e2e/support/*` (the simulator-based baseline); `../CC_SUIT_TENANT_ADMIN/src/fleet/{status-rule,reasons,propagation-classify,propagation}.ts`; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

The baseline spec drives the dashboard with `K9Driver`, a compiled simulator that posts K9 heartbeats to the backend on port 3200. This change adds a second spec that gets the same K9 traffic from the nodes that will run in the stores: the POS gateway, a branch server and terminal apps. The dashboard, its backend and its API are not changed.

## Goals / Non-goals

Goals: the 2.11 acceptance test with real traffic; the 20 second report measured on real nodes (percentiles recorded, target asserted for the population); a harness that cannot touch anything but loopback, leaves no process or container behind and keeps secrets out of artifacts.
Non-goals: terminal checkout flows (P23 owns the terminal suites), signing, MFL, sales upload (the POS sync service is not started: the branch relay backs off against a closed port, which is expected noise), load, production hosts, replacing or deleting the simulator spec.

## D1. Processes and ports (all bound to `127.0.0.1`, all overridable by `E2E_REAL_*` variables, each checked free before start)

| Process | Source and command | Port | Database |
|---|---|---|---|
| ADMIN issuer (real E1 routes) | `../CC_SUIT_ADMIN`, its documented local start (`npm run db:up`, migrate, `npm run dev` with `HTTP_PORT`) | 3110 | its container, 55432 |
| Master feed (MAESTRA) | `../CC_SUIT_MAESTRA`, `npm run dev` with `HTTP_PORT`, `FEED_SERVICE_KEY` | 3120 | 55433 |
| TENANT_ADMIN backend, real mode | `..` (`npm run dev`) with `HTTP_PORT` 3210 and the real-mode environment of D2 | 3210 | 55434 (same tenants as the baseline) |
| TENANT_ADMIN console | `node e2e/support/serve.mjs` with the real-mode `config.json` | 4210 | n/a |
| K9 and master CORS proxy | `e2e/support/cors-proxy.mjs`, path preserving (no rewrite), adds CORS for the terminal origin | 3230 | n/a |
| POS gateway | `../CC_SUIT_POS`, the `dev` script of `services/gateway` (P16 local server) | 3301 | POS container 55435, `pos_gateway` |
| POS branch server | the built `services/branch-server` with `BRANCH_TLS_MODE=off`, identity file, `LAN_CORS_ORIGINS` | 3303 | `pos_branch` |
| Terminal app | `../CC_SUIT_POS` `npm run terminal:build`, served statically | 4203 | n/a (browser store) |
The baseline `webServer` entries of `web/playwright.config.ts` (fake issuer 3100, backend 3200, console 4200) keep running because the config is shared; the real-mode processes use other ports and are started and stopped by the spec's `beforeAll` and `afterAll`. Docker: four PostgreSQL containers, wave 6 only, nothing else running (`parallel-plan.md` section 1). `BRANCH_TLS_MODE=off` is used because a browser cannot pin a certificate; TLS, pinning and the LAN chain are proved by P15 and P23, not here.

## D2. Real-mode wiring (OQ-P21-2, finding F-2)

The real-mode backend reads `web/e2e/support/harness-env.real.json` (new file in the owned folder): `ADAPTERS` `local`, `ADMIN_ISSUER_URL` the ADMIN URL, `ADMIN_DEVICE_ISSUE_KEY` and `MASTER_FEED_SERVICE_KEY` generated per run, `MASTER_FEED_URL` the master URL, `FLEET_HEAD_TTL_SECONDS` 1, enrolment rate limits as in the baseline file. The baseline `harness-env.json` is not edited. Console users sign in through the existing fake issuer (3100, which the baseline seed already provisions), so the real-mode backend must accept tokens of two issuers: user tokens from the fake issuer and device tokens from ADMIN. Default (decided by a one-sitting spike, task 0.5): the harness writes a merged key set file (the keys of both issuers) and sets the fake issuer's `iss` to the ADMIN value; if the backend accepts only one `iss`, the fallback is real ADMIN users: the harness creates the E2E tenant users in ADMIN through its own seed path and the console signs in against ADMIN. Both outcomes are recorded in the report; the spec scenarios do not depend on which one is used.
Device enrolment is real: the harness creates the store and terminals through the TENANT_ADMIN API (`ApiClient.createEnrolledTerminal` is not used, because it enrols with a fake key; a new helper creates the terminal and returns the PIN), then the terminal app is driven to enrol with that PIN (finding F-3), the branch server identity file is produced by calling the real ADMIN issue route with the key of the harness (the role MFL provisioning will play later), and ADMIN's token exchange is called by the nodes themselves.

## D3. Stores and nodes

| Store (created per run, code) | Nodes | Mode |
|---|---|---|
| `R01` | one branch server (identity file), terminals `T-01` and `T-02` (two browser contexts) | LAN: terminals talk to the branch server at 3303, branch has the gateway socket |
| `R02` | terminal `T-01` (one browser context) | no branch server: own socket to the gateway, K4 and heartbeat fallback through the CORS proxy |
Settings for the run: `offline_after_seconds` 20, `online_after_consecutive` 1 (as the baseline `global-setup.mjs`; K9 requires N at least twice the heartbeat interval of 10 s, so 20 is the minimum). The expected nodes of `R01` are 3 and of `R02` 1.

## D4. Timeline arithmetic (recomputed)

A node heartbeats every 10 s with a jitter of plus or minus 10 percent, so the gap between two heartbeats is at most 11 s, below 20 s: a healthy node never reads offline. A node that stops is derived offline when more than 20 s passed since its last heartbeat; that heartbeat was sent at most 11 s before the stop (and at best at the stop itself), so the node reads offline between 9 s and 20 s after the stop. The console refreshes every 10 s (baseline `config.json`), so the dashboard shows it at most 30 s after the stop. The spec waits up to 60 s (`expect.poll` with 3,000 ms intervals), a margin of 30 s. Recovery: the first heartbeat after a restart marks the node online (`online_after_consecutive` 1): at most 11 s plus 10 s of refresh, waited up to 45 s. A stopped branch server: terminals notice at the next failed LAN call (at most 25 s: a long poll of 25 s is the longest silence, and `lanOk` expires after 30 s), then send directly (state S2); the dashboard sees the branch offline 20 s after its last heartbeat and the terminals' S2: waited up to 90 s.
Propagation: the target is 20 s from the master commit to the terminal's applied time (doc 3 6.12). With the defaults of P17 and P18 (polls 5 s, pull and apply 2 s each, margin 3 s) the worst case without a hint is 17 s, with a hint about 3 s; the spec asserts every measured sample is at most 20,000 ms and records the distribution.

## D5. What the spec asserts and from where

The dashboard text is taken from `web/src/assets/i18n/es-CL.json` as the baseline spec does (`Operativa`, `Atención`, `Crítica`, `Un equipo no responde.`, `Ningún equipo de la sucursal responde.`, `La conectividad de un equipo está degradada.`, `Sin conexión`, `En línea`). Machine checks use the API of the real-mode backend (`GET /v1/fleet/stores`, `/v1/fleet/stores/{storeId}`, `/v1/fleet/propagation`) with the same token the console uses, never a different path to the database. The sample outcomes are those of `propagation-classify.ts`.
A real node produces `clockOffsetMs` through the chain P17 (branch estimate and the `X-K9-Clock-Basis` header) and P18 (terminal offset); an `excluded_clock` sample in this suite therefore points to a defect in that chain and is asserted to be 0 for terminals and for the branch server.

## D6. Safety and secrets

`assertLocal` (existing `safety.mjs`) is applied to every URL; the harness refuses any host other than `127.0.0.1` and `localhost`, any `https` URL, and any environment variable name that looks like a production setting (`PROD`, `AWS_`). Service keys and the branch identity file are generated at run time under `.local/real-nodes/` (git-ignored, directory mode 0700, files 0600), passed to children through environment variables, never printed, never written into the HTML or JSON reports. Playwright keeps `trace: 'off'`, `screenshot: 'off'`, `video: 'off'`. Process output is written to files under `.local/real-nodes/logs/` after a redaction filter that removes bearer tokens, JWT-shaped strings and PIN-shaped digits following the word `pin`; the files are deleted at teardown unless `E2E_KEEP_LOGS=1`.

## D7. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | The instruction of this spec round says all changes target `CC_SUIT_POS`, while `parallel-plan.md` section 6 and `architecture.md` place P21 in TENANT_ADMIN. | Ownership table followed (TENANT_ADMIN, agent `cc-tenant-admin-agent`). Reported to the orchestrator. |
| F-2 | `web/playwright.config.ts` (E1-owned) starts the baseline servers and reads `harness-env.json`; a second backend cannot be declared there. | The spec starts its own processes and a new `harness-env.real.json`, so no E1 file is edited. |
| F-3 | The selectors and screens of the terminal enrolment (P04, group A, written in parallel) are not known. | Task 0.4 reads them from the merged P04 code; the scenarios use accessible names, never CSS paths; if the PIN screen cannot be driven the run stops with a clear failure and the report says so (no invented hook). |
| F-4 | MAESTRA allows only `authorization, content-type, if-match, x-correlation-id` and the K9 ingest declares no browser CORS, so a browser terminal cannot call them directly. | The CORS proxy of D1. Native (Capacitor) clients are not affected. A real CORS entry in those services would be a change in repositories this job treats as read-only. |
| F-5 | Port overlap with other worktrees. | Environment variables, a free check, and a per-run project name. |
| F-6 | The local start commands of ADMIN and MAESTRA are in their own `docs/dev-environment.md`, not in a frozen S-1 contract. | Task 0.2 records the exact commands used; a difference from the docs is reported. |
| F-7 | Nobody else runs this suite. | Wave 6 orchestrator step 1, before P23. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P21-1 | Terminal as UI or headless | The real terminal app in a browser context; no headless runner exists in any frozen input |
| OQ-P21-2 | Issuer for users and devices | Merged key set with one `iss` (spike), fallback real ADMIN users |
| OQ-P21-3 | Store without a branch server | Own socket and the CORS proxy |
| OQ-P21-4 | The simulator spec | Kept; its removal is a decision after P23 |
| OQ-P21-5 | Runtime of the real-mode suite | At most 15 minutes for both specs, recorded |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Four databases and eight processes exceed 6 GB | Machine swap, flaky timing | Wave 6 exclusive; memory snapshot recorded before and during; abort with a message if free memory is under 2 GB |
| Terminal enrolment screen changes | Spec cannot enrol | Accessible names, read at build time (F-3) |
| Clock offsets unusable | Samples `excluded_clock` | The assertion exposes it as a P17 or P18 defect |
| Leftover processes | Port conflicts for the next run | Process group kill in reverse order, `lsof` check, `docker ps` check |
| Real timing flakes | False failures | Polling with generous bounds from D4, no fixed sleeps except the hidden-tab case of the baseline |
