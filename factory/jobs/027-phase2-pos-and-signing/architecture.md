targetRepos: [cc-suit-pos, cc-suit-mfl, cc-suit-admin, cc-suit-tenant-admin, cc-suit-maestra]

# Architecture — 027-phase2-pos-and-signing

Date: 2026-12-04. Scope: Phase 2 (POS, increments 2.1 to 2.11) and Phase 2S (Signing Module, 2S.1 to 2S.10). Phase 2G is an external gate and is not built here; this job only builds the guards it needs.
Inputs: `factory/config.yaml`, `factory/jobs/003-pos-platform-discovery/answers.md` (rounds 1 to 6), `docs/pos-platform/01`, `02` (sections 5.3, 6, 7, 8, 9.3, 9.7, K1 to K9, ADR-003, ADR-007), `04` (sections 6 to 8), Phase 1 final QA and round-1 security review, and the code on `main` of the five sibling repos.
`cc-suit-mfl` is a proposed repo: it is not in the manifest yet and does not exist on disk. Everything below that names it assumes the owner creates it empty (as was done for the other four) before Wave 0 starts. The fallback is in section 3.2.

## Scope

| Repo | Why it is in scope | Files that must change (or be created) |
|---|---|---|
| cc-suit-pos (empty, README only) | Terminal app, local store, sync, branch server, cloud sync, hint gateway, reporting, terminal-side signing client. | `package.json` (workspaces), `apps/terminal/**`, `packages/pos-core/**`, `packages/store-sqlite/**`, `packages/replica-client/**`, `packages/sync-core/**`, `packages/fiscal-client/**`, `services/sync/serverless.yml`, `services/gateway/serverless.yml`, `services/branch-server/**`, `vendor/**` |
| cc-suit-mfl (NEW, proposed) | Signing Module: library extracted from the bridge, numbering and leases, local and cloud instances, standby, central outbox and registry, fiscal administration API and Angular console. Key-bearing code gets its own repo, release channel and security review. | `packages/signing-cl/src/**`, `packages/fiscal-port/**`, `packages/numbering/**`, `packages/mfl-core/**`, `services/fiscal-config/serverless.yml`, `services/local-instance/**`, `services/cloud-instance/serverless.yml`, `services/outbox/serverless.yml`, `web/**` |
| cc-suit-admin | Device credential issuer (OQ-21). K2 gets the device claims and the issue, exchange and revoke routes. | `contracts/k2/access-token-claims.v1.schema.json` (closed schema, `additionalProperties: false`, lacks `store_id`, `node_type`, `generation`, `cnf`), new `src/issuer/device-credentials.ts`, `serverless.yml` (new routes) |
| cc-suit-tenant-admin | Replaces the development credential issuer and verifier with the real K2 ones. Gets real nodes for the fleet dashboard (2.11). | `src/adapters/dev-credential-issuer.ts`, `src/adapters/dev-device-credential.ts`, `src/fleet/ingest.ts` (`identityProblem`, lines 56 to 66), `src/terminals/enrolment/exchange.ts` (issuer call), `web/e2e/fleet/**` |
| cc-suit-maestra | Must accept the device access token on K4. Security fixes that touch its verifier. No catalogue or feed change. | `src/auth/token-verifier.ts` (device claims, `typ`, `iss`), `src/auth/jwks-key-set.ts` and `src/config/index.ts:26` (https only, timeout), `src/auth/permissions.ts:44` (roles `terminal`, `branch-relay` already map to `feed.pull`) |

## Out of scope

| Repo | Reason |
|---|---|
| dte-sii-bridge | The contract stays frozen (K8, `docs/api-spec.yml`). The signing code is copied into `cc-suit-mfl` and checked against the bridge by test vectors. No bridge file changes. `signEnvelope` already accepts documents signed elsewhere (`documents[].documentBase64`), so the envelope is signed in the cloud by the bridge unchanged (D9). A later job may make the bridge consume the extracted package. |
| cc-suite-services, cc-frontend, dte-ftn-sii | Legacy platform. The legacy `pos-punto-de-venta` change is archived. No code reuse. |
| Mexico profile (Phase 4) | Not in scope by user decision. The country plug-in interface keeps it possible. No Mexico code, vector or screen. |
| Stock, inventory consumers of K5 | Future phases. K5 is produced and has a fake consumer only. |
| Real AWS deployment | As in Phase 1, AWS adapters are ports with local fakes. `serverless package` runs without credentials. |

## Decisions on the questions of the brief

### D-1 Repository layout

**CC_SUIT_POS** is one npm-workspaces monorepo. Backend workspaces use Jest, the Angular app uses Vitest (the same split as the three consoles). Root `package.json` uses globs (`apps/*`, `packages/*`, `services/*`) so adding a workspace never edits the root.

```
apps/terminal/              Angular 21 + Capacitor (Ionic components if they install on Angular 21, spike in the scaffold)
packages/pos-core/          pure TS, no IO: sale, checkout, till, payments, receipt, returns, idempotency, permissions, reporting areas
packages/store-ports/       repository interfaces, in-memory fakes, repository conformance suite (runs on every adapter)
packages/store-sqlite/      SQLite adapter, migrations per area, encryption port (SQLCipher adapters behind it, PoC-8)
packages/replica-client/    K4 client logic (pure, ports for transport and store), used by terminal and branch server
packages/sync-core/         upload queue client, ingest rules (6.3 table), ack states, conformance suite, transport neutral
packages/sync-store-pg/     PostgreSQL adapter of the ingest rules (cloud and branch server)
packages/fiscal-client/     terminal journal, bounded wait and query, failover (2S.4, 2S.7 client). No key, no signing code
packages/device-ports/      printer, scanner, scale, drawer, payment terminal, key store ports and fakes
packages/cloud-kit/         router, withTenant, K2 verifier, Lambda wrapper, config loader (copied from TENANT_ADMIN after E2; created by P12)
services/sync/              cloud: sale ingest, K5 events, operator directory, reporting views (Lambda, PostgreSQL)
services/gateway/           cloud: WebSocket hint and heartbeat gateway (API Gateway WebSocket, Lambda)
services/reporting/         cloud: report API over read-only views
services/branch-server/     Node process on the store host (not a Lambda): LAN API, K4 relay, outbound socket, K9 relay
vendor/{pos-domain,k4,k9,fiscal-port}/   copies with manifests (D-3)
contracts/sync-v1/          sale upload contract, owned by POS (K5 schema in contracts/k5/)
```

The branch server is the one deployable that is not a Lambda: it runs on store hardware (ADR-008, 9.7). Round 6 says deployable entry points are Lambda handlers; that rule is read as applying to cloud services. The branch server's request handlers are the same transport-neutral functions as the cloud ones, behind a thin `node:http` adapter. This reading is recorded as an assumption (default in section 8).

