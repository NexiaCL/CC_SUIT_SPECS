# MFL fiscal console web (M13): Angular 21 console against the E7b OpenAPI

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M13 of `architecture.md`. Roadmap increments 2S.2, 2S.7 and 2S.10 (the UI parts: legal entities, certificates, CAF, leases, ledger, outbox, in-doubt queue, provisioning codes). The console is built against **fakes made from the E7b OpenAPI files**, so it needs no running service.

- **Target repo**: `../CC_SUIT_MFL`, folder `web/` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`; the Angular conventions are those of `cc-frontend-agent` and the three Phase 1 consoles).
- **Roadmap increment**: 2S.2, 2S.7, 2S.10 UI.
- **Wave**: 3, lane L14. No database, no Docker (`parallel-plan.md` section 7: "fakes from the E7b OpenAPI").
- **Depends on**: E7b `pos-mfl-admin-api-contracts` (the five OpenAPI files, examples, error catalogue), E6 `pos-mfl-scaffold` (the shell: nine lazy area stubs, i18n catalogues, copied `core/` and `shared/ui/`, CSP at build time, `public/config.json`).
- **Depended on by**: P23 (the console's Playwright suite runs in wave 6), the pilot.
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/fiscal-config/openapi/{fiscal-config,provisioning,components}.v1.yaml`, `services/outbox/openapi/outbox.v1.yaml`, `services/fiscal-config/openapi/error-codes.v1.json` (60 codes), `services/*/openapi/examples/**` (73 success examples, 60 error examples); `design.md` D2 (conventions: closed requests, `ETag` and `If-Match`, `Idempotency-Key`, cursor pagination, permissions and roles, error envelope), D4 to D6 (schemas and rules), D8 (no-export: the console only ever sends a certificate or CAF, write-only), D11 (limits).
  - `openspec/changes/pos-mfl-scaffold/` (E6): `design.md` D7 (the shell, nine areas, `public/config.json` with `fiscalConfigBaseUrl`, `outboxBaseUrl`, `issuerBaseUrl`), `specs/mfl-console-shell/spec.md`.
  - Siblings, read only: `../CC_SUIT_TENANT_ADMIN/web` (patterns of `shared/ui`, `e2e/support`, accessibility spec, resilience spec).
  - `docs/pos-platform/02-technical-architecture.md` section 8.2 (permissions: a tenant administrator reads metadata and status and never changes fiscal state; no screen shows private fiscal material).
- **Owned paths** (lane L14, `parallel-plan.md` section 6): `web/src/app/features/**`, `web/src/assets/i18n/**`, `web/e2e/**` (written, not run here). Nothing else under `web/`: not `core/`, not `shared/ui/`, not `app.routes.ts`, not `public/config.json`, not `scripts/**`, not `package.json`.

## Why

The fiscal administrator works in this console: legal entities and their stores, the certificate and CAF, leases, the ledger of numbers, alerts, the central outbox, the queue of documents whose submission is in doubt, and the provisioning of branch servers. Three of these screens carry legal weight (annulling numbers, resolving an in-doubt document or a duplicated sale, switching to production). They must be hard to misuse, honest about what is unconfirmed, and incapable of showing a secret.

## What Changes

- **API layer** `features/_api/`: types generated from the five OpenAPI files and committed with a stale-source check, a typed client for the 50 console operations, error mapping from the envelope to messages, `ETag` and `If-Match` handling, `Idempotency-Key` per submission intent, cursor pagination helper, permission map.
- **Screens by area** (9 areas of the shell): `legal-entities` (entities with the six issuer fields of A-18, store binding with the missing-field report, history), `certificates` (certificates, import, retire, revoke, rotations), `caf`, `leases`, `ledger` (summary, entries, annul), `alerts` (list, acknowledge, settings), `outbox` (summary, documents, retry, settings), `in-doubt` (in-doubt items, sale-key pairs), `provisioning` (codes, instances, signing environment).
- **i18n** `es-CL` and `en`: every label, every one of the 60 error codes, empty states and confirmations.
- **Fake API** `web/e2e/fake-api/`: a Node server built from the OpenAPI files and examples, with scenario switches, `ETag`, `If-Match` and idempotency behaviour.
- **Playwright specs** (written, not run in this lane): 24 specs over 9 areas, accessibility checks with axe, resilience and permission cases; run in wave 6 by P23.

Not built: the shell, routes, `core/`, `shared/ui/` (E6), operations on the instance routes (`issueRegistrationCode`, device registrations: they are served on the store LAN by the local instance and are not reachable from a cloud console; finding F-1, accepted), the 23 operations that are instance-facing, service-facing or terminal-facing, promotion of a standby (no route, M08 F-1), any screen that shows a certificate, key or CAF content.

## Capabilities

### New Capabilities

- `console-api-client`: generated types, typed client, errors, concurrency, idempotency, pagination, permissions, secrecy rules.
- `console-fiscal-config-screens`: legal entities, certificates and rotations, CAF, leases, ledger, alerts.
- `console-outbox-and-provisioning-screens`: outbox, in-doubt items, pairs, provisioning codes, instances, environment.
- `console-fake-api-and-e2e`: the fake server, the Playwright specs, accessibility and resilience.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL/web` (the three owned folders) is written.
- Operations covered: 26 (fiscal-config) + 11 (provisioning, console) + 13 (outbox, console) = 50 of the 74 operations of the five contracts (26 + 21 + 18 + 7 + 2, as the contracts README counts; the first text said 73); the other 24 are 9 instance routes (7 local, 2 cloud), 10 instance-facing or service-facing provisioning routes (6 of branch servers, the 2 cloud bundle operations of S-1 amendment A-16, `applyLedgerEvents` of A-17 and `getLegalEntityIssuer` of A-24) and 5 outbox instance or terminal routes, `lookupRegistryKey` included (recomputed in the inventory test).
- Resolved by S-1 amendment A-18: the legal entity form shows and edits the six issuer fields (`giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber`, `resolutionDate`); the binding dialog reports the 422 `VALIDATION_FAILED` `details.missing` per field (design D3).
- Findings for the S-3 reviewer (not added here): F-1 (accepted) `issueRegistrationCode`, `revokeDeviceRegistration` and `listDeviceRegistrations` exist only on the local instance (LAN); no cloud route lets the console issue a terminal registration code, so the screen is not built (a tenant-console or LAN page is a later change); F-2 `web/package.json`, `public/config.json` and `app.routes.ts` are lane 0B's; this change needs no edit to them if the shell provides `fiscalConfigBaseUrl` and `outboxBaseUrl` through the copied `core/config` (the test checks it); `@axe-core/playwright` and `js-yaml` are dependencies of `web/e2e/package.json` (own package, owned path); F-3 (accepted) the console cannot read the audit chain (no E7b operation, OQ-AP-7), so no audit screen exists; F-4 M08 F-1: no promotion screen.
- Tax and SII statements: none asserted. Every screen that offers AN-1, AN-2 or an annulment shows a visible notice that the legal form is unconfirmed (OQ-5, OQ-17); validity rules of authorizations are profile data shown as given.

## Open questions (defaults taken, see `design.md`)

OQ-M13-1 generated types against hand-written; OQ-M13-2 where the user token comes from; OQ-M13-3 language default; OQ-M13-4 confirmation pattern for legal actions; OQ-M13-5 polling of the outbox summary; OQ-M13-6 file reading for imports.
