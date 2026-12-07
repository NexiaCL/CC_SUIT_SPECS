# POS fleet real-nodes e2e (P21): the TENANT_ADMIN fleet dashboard against the real gateway, branch server and terminals

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P21 of `architecture.md`. Roadmap increment 2.11 (full fleet dashboard against real nodes). S-2 group B.

- **Target repo**: `../CC_SUIT_TENANT_ADMIN` (domain agent `cc-tenant-admin-agent`), **not** `CC_SUIT_POS`. The task text of this spec round says every change targets `CC_SUIT_POS`, but `parallel-plan.md` section 6 ("Existing repos") gives P21 the owned paths `web/e2e/fleet/**` and `web/e2e/support/**` of TENANT_ADMIN, and `architecture.md` lists it as a change in TENANT_ADMIN (`web/e2e/fleet/**`). The ownership table is binding, so this change follows it; the POS side is only started, never edited (finding F-1).
- **Roadmap increment**: 2.11 (first acceptance test: "A store with one terminal silent for N seconds turns amber and the terminal shows as offline. The page shows a loading state, a visible error with retry, and disabled buttons during a request").
- **Wave**: 6 (integration, serial, exclusive Docker, Playwright runs here).
- **Depends on**: P16 (gateway), P17 (branch server hint and heartbeat), P18 (terminal hint and heartbeat client), E1 (real device credential issuer and token exchange). Also, to run real nodes, P15 (branch server), P04 (terminal enrolment), P03 (replica client) and the merged tenant dashboard change `pos-tenant-admin-fleet-dashboard`.
- **Depended on by**: P23 (acceptance criterion 11, propagation, uses the same harness).
- **Frozen inputs** (consumed, never edited here):
  - `../CC_SUIT_TENANT_ADMIN` on the integration branch after E1: `web/e2e/**` as the base (the existing `fleet.spec.ts` with the K9 simulator driver stays as it is), `web/playwright.config.ts` (E1 owns it: `testMatch: '**/*.spec.ts'`, one worker, `trace: 'off'`, three `webServer` entries), `web/e2e/support/{api.ts,fixtures.mjs,serve.mjs,seed.mjs,harness-env.json,k9-driver.ts,pages.ts}`, the fleet API routes `GET /v1/fleet/stores`, `/v1/fleet/stores/{storeId}`, `/v1/fleet/settings`, `/v1/fleet/propagation` (`src/fleet/fleet-handlers.ts`), `src/fleet/{status-rule,reasons,propagation-classify}.ts` (reason codes `NODE_OFFLINE`, `STORE_DARK`, `PRICE_BEHIND`, `CONNECTIVITY_DEGRADED`; sample outcomes `measured`, `excluded_offline`, `excluded_clock`, `excluded_not_enrolled`; the 1,000 ms clock limit), the es-CL texts of `web/src/assets/i18n/es-CL.json` (`fleet.reason.*`).
  - `openspec/changes/pos-tenant-admin-fleet-dashboard` and `pos-fleet-status-contract`: the dashboard behaviour and K9 (read only).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D5 to D7, D10 (the stand-in `LocalK2DeviceAuthority` and its key set file), the exchange route `POST /device/v1/tokens` of ADMIN.
  - `openspec/changes/pos-sync-hint-gateway` (P16): design D1 (socket path and subprotocol), D6 (local server on `GATEWAY_PORT` 3301, `ADAPTERS=local`).
  - `openspec/changes/pos-branch-server-hint-heartbeat` (P17) and `pos-branch-server-sync-relay` (P15): the service variables, `LAN_CORS_ORIGINS`, identity file, TLS modes (`BRANCH_TLS_MODE=off` is allowed outside production).
  - `openspec/changes/pos-terminal-hint-heartbeat-client` (P18): the heartbeat and hint behaviour and the connectivity chip texts.
  - `docs/pos-platform/02-technical-architecture.md` section 6.12 (PP-1, measurement definitions), `01-functional-architecture.md` section 9.1.
  - Sibling repositories started by the harness, read only: `../CC_SUIT_ADMIN`, `../CC_SUIT_MAESTRA`, `../CC_SUIT_POS`.
- **Owned paths** (`parallel-plan.md` section 6, row P21): TENANT_ADMIN `web/e2e/fleet/**` and `web/e2e/support/**` only. New files only, plus the smallest edit of a support file that already exists when a new helper must be exported; `web/playwright.config.ts`, `web/e2e/fleet.spec.ts` and `web/e2e/zz-resilience.spec.ts` belong to E1 and are not edited.

## Why

The fleet dashboard was built and accepted against a simulator that posts K9 messages. Increment 2.11 asks for the same dashboard against real nodes, so that "silent terminal turns the store amber", "the store with a branch server shows green", and the 20 second propagation report are shown with traffic produced by the code that will run in the stores, and so that the K9 contract is exercised from both ends before the acceptance run.

## What Changes

- **Harness** (`web/e2e/support/real-nodes.mjs` and helpers): starts the real ADMIN issuer, the real master (MAESTRA), a real-mode TENANT_ADMIN backend and console, the POS gateway, a branch server, and the terminal app, with ports from environment variables, a per-run project name, loopback binding, readiness probes, ordered teardown and a `docker compose` budget check. A path-preserving CORS proxy lets a browser terminal reach the master and the K9 ingest.
- **Spec `web/e2e/fleet/real-nodes.spec.ts`**: the dashboard shows two real stores (one with a branch server and two terminals, one without a server and one terminal), a silent terminal turns its store amber and reads "Sin conexión", a stopped branch server shows the degraded state, recovery returns to green, and the page keeps its loading, error-with-retry and disabled-button behaviour with real data.
- **Propagation spec** `web/e2e/fleet/propagation-real-nodes.spec.ts`: one master change is applied by every online terminal and the dashboard report counts measured, excluded and within-target samples; the test records p50, p95, maximum and the share within 20 seconds.

No product code in any repository. The simulator spec stays (cheap path with no POS dependency).

## Capabilities

### New Capabilities

- `real-nodes-harness`: processes, ports, readiness, isolation, teardown, secrets.
- `fleet-dashboard-real-nodes`: dashboard scenarios against real nodes.
- `propagation-real-nodes`: the propagation measurement with real nodes.

### Modified Capabilities

None.

## Impact

- Docker: four PostgreSQL containers (ADMIN, MAESTRA, TENANT_ADMIN, POS) in one run, wave 6 only, nothing else running (`parallel-plan.md` section 1).
- No dependency is added to TENANT_ADMIN (`ws` and `child_process` are already available to the Playwright support code through Node; the harness uses `node:child_process` and `fetch`).
- Playwright keeps `trace: 'off'` and `screenshot: 'off'`; credentials never reach an artifact.
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P21-1 terminal UI versus headless client; OQ-P21-2 issuer wiring for users and devices; OQ-P21-3 store without a branch server and CORS; OQ-P21-4 what happens to the simulator spec; OQ-P21-5 runtime of the real-mode suite. Findings F-1 to F-7: target repo versus the task text, the owned config file, the enrolment screen selectors, K4 and K9 CORS, ports, ADMIN and MAESTRA start commands, who runs it.