**CC_SUIT_MFL (new)** is also an npm-workspaces monorepo (same shared files as the other units):

```
packages/fiscal-port/       terminal-facing port v1: JSON Schemas, TS types, error codes, conformance suite; the six country plug-in interfaces (types)
packages/test-signer/       2.9 test signer, passes the conformance suite
packages/signing-cl/        code extracted from the bridge (D-2)
packages/numbering/         pure: ranges, leases, ledger state machine, gaps (no IO)
packages/cloud-kit/         same copy as in POS (created by M03)
packages/mfl-core/          instance engine: one-transaction sign flow, key idempotency, limits, time rule, audit chain; ports SigningStore, KeyCustody, Clock, Signer
packages/country-cl/        Chile plug-in: document builder, numbering policy, offline policy, correction policy (uses signing-cl)
services/fiscal-config/     Lambda + PostgreSQL: legal entities, certificates, CAF import, leases, ledger, provisioning codes
services/local-instance/    Node process (container image) for the branch server: LAN API (K2 device token plus device proof, server-only TLS), outbox relay
services/cloud-instance/    Lambda + PostgreSQL: same API, atomic counters
services/outbox/            Lambda + PostgreSQL: central outbox, sale-key registry, hold and pair detection, bridge client
web/                        Angular 21 fiscal console (legal entities, certificates, CAF, leases, ledger, in-doubt queue, provisioning codes)
```

Reasons for a second repo instead of a folder in CC_SUIT_POS:
1. Doc 3 section 5.3 rule 7: the signing logic has a different release policy because it carries key material. A separate repo gives it its own signed releases, its own security review scope and its own CI.
2. "Terminals hold no key" becomes structural: CC_SUIT_POS has no dependency on `signing-cl`, and a dependency test in the POS pipeline fails if one appears. In one repo this would be a lint rule that someone can edit.
3. Phase 2G evidence is per Signing Module version. A repo gives one tag per certified version.
4. Parallel build: two repos give independent worktrees, lockfiles and CI, and the only coupling is the frozen contract files (D-3).

Cost: one more manifest entry, one more domain agent, one more set of shared files. The shared-file set (`scripts/check-shared-drift.sh`, eslint, jest base, hooks) is copied as the onboarding note of the master describes.

The legal entity record (owner POS in the matrix of doc 3 section 3.2) lives in `services/fiscal-config`. K3 store events carry `legalEntityRef: null` (OQ-S3), so the store to legal entity binding is a table of fiscal-config set by the fiscal administrator. No TENANT_ADMIN change is needed.

The branch-server bundle (compose file, updater, image signing, ADR-008) is assembled in CC_SUIT_POS `deploy/branch-server/` from the two images (`services/branch-server` and MFL `services/local-instance`). In Phase 2 only a development compose file exists. The production bundle is Phase 3.

### D-2 The shared signing library (OQ-18)

Decision: a package inside CC_SUIT_MFL, `packages/signing-cl` (`@cc-suit/mfl-signing-cl`), created by copying from the bridge. Not a new repo, not a package inside the bridge.

| Option | Verdict | Reason |
|---|---|---|
| Package in DTE-SII-BRIDGE | Rejected for this job | The bridge is in production use and its contract is frozen. Turning it into a publishing monorepo changes its build and deploy for a gain that Phase 2 does not need. |
| New repo for the library | Rejected | Two consumers at most (MFL, later the bridge). A repo per library adds release overhead with one consumer today. |
| Package in CC_SUIT_MFL, copy with parity check | Chosen | The consumer owns it. The bridge keeps working untouched. RK11 is handled by vectors and a parity script. |

What is copied (from `DTE-SII-BRIDGE/src`): `utils/signature-profile.ts`, `services/ted.service.ts`, `services/caf.service.ts`, `services/ted-barcode.service.ts`, `services/sign-document.service.ts`, `services/document-builder.service.ts`, `services/document-validation.ts`, `services/schema-validation.service.ts`, `services/totals.ts`, `models/document.model.ts`, `models/certificate.model.ts`, and the helpers they import (`utils/encoding.ts`, `xml-bytes.ts`, `errors.ts`, `rut.ts`, `clock.ts`). Not copied: `envelope.service.ts`, dispatch, status, SII auth and upload. The bridge keeps envelope signing and submission (K8), so no SII network code enters the MFL.

Guards against drift (RK11):
1. `packages/signing-cl/vectors/` holds signature test vectors generated from the bridge code (fixed certificate, CAF and clock; expected TED, stamp and `Documento` signature bytes). A script `scripts/generate-bridge-vectors.mjs` runs the bridge sources read-only from `../DTE-SII-BRIDGE` and rewrites the files; the vectors are committed.
2. `scripts/check-bridge-parity.sh` hashes the copied files against the bridge originals and fails on any difference outside a documented allow list (import paths only). A missing sibling is a warning, as in `check-shared-drift.sh`.
3. A test signs the vector inputs with the copy and compares bytes with the committed vectors, and verifies each signed document with the three checks the bridge applies (`stamp`, `schema`, `signature`).
4. The bridge's test pipeline is not edited. If the bridge changes its signature profile, parity fails in MFL and a propagation change is raised (contract `dte-signing-profile`, section 5).

SHA-1 and RSA-SHA1 stay hard-coded in one module. The profile is not configurable and is not modernised.

### D-3 Consuming code and contracts from other repos: copy, vendor manifest, drift check

The pure domain library of CC_SUIT_MAESTRA is consumed by copy, exactly like the shared files. It is not published as a package (OQ-C1 stays open and is not needed).

| Vendor folder in CC_SUIT_POS | Source | What is copied | Drift check |
|---|---|---|---|
| `vendor/pos-domain/` | `CC_SUIT_MAESTRA/packages/domain/` | `src/**` with its tests, `conformance/**` including `frozen/`, `scripts/*.mjs`, `package.json` | `scripts/check-vendor-drift.sh` compares a per-file SHA-256 manifest `vendor/pos-domain/VENDOR_MANIFEST.sha256` with the manifest recomputed from `../CC_SUIT_MAESTRA/packages/domain`. `check:vectors` runs in the POS pipeline against the frozen files. |
| `vendor/k4/` | `CC_SUIT_MAESTRA/contracts/k4/`, `tests/support/mock-terminal-client.ts`, `src/feed/canonical.ts` | schema, fixtures, consumer expectations, the mock client and the canonical hash function | same script, same manifest style |
| `vendor/k9/` | `CC_SUIT_TENANT_ADMIN/contracts/k9/`, `test-support/k9/`, `src/fleet-contract/` (no tests) | schemas, examples, liveness vectors, simulator, types | TENANT_ADMIN already ships `contracts/k9/SHARED_MANIFEST.sha256` for this; the POS script verifies against it |
| `vendor/fiscal-port/` | `CC_SUIT_MFL/packages/fiscal-port/` and `packages/test-signer/` | schemas, types, conformance suite, test signer | same script, sibling `../CC_SUIT_MFL` |

