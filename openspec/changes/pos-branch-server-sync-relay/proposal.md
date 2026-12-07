# POS branch server sync relay (P15): LAN API, TLS with a pinned certificate, K2 authentication, upload relay, K4 relay, recall claim

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P15 of `architecture.md`. Roadmap increment 2.4 (store half of "sync up" and of "sync down"). S-2 group B. Round 7: the branch server is a Docker image with Node.js and Express, not a Lambda.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.4.
- **Wave**: 3, lane L10, first change of the lane (order P15, P17).
- **Depends on**: E5 (contract and suite), P12 (`packages/sync-store-pg`, `packages/cloud-kit`, the shared HTTP handlers, merged before wave 3), P05 (operator snapshot and device revocation routes of the cloud). `architecture.md` also lists P03 `pos-sync-replica-client`: this change does not import `packages/replica-client` (finding F-3), it uses the vendored K4 copy only.
- **Depended on by**: P17 (same lane, builds on this service), P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-sync-upload-contract` (E5): all of it. Routes 1 to 9 at role `BRANCH`, `CallerContext`, answers, ack levels, status query, high-water mark, gaps, recall claim (D12), relay rule ("keys and bodies unchanged"), retry classes and backoff constants (D10), `runSyncConformance` with `role: 'BRANCH'` and the hook `drainRelay`.
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D3 (device key, exchange proof), D5 (token claims), D6 (exchange route), D7 (revocation bound), D13 (LAN model: K2 token plus `X-Device-Proof`, server-only TLS with a pinned certificate, `LAN_TOKEN_GRACE_SECONDS`, no client certificate; item 6, S-1 amendment A-1: every LAN server verifies a proof with a **registered** device public key, the branch server route `PUT /lan/v1/device-keys/self` with body `{devicePublicKey}`, 422 `DEVICE_KEY_MISMATCH`, uniform 401 with internal reason `KEY_UNKNOWN` when no key is held), fixtures `vendor/k2/` (the POS copy of ADMIN `contracts/k2` made by the orchestrator at the end of wave 0, A-20; never created here), `device-lan-proof.v1.schema.json` and its example.
  - `openspec/changes/pos-terminal-scaffold` (E3): `services/branch-server` shell (`server.ts`, `main.ts`, `config.ts`, `http/neutral.ts`, `extensions/index.ts`, Dockerfile), the requirement that the shell has no client-certificate option, `vendor/k4` (schema, canonical function, mock client), port `BRANCH_SERVER_PORT` 3303, ownership of `services/branch-server/**` by lane L10, `docker/initdb` (`pos_branch`, `pos_branch_app`), the Liquibase master `services/branch-server/db/changelog/db.changelog-master.yaml` and `ranges.json` (A-21: folders `core` 0001 to 0199 and `relay` 0200 to 0299), the root scripts `db:migrate` (covers `pos_branch`) and `check:service-changelogs` (covers `services/branch-server`), and `jose` installed for `services/branch-server` (A-22 d).
  - `openspec/changes/pos-terminal-store-contract` (E4): `UploadEntry` names only (the terminal side), `canonicalJson`.
  - `openspec/changes/pos-terminal-enrolment-and-identity` (P04): only the names `registerLanKey` and `recoverLanAuth` of `@cc-suit/pos-core` identity, which the terminal clients call against the route of this change (A-2); this change imports no terminal code.
  - `openspec/changes/pos-sync-upload-contract` (E5) amendment A-12: the `SALE` body root member `kind` is `SALE` or `RETURN`; the receiver of P12 rejects any other value with `BODY_KIND_INVALID` (so also at the branch, quarantine string `BRANCH:BODY_KIND_INVALID`), and the relay carries the body, so also `kind`, byte for byte.
  - `openspec/changes/pos-cloud-operator-directory` (P05, same job, earlier wave): routes `GET /pos/v1/stores/{storeId}/operator-snapshot` and `.../device-revocations`.
  - Provider code on `main`, read only: `../CC_SUIT_MAESTRA/contracts/k4/` (README apply rules, `feed.v1.schema.json`, fixtures), `../CC_SUIT_MAESTRA/src/http/feed/routes.ts` (the three store routes the relay mirrors), `../CC_SUIT_TENANT_ADMIN/contracts/k9/` (only so the config has names; the heartbeat relay is P17).
- **Owned paths** (lane L10, `parallel-plan.md` section 6): `services/branch-server/**`. Including `src/main.ts` and `src/config.ts` (the TLS switch and new variables), `src/extensions/**`, `db/changelog/**`, `Dockerfile`, tests. `src/server.ts` and `src/http/neutral.ts` stay byte-identical to E3.

## Why

The branch server is the store's edge: terminals sell offline against it, upload to it first (ack level 1, risk R-9), pull the catalogue from it, and it carries everything to and from the cloud. It is also the first network-facing component on store hardware, so its authentication model (E1 D13) has to be real: server-only TLS pinned by the terminal, the K2 token, and a proof with the device key. Nothing in the repository serves any of this today.

## What Changes

- **LAN transport and authentication**: TLS server certificate with a printed SPKI pin, the verifier of E1 D13, the device key registration route of E1 D13 item 6 (A-1), the revocation list, uniform 401, `LAN_TOKEN_GRACE_SECONDS`. No client certificate.
- **Ingest and recall at the branch**: the sync-v1 routes 1 to 9 over PostgreSQL (`pos_branch`), reusing the receiver and handlers of P12 in role `BRANCH`, the recall claim, the high-water mark that also asks the cloud.
- **Cloud relay**: relay queue in the ingest transaction, ordered sender with the E5 retry classes, gap-confirmation relay, status answers that report cloud acknowledgement or cloud rejection, the branch identity and token manager.
- **Feed and config relay**: K4 pages fetched, hash-verified and served verbatim from a page cache; operator snapshot and device revocation list pulled from the cloud.
- **Database**: the folders `core` (the shared ingest DDL copy, 4 files) and `relay` (the 11 own tables for relay, feed, claims, LAN and config) of the master that E3 created; migrations and the changelog check run through the root scripts (A-21), this change adds no script for them.

No hint, heartbeat or socket (P17), no terminal code, no MFL local instance, no production bundle (compose, updater: Phase 3).

## Capabilities

### New Capabilities

- `branch-lan-security`: TLS and pin, caller authentication, device keys, revocation, grace, uniform errors.
- `branch-ingest-and-recall`: the LAN sync routes, ack levels at the branch, recall claim, high-water mark.
- `branch-cloud-relay`: relay queue and sender, confirmations, identity and token manager, cloud outcomes.
- `branch-feed-and-config-relay`: K4 page cache and puller, operator snapshot and revocation list relay.
- `branch-server-database`: tables, ranges, parity of the shared DDL, isolation, migrations.

### Modified Capabilities

None.

## Impact

- `services/branch-server/package.json` gains dependencies `pg` (inside `src/db/` only per the E3 import rule) and uses `ajv` (already in the root) and `jose` (installed by E3, A-22 d: ES256 compact verification and RFC 7638 thumbprints of the LAN proof); `ws` is NOT needed here (P17). The lockfile is the orchestrator's.
- The Dockerfile runtime stage gains no tool; certificates and the identity file are mounted at run time and never copied into an image or committed.
- `scripts/check-image` of E3 keeps working: without TLS variables only `/healthz` answers on plain HTTP (design D1).
- Tax and SII statements: none. The branch server never signs and never calls the bridge.

## Open questions and findings (defaults in `design.md`)

OQ-P15-1 K4 page cache instead of a regenerated replica; OQ-P15-2 TLS mode defaults; OQ-P15-3 device key registration route (resolved by A-1); OQ-P15-4 cloud mark in the high-water answer; OQ-P15-5 page retention; OQ-P15-6 migrations on the appliance. Findings F-2, F-3, F-4, F-6, F-8 and F-9: the architecture's replica wording versus K4 page integrity, P03 dependency, the LAN base URL missing in the terminal credential record, P12 amendments, identity delivery, the `htu` form. The former F-1 (no key source for the LAN proof), F-5 (root migrate and changelog scripts) and F-7 (K2 fixture copy path) are resolved by S-1 amendments A-1, A-21 and A-20.