Rules:
1. Nobody edits `vendor/**` in a lane. A change enters through the provider repo and an orchestrator copy commit that regenerates the manifest. A test fails if a vendor file changes without the manifest.
2. The drift check runs in `npm run verify`. A missing sibling prints a warning (so one checkout still verifies), and the Phase 2 acceptance run requires all siblings present.
3. The library version is `0.1.0` and the conformance vectors are frozen (`frozen/v0.1.0.json`). The POS pipeline runs the vectors in Node and in a bare `vm` context (`build-bundles.mjs` produces `pos-domain.browser.js` for the terminal runtime). N-1 rule of doc 3 section 5.3: a POS build accepts a library one minor behind the vectors it vendors.
4. Cost code. The package index exports `./cost` (`src/cost/**`, pure functions, no data). Costs never travel to terminals (C6), and the copy is byte-identical, so the code is present in the POS repo. A POS lint rule (`no-restricted-imports`) forbids importing `cost` from `apps/terminal` and `services/branch-server`, and a bundle test asserts the terminal bundle has no `cost` module. A later MAESTRA change may add a terminal-only entry point; it is not required.
5. Sale state machine, sale idempotency rules, permission evaluation and totals orchestration are not in the master library (it has `totalise`, `resolvePrice`, conversion and barcode). They are written in `packages/pos-core` (POS-owned, pure) and call the vendored library. Fiscal range arithmetic is written in MFL `packages/numbering`. They are not pushed back into the master library.

K4 consumer notes (no change needed in the master): the terminal and the branch server pull directly from the master (`/v1/stores/{storeId}/snapshot`, `/changes`, `/feed/head`) with the device access token. The doc 3 "cloud sync service" hop is dropped for downstream data because it would cost part of the 20 second budget (step 3 of section 6.12) and add nothing. Upstream sales go to the POS cloud sync service. The master's `terminals/{id}/heartbeat` route (`terminal_sync_status`, OQ-F5) is not called by the POS: K9 is the fleet channel (OQ-K9).

### D-4 Device identity and tokens (OQ-21, OQ-F6, OQ-K2)

Three different credential shapes exist today: a K2-style token with `store_id` and roles `terminal` or `branch-relay` read by the master (`CC_SUIT_MAESTRA/src/auth/permissions.ts:44`), an HMAC development credential in TENANT_ADMIN (`dev-device-credential.ts`, already with `generation` and `cnf`), and nothing in ADMIN. One decision replaces them:

1. The PIN is exchanged at `POST /device/v1/enrolments` (TENANT_ADMIN, unchanged route) for a long-lived **device credential**, bound to the device public key (`cnf` thumbprint) and a per-terminal `generation`. TENANT_ADMIN calls the ADMIN issuer through the existing `DeviceCredentialIssuer` port.
2. ADMIN (issuer) stores credential records and exposes `POST /device/v1/tokens`: the device presents its credential with proof of possession and gets a short-lived **device access token** (K2, `aud` `cc-suite`, RS256, 10 to 15 minutes, `roles` `terminal` or `branch-relay`, `store_id`, `node_type`, `scopes` store and terminal). Revocation (reissue, retire, generation bump) stops new access tokens at once; existing ones live at most their lifetime.
3. K4 (master), K9 (TENANT_ADMIN ingest), the POS cloud services and the MFL cloud services verify the access token against the K2 JWKS. Only the issuer sees the long-lived credential.
4. On the LAN, terminals authenticate to the branch server and to the local MFL instance with the K2 device access token plus an `X-Device-Proof` (compact JWS signed with the device key, header `typ` `k2-device-lan-pop+jwt`), the same model as the cloud (decision D13 of `pos-device-credential-k2-extension`, S-1 review of this job). There is no LAN certificate, no store CA and no mutual TLS. TLS on the LAN is server-only and the terminal pins the server certificate (`pin-sha256` of its SubjectPublicKeyInfo) at enrolment. LAN servers verify with the cached JWKS: token valid, proof key thumbprint equal to `cnf.jkt`, `iat` within 60 s, `jti` unused for 300 s, `ath`, `htm`, `htu` and `bh` matching. Default for Phase 2: `LAN_TOKEN_GRACE_SECONDS` 86,400 (UNCONFIRMED against the store offline-duration target, OQ-E1-11), so a store without a cloud link keeps working after the 600 s token expires. The local MFL instance also requires an `active` device registration whose `keyThumbprint` equals the proof key, so revocation is immediate there. Doc 3 section 8.1 follows this text.
5. A branch server gets its credential at provisioning (doc 3 section 7.10): MFL `fiscal-config` calls the same issuer as a service caller and requests `node_type: branch_server`, role `branch-relay`. Its K9 `nodeId` is the provisioning id.

This is a cross-repo change (E1 below). It is the one place where Phase 2 changes Phase 1 contracts.

### D-5 Branch server database (OQ-19) and sync topology

Default: **PostgreSQL 16 on the branch server** for both the sync relay state and the MFL local instance state (two databases, one daemon, one engine in the estate). It is the engine of the cloud, so `packages/sync-store-pg` and the MFL `SigningStore` SQL are written once and run in both places. It also gives the hot standby a replication story (streaming replication). SQLite stays on the terminal only. `SigningStore` is a port with a shared conformance suite, so a hardware PoC (PoC-1, PoC-6) that prefers SQLite for stores without a standby adds an adapter and does not rewrite the engine. Deployment (daemon in a container, updater) is Phase 3.

Sync topology (doc 3 6.4, 6.5 with round 5):
- Down: terminal pulls K4 from the branch server; the branch server pulls K4 from the master and applies it into its own replica (same logical schema as the terminal replica) and serves K4-shaped pages generated from that replica with the shared `contentHashOf`. It never signs. A store without a branch server: the terminal pulls from the master.
- Up: terminal uploads batches to the branch server (ack level 1, branch-acknowledged), the branch server relays the same keys and bodies to the cloud sync service (ack level 2). Same upload contract (`contracts/sync-v1`) at both hops.
- Hint: the gateway (cloud) polls the master's `GET /feed/v1/tenants/{tenantId}/stores/{storeId}/head` every second for stores with an open connection and sends a K9 `hint` frame; the branch server forwards over the LAN; terminals pull. Master change is optional later (a post-commit notice) and PoC-9 decides.
- Socket protocol (OQ-K3): WebSocket, one JSON K9 frame per message. Cloud end: API Gateway WebSocket API with a Lambda per route (`websocket` events exist in Serverless 3.40); connection registry in PostgreSQL (single database technology).

### D-6 Terminal app location and shell

`apps/terminal/` in CC_SUIT_POS. It is shell-agnostic: browser (development and tests), Capacitor Android (first real shell), desktop shell adapter later (gated, section 8). The terminal app does not join the web core-drift set of the three consoles (it is a device app with no user sign-in); files copied from a console carry a header comment naming the source. The MFL fiscal console in `CC_SUIT_MFL/web/` copies `core/` and `shared/ui/` from `CC_SUIT_TENANT_ADMIN/web` and adds a one-way drift check against that sibling only (the MAESTRA policy), so no existing repo needs a script change.

## Shared contracts touched

| Contract | Owner in scope | Consumer | Verdict | Reason |
|---|---|---|---|---|
| pos-token-issuer-and-claims (K2) | cc-suit-admin | cc-suit-tenant-admin | propagate | Replace `DevDeviceCredentialVerifier` with a K2 verifier and move the generation check into the token exchange. File `src/fleet/ingest.ts:56-66`. |
| pos-token-issuer-and-claims (K2) | cc-suit-admin | cc-suit-maestra | propagate (small) | Claims schema is closed, so the new claims must be listed. Master reads `store_id` and roles already; `src/auth/token-verifier.ts` must accept `node_type` and ignore `cnf` and `generation`. Verified by a contract test with the golden device token. |
| pos-token-issuer-and-claims (K2) | cc-suit-admin | cc-suit-pos, cc-suit-mfl (new) | propagate (new consumers) | Both verify access tokens through JWKS. Manifest entry needed. |
| pos-tenant-lifecycle-and-entitlements (K1) | cc-suit-admin | cc-suit-mfl (new) | propagate (new consumer) | MFL must stop signing for a suspended tenant and create the tenant partition on activation. K1 itself does not change. |
| pos-tenant-lifecycle-and-entitlements (K1) | cc-suit-admin | cc-suit-maestra, cc-suit-tenant-admin, cc-suit-pos | compatible | E1 adds routes and claims only. No event shape changes. Consumers' fixtures stay valid. |
| pos-store-events, pos-terminal-events (K3) | cc-suit-tenant-admin | cc-suit-pos | compatible | Not touched. POS needs only the terminal id and store id that come in the credential, so it does not consume the K3 feed in Phase 2. `legalEntityRef` stays null. |
| pos-fleet-status (K9) | cc-suit-tenant-admin | cc-suit-pos (producer) | compatible | Schemas are not changed. POS copies them. `signingLevel` still allows `N2`; the MFL never emits it (N2 removed, section 8). The dashboard shows the label for a value that never occurs. |
| pos-fleet-status (K9) | cc-suit-tenant-admin | cc-suit-maestra | compatible | Master does not consume K9. It only answers the head query that feeds the hint. |
| pos-catalogue-and-price-feed (K4, K7) | cc-suit-maestra | cc-suit-pos | compatible | Master is read-only in this job. POS copies `contracts/k4/` and the mock client. The compatibility header `X-Feed-Max-Schema-Version` and 426 handling are implemented in `replica-client`. |
| pos-sale-events (K5) | cc-suit-pos | cc-suit-maestra | compatible | New events, no consumer in the master yet. The master does not need a change until it chooses to consume unknown-code events (C8, future). Verify by a fake consumer in POS. |
| dte-bridge-invocation (K8) | dte-sii-bridge (not in scope) | cc-suit-mfl | compatible | The bridge is not changed. Consumer moves from `cc-suit-pos` to `cc-suit-mfl` because the central outbox and the bridge client live there. The terminal and the branch server never call the bridge. MFL outbox tests use the contract fixtures of `docs/api-spec.yml` and a fake bridge. |
| dte-signing-profile (new, proposed) | dte-sii-bridge (not in scope) | cc-suit-mfl | verify | Not a contract the bridge declares. It is the signature profile that `signing-cl` must keep byte-identical. Checked by `check-bridge-parity.sh` and the vectors; QA must run it with the bridge sibling present. |
| pos-fiscal-port (new) | cc-suit-mfl | cc-suit-pos | propagate | New contract: terminal to instance API v1, schemas, conformance suite, test signer. POS copies it into `vendor/fiscal-port/`. |
| pos-sync-upload (new, internal) | cc-suit-pos | cc-suit-pos | compatible | Terminal, branch server and cloud ingest are one repo and one contract. Version skew rules still apply (risk R-4). |
| sii-dte-issuance | dte-ftn-sii | none | compatible | Superseded legacy contract, no change. |

## Propagation required

- cc-suit-admin, cc-suit-tenant-admin and cc-suit-maestra are in scope only because K2 gains device claims and a token exchange (change E1) and because the Phase 1 security review items M-1 to M-6 touch their verifiers (change E2). No Phase 2 feature lives in them except the 2.11 end-to-end check in TENANT_ADMIN.
- cc-suit-mfl is a new consumer of K1, K2 and K8, and the owner of `pos-fiscal-port`.

## Manifest changes (proposal, `factory/config.yaml` is not edited here)

```yaml
repos:
  - name: cc-suit-mfl
    path: CC_SUIT_MFL
    agent: cc-mfl-agent            # new; canonical file ai-specs/agents/cc-mfl-agent.md, symlinks per AGENTS.md section 6
    kind: backend
    stack: [node, typescript, serverless, 'serverless@3', aws-lambda, postgresql, liquibase, docker, jest, angular, xmldsig, sii-dte]
  - name: cc-suit-pos              # change the existing entry
    path: CC_SUIT_POS
    agent: cc-pos-agent            # narrow its description: no signing server code, no keys
    kind: frontend
    stack: [angular, ionic, capacitor, typescript, sqlite, node, serverless, 'serverless@3', aws-lambda, websocket, postgresql, liquibase, docker, jest, vitest]

baseBranches:
  cc-suit-mfl: main

sharedContracts:
  - name: dte-bridge-invocation          # change consumers
    consumers: [cc-suit-mfl]             # was [cc-suit-pos]; the terminal never calls the bridge
  - name: dte-signing-profile            # new
    type: library-parity
    owners: [dte-sii-bridge]
    consumers: [cc-suit-mfl]
  - name: pos-fiscal-port                # new: terminal to signing instance API v1, plug-in interfaces, conformance suite
    type: api
    owners: [cc-suit-mfl]
    consumers: [cc-suit-pos]
  - name: pos-tenant-lifecycle-and-entitlements   # K1: add consumer
    consumers: [cc-suit-maestra, cc-suit-pos, cc-suit-tenant-admin, cc-suit-mfl]
  - name: pos-token-issuer-and-claims             # K2: add consumer
    consumers: [cc-suit-maestra, cc-suit-pos, cc-suit-tenant-admin, cc-suit-mfl]
  - name: pos-fleet-status                        # K9: POS is the producer, schema stays owned by tenant admin
    consumers: [cc-suit-pos]                      # unchanged; note producer role in a comment
  - name: pos-sale-events                         # K5: unchanged
```

Also needed outside the manifest: `ai-specs/agents/cc-mfl-agent.md` with symlinks in `.claude/agents` and the generated Kiro copy (AGENTS.md section 6), and a `CLAUDE.md` in both new repos. The roadmap item 0.14 ("add the POS repository to `dte-bridge-invocation.consumers`") is superseded by the line above.

## OpenSpec changes to write

Sizes use the roadmap scale (S, M, L, XL). "Wave" is the build wave of `parallel-plan.md`. All names are new; none exists in `openspec/changes/` today.

### Enabling changes

| # | Change | Roadmap | Repo | Size | Depends on | Wave |
|---|---|---|---|---|---|---|
| E0 | `pos-phase1-closeout` | gate | admin, tenant-admin, maestra | S | none | 0 |
| E1 | `pos-device-credential-k2-extension` | 2.1, OQ-21 | admin, tenant-admin, maestra | L | E0 | 0 |
| E2 | `pos-phase1-security-hardening` (M-1 to M-6 of the review) | gate | admin, tenant-admin, maestra | M | E1 | 0 |
| E3 | `pos-terminal-scaffold` | 2.2 base | pos | L | none | 0 |
| E4 | `pos-terminal-store-contract` (ports, fakes, repository conformance, device ports) | 2.2 base | pos | M | E3 | 0 |
| E5 | `pos-sync-upload-contract` (contract v1, ingest acceptance matrix, conformance suite, recall claim) | 2.4 base | pos | M | E3 | 0 |
| E6 | `pos-mfl-scaffold` | 2S base | mfl | M | none | 0 |
| E7 | `pos-mfl-fiscal-port` (port v1, plug-in interfaces, test signer, conformance suite) | 2.9, part of 2S.1 | mfl | S | E6 | 0 |
| E7b | `pos-mfl-admin-api-contracts` (OpenAPI of fiscal-config, outbox and registry, provisioning; no code) | 2S base | mfl | S | E7 | 0 |
| E8 | `pos-shared-drift-siblings` (existing repos list POS and MFL as siblings) | gate | admin, tenant-admin, maestra | S | E3, E6 | 5 |

E0 contents: the two blockers of the final QA (one core-drift policy for the three consoles) and the OpenSpec bookkeeping items 4 of that report, plus the decision on the `nodejs22.x` schema warning. Phase 2 starts from green `verify` in all three repos.

### Terminal and POS cloud (CC_SUIT_POS)

| # | Change | Roadmap | Size | Depends on | Wave |
|---|---|---|---|---|---|
| P01 | `pos-terminal-sale-domain` (sale aggregate and state machine, line stamps of criterion 3, totals check against the port, idempotency key allocation, permission evaluation) | 2.3, 2.4 | M | E4 | 1 |
| P02 | `pos-terminal-local-store-sqlite` (adapter, migration runner, crash tests, encryption port) | 2.2 | L | E4 | 1 |
| P03 | `pos-sync-replica-client` (K4 apply rule, hash check, cursors, reset, 426, version-age indicator, stale policy) | 2.2 | M | E4, vendor K4 | 1 |
| P04 | `pos-terminal-enrolment-and-identity` (PIN screen, key pair, credential and token store, start without PIN, device lease) | 2.1 | M | E1 contract, E4 | 1 |
| P05 | `pos-cloud-operator-directory` (operator and role records, PIN verifier sets, permission snapshot API; no UI) | 2.1 | S | E3, E1 contract | 2 |
| P06 | `pos-terminal-operators-offline-credentials` (local verifiers, snapshot expiry, supervisor approvals, revocation list) | 2.1 | M | P01, P04, P05 | 3 |
| P07 | `pos-terminal-checkout-ui` (scan, search, quantity, weighted items, void line, keyboard-first, timing test, 200 offline sales) | 2.3 | L | P01, P02, P03 | 2 |
| P08 | `pos-terminal-discounts-suspend-recall` | 2.3 | M | P07 | 2 |
| P09 | `pos-terminal-till` (open, close, cash in and out, blind close, variance, provisional close) | 2.5 | M | P01, P02 | 2 |
| P10 | `pos-terminal-tender-and-receipts` (tender record, receipt content, reprint from journal, fiscal representation) | 2.6 | M | P01, P09, E7 | 2 |
| P11 | `pos-terminal-returns-credit-notes` | 2.7 | M | P10, E7 | 2 |
| P12 | `pos-sync-ingest-service` (cloud tenancy and auth, `sync-store-pg`, ingest rules, quarantine, high-water mark) | 2.4 | L | E5, E3 | 2 |
| P13 | `pos-sync-sale-events-k5` (K5 schema, golden examples, outbox in the ingest transaction, fake consumer) | 2.4 | S | P12 | 2 |
| P14 | `pos-terminal-sync-up` (queue, ack levels, backoff with jitter, quarantine view, counter recovery, status display) | 2.4 | L | E5, P01, P02 | 3 |
| P15 | `pos-branch-server-sync-relay` (LAN API, K4 relay, upload relay, ack levels, recall claim) | 2.4 | L | E5, P03, P12 | 3 |
| P16 | `pos-sync-hint-gateway` (WebSocket gateway, hint source, K9 forwarding) | 2.10 | M | E1 contract, vendor K9 | 2 |
| P17 | `pos-branch-server-hint-heartbeat` (outbound socket, LAN hint, K9 relay with latest-only rule) | 2.10 | M | P15, P16 | 3 |
| P18 | `pos-terminal-hint-heartbeat-client` (hint reaction, heartbeat, derived poll interval, own socket without server) | 2.10 | M | P03, P14, vendor K9 | 3 |
| P19 | `pos-terminal-reporting-views` (till, sync and offline, variance) | 2.8 | S | P09, P14 | 4 |
| P20 | `pos-cloud-reporting` (daily sales by store and tender, fiscal number and submission status, sync report) | 2.8 | M | P12, M09 | 5 |
| P21 | `pos-fleet-real-nodes-e2e` (replace the simulator by gateway, branch server and terminal in the TENANT_ADMIN dashboard e2e) | 2.11 | S | P16, P17, P18, E1 | 6 |
| P22 | `pos-terminal-shell-peripherals` (desktop shell and real devices). GATED on Q7 and PoC-4 | 2.3, 2.6 | L | P07, P10 | gated |
| P23 | `pos-phase2-acceptance` (criteria 1 to 13, propagation report, skew matrix) | all | M | everything above | 6 |
| P24 | `pos-terminal-signing-journal-client` | 2S.4 | M | E7, P01, P02 | 4 |
| P25 | `pos-terminal-failover-client` | 2S.7 | M | P24, E7b | 4 |

### Signing Module (CC_SUIT_MFL)

| # | Change | Roadmap | Size | Depends on | Wave |
|---|---|---|---|---|---|
| M01 | `pos-mfl-signing-library-extraction` (copy, vectors, parity script) | OQ-18 | M | E6 | 1 |
| M02 | `pos-mfl-country-plugin-chile` (builder, numbering policy, signer, offline policy, correction policy) | 2S.1 | M | M01, E7 | 1 |
| M03 | `pos-mfl-tenancy-and-auth` (K1 consumer, K2 verifier, RLS harness, scoped service credentials) | 2S base | M | E6, E1 contract | 1 |
| M04 | `pos-mfl-numbering-and-leases` (numbering package, fiscal-config, CAF import encrypted, ledger, leases, alerts) | 2S.2 | L | M03, E7, E7b | 1 |
| M05 | `pos-mfl-instance-core` (one-transaction sign flow, key idempotency, limits, time rule, audit chain) | 2S.3 | L | M04, E7 | 2 |
| M06 | `pos-mfl-local-instance` (LAN server with K2 token and device proof, device registration by one-time code, lease handling, outbox relay, sealed key custody adapter) | 2S.3 | M | M05 | 2 |
| M07 | `pos-mfl-cloud-instance` (Lambda handlers, scoped credentials, envelope-encryption custody, contention test) | 2S.5 | L | M05, M03 | 3 |
| M08 | `pos-mfl-standby` (replication, controlled promotion, own sub-range, update-the-standby-first) | 2S.6 | L | M06 | 4 |
| M09 | `pos-mfl-central-outbox-bridge` (central outbox, envelope through bridge client, results, stable correlation id, SII_IN_DOUBT queue) | 2S.8 | L | M05, M03, E7b | 4 |
| M10 | `pos-mfl-indoubt-registry` (sale-key registry, lookup, unchecked in-doubt mark, hold window and pair detection, AN-1 and AN-2, optional fail-closed) | 2S.7 | L | M09, M06, M07 | 4 |
| M11 | `pos-mfl-contingency-levels` (N0 and N1 only, signing level reporting; no N2) | 2S.9 | S | M06, M07 | 5 |
| M12 | `pos-mfl-certificate-delivery-rotation` (provisioning code, encrypted delivery, rotation, revocation, environment guard) | 2S.10 | M | M04, M06, M07 | 5 |
| M13 | `pos-mfl-fiscal-console-web` (Angular console against the OpenAPI of E7b) | 2S.2, 2S.7, 2S.10 UI | L | E7b | 3 |

Count: 10 enabling, 25 POS, 13 MFL, 48 changes in total, of which 1 is gated (P22). The P23 acceptance and P21 are verification-heavy and build almost no product code.

## Placement decisions

| Question | Decision | Why |
|---|---|---|
| Terminal-side signing client | `packages/fiscal-client` in POS (journal, query, failover) | It is terminal logic and must hold no key. It depends only on the vendored fiscal port. |
| Sale registry for signing keys (L6) | In MFL `services/outbox` with the central outbox | Instances publish (key, number, instance) in the same relay step as the outbox row. One service, one table, one owner. POS sale ingest (L5) stays a separate POS table. |
| Hold window and pair detection | Outbox (M09 builds the hold stage, M10 adds registry checks and annulment) | Both edit `services/outbox`, so they stay in one lane and in order. |
| Hint gateway | POS `services/gateway` (OQ-22 default) | The POS already relays to stores. It forwards heartbeats to TENANT_ADMIN ingest over HTTP and holds no business data. |
| Operator records and PIN verifier sets | POS cloud `services/sync` module, API only | The user decided identity of people lives in ADMIN (OQ-13), but cashier local credentials are device-side verifiers. Default: a POS-owned operator directory without a UI in Phase 2 (open question OQ-P2-4). |
| Fiscal numbering state | One lease per instance and document type, never shared | Doc 3 section 7.4. The terminal holds no range. |
| Reporting views | POS `services/reporting` reads views owned by the sync database, in its own changelog folder | Keeps the reporting lane out of the ingest lane's files. |
| Shared cloud plumbing (router, `withTenant`, K2 verifier, Lambda wrapper) | Copied from TENANT_ADMIN after E2 into both new repos | Pattern note: this code now exists in three repos and will exist in five. Promoting it to the shared-file set or a package is recommended after Phase 2, not now (YAGNI, and E2 still changes it). |

## Gates and defaults for open blockers

Every spec in this job takes the default below without asking. "Gated" means a change may be built and merged against the default, but something later cannot happen until the evidence exists.

| Blocker | Default assumed | What it unblocks now | What stays gated and the evidence | If the answer differs |
|---|---|---|---|---|
| Q7 hardware list | Minimum labelled assumption: ESC/POS thermal receipt printer, keyboard-wedge barcode scanner, cash drawer opened through the printer, scale as a `ScalePort` returning a weight (price-embedded barcodes work with no scale), card payment on an external terminal recorded as a tender (reference text only, no integration, no card data). | P01 to P25 against `device-ports` fakes. Receipts render to a byte stream behind `PrinterPort`. | P22 and the pilot. Evidence: Q7 answered. | New adapter behind an existing port. No spec rewrite. |
| PoC-4 peripherals in the shell | Phase 2 builds shell-agnostic code and runs in browser and Capacitor Android with fakes. Desktop shell not chosen (OQ-14). Ionic components used only if `@ionic/angular` installs on Angular 21 in the E3 spike; otherwise Capacitor plus Tailwind components and the decision is recorded. | Everything except P22. Speed tests run in the browser on the reference machine and are labelled so. | P22, criterion 8 on the reference terminal, 200-repetition peripheral cycles. Evidence: PoC-4 report. | Change shell (H2 to H4 of doc 3 section 10.2) or add a local agent. Only P22 and the app packaging change. |
| PoC-8 SQLite on terminal | `LocalStore` port plus the repository conformance suite. Test and development adapter: SQLite in Node (WAL, `synchronous=FULL`), unencrypted. Android adapter: SQLCipher through the Capacitor SQLite plugin, key from the Android keystore. Desktop: encrypted adapter after PoC-4. The crash test is a killed child process during a write. | P02 and everything above it. | The pilot. Evidence: PoC-8 report on Android and on the desktop shell (encrypted store opens, killed write recovers, key not found in a file scan). | A different encrypted embedded store behind the port; conformance suite proves it. |
| PoC-3 key custody and SHA-1 in managed keys | Envelope encryption: the managed key service wraps a data key, the certificate and CAF private keys are decrypted into function memory for the call (RK10, recorded as an accepted risk). `KeyCustody` port with two adapters: software-sealed (branch server) and envelope-KMS (cloud). A managed-key signer adapter is added only if the PoC passes. | M05, M06, M07, M12. | G0-C. Evidence: PoC-3 report, and a signature from the chosen custody verified against the bridge vectors. | Add the managed signer adapter. Core unchanged. |
| PoC-1 and PoC-6 hardware, OQ-19 | PostgreSQL on the branch server (D-5). TPM substitute: software-sealed key with a stricter lease (7 days) and stronger audit, the third option of doc 3 section 9.7. | M05, M06, M08 in Docker. | Branch server rollout (Phase 3), G0-C. Evidence: 20 power-cut run, promotion test report. | SQLite adapter for single-server stores. Substitute option change. |
| OQ-2, OQ-3, OQ-4 (tax statements) | The user's round 3 statements are the accepted answer: local signing allowed, documents regularised within about one month, a CAF can be split between instances. All remain UNCONFIRMED against the SII and are tagged so in every spec. Fallback already designed: cloud-only signing configuration (the branch server becomes a relay). G0-B is treated as open for construction in certification mode only. | All of Phase 2S construction. | G0-C. Phase 2G.1 and 2G.5 produce the source. Production issuance blocked by M12's environment guard. | Switch signing location by configuration (RK1). |
| OQ-5, OQ-17 correction path | ADR-007 layers as written. AN-1 and AN-2 are data of the Chile correction policy; the fiscal administrator picks. Legal form UNCONFIRMED. | M10. | 2G.6 accountant review. | Change the policy data. |
| N2 contingency | Removed by the user's decision. With no MFL reachable (local, standby and cloud all unavailable) no document is issued and the sale is blocked: the cart can be suspended and completed when an instance is reachable. M-4 fail-closed on in-doubt stays a tenant option. The MFL never emits level N2. K9 `signingLevel` keeps the value `N2` in its schema (no K9 change) and no test may rely on it. | M11 is N0 and N1 only. | Nothing. | If the user brings N2 back it is a new change. |
| Sale without a document | Default: blocked (user round 3: "defaults to: sale blocked"). | P07, P10. | Q9 is answered by this. | Policy flag per tenant is not built. |
| Mexico | Not in scope. No code. The plug-in interface (E7) is the only provision. | M02 keeps Chile as the single implementation. | Phase 4. | Not applicable. |
| OQ-6 certificate copies on several servers | Customer supplies the certificate (round 3). The design delivers copies to branch servers and the cloud (D8). UNCONFIRMED against the issuer's terms. | M12. | G0-C. | Different custody design. |
| OQ-16, Q8 targets | Reference sizing 24 terminals (4 stores x 6). Signing latency p95 target: 500 ms local and 1,500 ms cloud as labelled placeholders, set as configuration of the acceptance run, not as requirements. Scan-to-line target 150 ms as a labelled placeholder. | PoC-5 style load test in P23. | Criterion 8 final numbers. | Change the numbers in one file. |
| OQ-20 PIN | Keep the decision (PIN alone). TENANT_ADMIN already rate-limits, locks and binds the store. The branch server sends `expected_store_id`. Administrator approval (M11 of the registry) off. | P04. | None. | Add a store code to the screen. |
| OQ-21 issuer | ADMIN issues the device credential (D-4). | E1. | None. | Port stays. |
| OQ-22 gateway owner | POS `services/gateway`. | P16. | None. | Move the service. |
| OQ-23 20 second target | Test: every terminal in the measurement population meets 20 s. Production objective: set after the P23 report. | P23. | Production objective. | Configuration. |
| OQ-14 desktop shell | Not chosen. Browser and Android first. | All. | P22. | Gated. |
| Serverless `nodejs22.x` schema warning | Keep `nodejs22.x` and accept the warning (Phase 1 QA item 3), recorded in E0. | All services. | A sandbox `serverless deploy` before any non-local stage. | One parameter to `nodejs20.x`. |
| Branch server as non-Lambda | Allowed, with the same handler functions behind `node:http` (D-1). | P15, P17, M06. | None. | Ask the user if a Lambda-only rule is meant. |
| Q12 card data and residency | No card data stored. Region not decided. | P10. | Region choice before real deployment. | Not applicable. |

Spec updates this job requires (AGENTS.md section 7: documents first). Collect them in `factory/jobs/027-phase2-pos-and-signing/doc-updates.md` and apply them in one orchestrator commit before any build starts:
1. `04-roadmap.md` 2S.9: N0 and N1 only; acceptance criterion 7 of section 7 rewritten to "no instance reachable means no document and the sale is blocked".
2. `02-technical-architecture.md` 7.8 (remove N2 and the N2 rows of 7.5 and ADR-007 M-4 wording), 6.4 (downstream hop: terminals pull K4 from the master directly), 3.4 K9 note on `N2`, 2.3 (legal entity in fiscal-config).
3. `04-roadmap.md` 0.14 (`dte-bridge-invocation.consumers`), 2.9 (port plus plug-in interfaces and conformance suite), section 6.1 table with the changes above.
4. `answers.md`: add a round 7 with the decisions of this job once the user accepts them.

## Risks

Ordered by severity. "Guard" names the test, where it lives, and the wave that builds it.

| # | Risk | What breaks, under what input | Guard |
|---|---|---|---|
| R-1 | Folio duplication across MFL instances | Two instances assign the same number: overlapping leases, a restore that moves the counter back, a standby that continues the primary's counter, a lease edited by hand. The bridge answers `DUPLICATE_FOLIO` for a second claim under a different correlation id, but only after signing. | (a) `numbering` property test: any set of non-overlapping leases never yields a duplicate; a deliberately overlapping set must fail the test (mutation case in the suite). (b) Database constraints in the central ledger: unique (legal entity, document type, number) and a check `number between lease_lo and lease_hi` per instance. (c) `mfl-core` one-transaction test: process killed at 100 random points leaves counter, document and outbox row all present or all absent (M05). (d) 50,000-request run over local, standby and cloud with concurrent terminals, zero duplicates and every number inside its lease (M08, P23). (e) Restore test: after restore the instance refuses to sign until the lease is renewed (M06). |
| R-2 | One sale, two legal documents after failover (in-doubt resend) | Primary commits then loses the response; terminal resends to the cloud instance; both documents reach the bridge (cases b, d, e of doc 3 section 7.6.1). | Fault-matrix suite in MFL `services/outbox` (M10) and POS `fiscal-client` (P25): drop the response after commit, slow primary, lagging promoted standby, registry unreachable. Each case must end with exactly one active document per sale key and a recorded pair or annulment. Includes the "unchecked in doubt" mark when the registry is down and the fail-closed tenant option. Sale-derived signing key test: the same sale key on the same instance returns the same document and number (L3). |
| R-3 | Exactly-once sales broken | Replayed batch, terminal killed mid-upload, restored or cloned terminal, UUID reuse. Revenue counted twice or a sale lost. | `sync-core` conformance suite implements the six-row acceptance table of doc 3 section 6.3 and runs against the in-memory server (E5), branch ingest (P15) and cloud ingest (P12). Chaos transport (drop, duplicate, reorder, kill at every await) over 200 scripted offline sales ends with exactly 200 records at each hop (P14, P23 criterion 1 and 2). UUID mismatch and high-water-mark restore cases raise the alert. Local transaction test: sequence and sale record are created together; completing a completed sale fails (L2). |
| R-4 | Version skew | Terminal N, branch server N-1, cloud N+1 across sync-v1, K4 schema, K9 schema, fiscal-port and the domain library. A mismatch makes a lane unable to sell or sign. | `tests/skew/` matrix in P23 using the contract fixtures of both sides: each contract negotiates (K4 `X-Feed-Max-Schema-Version` and 426, K9 `negotiateSchemaVersion`, `apiVersion` in sync-v1 and fiscal-port). Out-of-window nodes keep selling and signing locally and show "update required". Domain vectors N-1 run in CI of both repos. |
| R-5 | Key material on a terminal or in a log | The terminal gets a key through a dependency or a log line. | POS dependency test: the POS dependency graph contains no `signing-cl`, `node-forge` or `xml-crypto` in `apps/terminal` or `packages/fiscal-client`. Image scan of the terminal bundle and a memory scan after a signing run find no PEM or CAF content (M05, P24). Log scan tests in every service. |
| R-6 | Device credential lifetime and revocation | A revoked terminal keeps pulling K4 and sending heartbeats until its token expires. | Short access tokens (D-4). Test in E1: after revoke, the exchange fails and an access token is unusable after its expiry. The token lifetime is the stated bound, reported in the E1 spec. |
| R-7 | 20 second price propagation missed | Hint lost, branch server slow, poll interval too long. | Acceptance criterion 11 run in P23 for a store with a branch server and 6 terminals and a store without one, plus the hint-down run that derives the poll interval. Report p50, p95, maximum and the excluded counts. |
| R-8 | SHA-1 profile drift or wrong signature | `signing-cl` signs differently from the bridge. | Vectors and `check-bridge-parity.sh` (D-2). Acceptance criterion 10 of Phase 2S. |
| R-9 | Terminal database loss | Unsynced sales lost. | Early upload to the branch server before the cloud (E5 ordering rule), queue age alert in K9, crash tests in P02, till reconciliation view (P19). |
| R-10 | Rounding mismatch between displayed total and document total | A document is signed with a different total. | Test over 1,000 generated baskets: the total from `pos-core` equals the total the port derives; a mismatch blocks the document (P01, P10, criterion 4). The test signer checks the five arithmetic equalities of the totals without a domain library (S-1 review, A-2); POS compares its own total, computed with the vendored domain library, with the `document.totals` echoed by the port. |
| R-11 | Phase 1 cost code on terminals, or costs in the feed | `cost` module bundled into the terminal. | Lint rule and bundle test (D-3 rule 4). K4 consumer expectations fixture lists no cost field. |
| R-12 | Shared code drift across five repos | Router, `withTenant`, verifiers diverge (three copies today). | Copy from TENANT_ADMIN after E2, header comment naming the source, and a follow-up proposal (section "Placement"). Not a Phase 2 gate. |
| R-13 | Ionic or Capacitor not installable on Angular 21 | Terminal scaffold blocked. | Spike task in E3 with a recorded fallback (Capacitor plus Tailwind). |
| R-14 | Docker memory | More than two PostgreSQL lanes, Liquibase JVMs and Playwright together exceed 6 GB. | Lane budget in `parallel-plan.md`. |
| R-15 | Branch server compromise (T-1) | Fraudulent documents with a valid key. | Limits per credential, lease expiry, audit chain copied to the cloud (M05, M06, M12). Hardware proof still needed for G0-C. |

## Notes for the spec writer

1. Contract first. Specs for E1, E4, E5, E7 and E7b are written first and reviewed alone, because five lanes depend on them. Every other spec cites them by file and does not restate them.
2. Every spec marks tax-authority statements UNCONFIRMED (OQ-2, OQ-3, OQ-4, OQ-17) and says the fallback. No spec invents a regulator rule. The submission deadline (2G.5) is a configurable value with a metric on the age of the oldest unsent document, not a rule.
3. Idempotency key and signing key: the signing request key is derived from the sale key `(terminal id, sequence, UUID)` by a pure function in `pos-core`; M05 only stores and compares it.
4. A document issued in certification mode must never be marked production (2G criterion 5). The environment is an explicit field of every signing and dispatch call and has no default (bridge rule). The switch is a dated, audited action by a named person (M12).
5. No operation of any instance exports a certificate or key. The terminal never calls the bridge. The branch server never calls the bridge.
6. Money and quantities are decimal strings (vendored library). Timestamps are ISO 8601 UTC with milliseconds. The instance time wins over the terminal time for documents.
7. Every table task in a cloud service has three parts (failing DB test, Liquibase changeset from the tenant-table template, harness registration), as in Phase 1. Terminal store tables are SQLite migrations and are covered by the repository conformance suite instead.
8. `tasks.md` of every change includes the mandatory steps of `docs/openspec-tasks-mandatory-steps.md`. Playwright steps are written but executed in P23 and by the web changes (no lane runs Playwright in parallel).
9. Security rules to carry into every spec: parameterized queries, secrets from SSM or env (never in source), JWKS over https only with timeout and size cap, `typ` and `iss` checked, no full request bodies in logs, `package.patterns` allow-list `dist/src/**` (the MAESTRA L-4 finding), DB ports bound to `127.0.0.1`.
10. The Angular apps follow the repo conventions: standalone components, signals, Tailwind v4, Vitest, es-CL and en catalogues, loading states, visible errors with retry, disabled buttons during requests (the `uxRules` of the manifest).
11. `complianceDomain` in the manifest is still `TODO`. Reviewers have no compliance text for Phase 2. Fill it before the review step (suggested content: Chilean tax document rules are UNCONFIRMED, folios are never reused, keys never leave custody, audit is append-only and hash-chained).
12. Open questions to carry into specs as numbered items: OQ-P2-1 branch server not a Lambda (default allowed); OQ-P2-2 replaced by OQ-E1-11 (LAN token grace, default 86,400 s) and OQ-E1-12 (how the server certificate pin reaches the terminal), because there is no LAN certificate; OQ-P2-3 hint source by head polling versus a master notice; OQ-P2-4 operator directory without UI; OQ-P2-5 Ionic on Angular 21; OQ-P2-6 token lifetime of the device access token; OQ-P2-7 whether the master's `terminal_sync_status` is retired.
