# MFL scaffold (E6): workspaces, instance ports, service stubs, fiscal console shell, lane and key guards

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E6 of `architecture.md`. Roadmap increment 2S base. S-1 part 2 (written after E7, E1, E4 and in parallel with E5 and E7b).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`). The repo holds one commit (README only).
- **Roadmap increment**: 2S base. It is the Phase A skeleton of lane 0B in `parallel-plan.md` section 3.2.
- **Wave**: 0, first change of lane 0B (order E6, E7, E7b).
- **Depends on**: none. The `CC_SUIT_MFL` repository must exist empty on `main` (architecture.md, "Scope"; round 7 of `answers.md` says it does).
- **Depended on by**: E7 `pos-mfl-fiscal-port` (fills `packages/fiscal-port` and `packages/test-signer`), E7b `pos-mfl-admin-api-contracts` (fills `services/*/openapi/`), and through them M01 to M13 and the POS vendor copy of the fiscal port.
- **Frozen inputs** (consumed, never edited here):
  - Provider repos on `main`: `../CC_SUIT_MAESTRA` (shared set; Node and drift script patterns), `../CC_SUIT_TENANT_ADMIN` (`web/` source of `core/`, `shared/ui/`, `scripts/{apply-csp,csp,check-build,check-i18n,check-sources}.mjs`, `web/core-manifest.sha256`), `../CC_SUIT_ADMIN` and `../CC_SUIT_TENANT_ADMIN` (shared-drift siblings).
  - S-1 change `pos-mfl-fiscal-port` (E7, `openspec/changes/pos-mfl-fiscal-port/`): this change creates the empty `packages/fiscal-port` and `packages/test-signer` stubs and the key-boundary guard that E7's export script calls. It defines no port content. Its `design.md` section D9 type names (`Lease`, `DocumentKind`, `KeyAccess`) are mirrored structurally by the instance ports; a parity test is un-skipped when E7 lands (design D4).
  - S-1 change `pos-device-credential-k2-extension` (E1, `openspec/changes/pos-device-credential-k2-extension/`): referenced by name only. Nothing in this change reads a credential or a claim. The only fact used is that `mfl-fiscal-config` is a service caller of the issuer for `node_type: branch_server` (E1 design D4), which sets the name of the service `fiscal-config`.
  - POS counterpart `openspec/changes/pos-terminal-scaffold/` (E3): this change mirrors its conventions (workspaces, shared files, ports file, project name, slot script, Liquibase masters with ranges, ownership file, verify chain). It differs only where MFL differs (Section "What differs from E3" in `design.md`).
- **Owned paths** (lane 0B, `parallel-plan.md` section 6): everything at the repo root, `packages/fiscal-port/**` and `packages/test-signer/**` (stubs only here), `packages/mfl-core/src/ports/**`, `services/*/openapi/**` (empty folders and the lint script here), all stubs including the extension folders, the `web/` shell, `scripts/**`, `.githooks/**`, `docs/**` (skeleton), `ownership.json`. Later changes of lanes L3 to L16 own the sub-paths of their own rows.

## Why

Phase 2S builds 13 MFL changes in up to four lanes at once (`parallel-plan.md` section 4). Job 025 showed that lanes conflict on the files nobody pre-created: the root manifest, the lockfile, the route table, the i18n catalogues, the DI composition and the changelog masters. The MFL has two extra reasons to build the skeleton once and to guard it:

1. **It holds key material.** `architecture.md` D-1 gives the MFL its own repo so that "terminals hold no key" is structural. That is only true if a test proves that nothing shipped to POS (the vendored `fiscal-port` and `test-signer`, risk R-5) can reach `signing-cl`, `node-forge`, `xml-crypto`, a key store type or a key file. This change builds that guard and the image scan.
2. **It is the critical path** (plan section 4: E6, E7, M04, M05, M06, M07, M09, M10, M12). A weak skeleton here costs the longest chain in the job.

It also records the round 7 decisions as structure: the local instance is a Docker image with Node.js and Express (not the bare `node:http` adapter of `architecture.md` D-1), every cloud service is Serverless Framework `^3.40.0` with `nodejs22.x`, and the fiscal console is Angular 21.

## What Changes

- **Workspaces monorepo** `cc-suit-mfl`: root `package.json` with globs `packages/*` and `services/*`, Node 22, npm 10.9, one lockfile with every stub, `tsconfig.base.json` with every `@cc-suit/*` alias, 29 fixed npm script names, strict TypeScript, ESLint boundaries, secret scan, commit hooks, `CLAUDE.md`. `web/` is not a workspace (it has its own lockfile, like the three consoles).
- **Stubs**: seven packages (`fiscal-port`, `test-signer`, `signing-cl`, `numbering`, `mfl-core`, `country-cl`, `cloud-kit`) and four services (`fiscal-config`, `local-instance`, `cloud-instance`, `outbox`), each with `package.json`, `tsconfig.json`, `jest.config.cjs`, `README.md` and an empty barrel. `mfl-core` has its seven area folders behind one root barrel.
- **Instance ports** in `packages/mfl-core/src/ports/`: `SigningStore`, `KeyCustody`, `Clock`, `Signer`, `Submitter`, `RegistryClient`, an `ExtensionHost`, the transport-neutral handler type, an in-memory fake for each, and the `SigningStore` conformance suite (16 numbered cases: atomic counter, one-transaction semantics, lease bounds, key uniqueness, audit chain).
- **Service stubs and extension folders**: `services/local-instance` as an Express app in a Docker image (`/healthz`, port by variable, non-root); `services/{fiscal-config,cloud-instance,outbox}` as Serverless v3 stubs; `src/extensions/{standby,registry-client,provisioning}` for the local instance and `src/extensions/{registry-check,provisioning}` for the cloud instance, composed by a server file that does not change after M06; `services/*/openapi/` folders and a generic OpenAPI lint script (valid document, forbidden key-bearing property names, error envelope present).
- **Fiscal console shell** `web/`: Angular 21 standalone, signals, Tailwind v4, Vitest `~4.0.18`, route stubs for nine areas, i18n catalogues with one empty key per area, CSP at build time, `core/` and `shared/ui/` copied from `CC_SUIT_TENANT_ADMIN/web` with a one-way drift check against that sibling only.
- **Shared files and drift**: shared set copied byte-identical from `CC_SUIT_MAESTRA`, `check-shared-drift.sh` exits 0 against the three Phase 1 repos.
- **K1 and K2 vendor copies (S-1 amendment A-20, MFL part)**: this change creates `vendor/k2/` (source `../CC_SUIT_ADMIN` `contracts/k2/**` at tag `k2-device-v1.0.0`) and `vendor/k1/` (source `../CC_SUIT_ADMIN` `contracts/k1/**`, the tenant lifecycle events; the path exists on ADMIN `main`, checked on 2026-12-04), each with a `PENDING` marker and an empty `VENDOR_MANIFEST.sha256`, and `scripts/check-vendor-drift.sh` with one entry per folder (root script `check:vendor-drift`, 29th script, one verify step). **The mechanism is E6's**: the statement in change M03 that M03 adds the copy mechanism is superseded by this amendment (M03 is not edited). The orchestrator makes the copy commit at the **end of wave 0, after E1 (`pos-device-credential-k2-extension`) merges** (gate W0); lanes never create or edit these folders. The path `contracts/consumed/k2/` is not used in MFL: every consumer reads `vendor/k2/` and `vendor/k1/`.
- **Lane guard**: `ownership.json` generated from `parallel-plan.md` section 6 (MFL table) and `scripts/check-lane-ownership.mjs <lane>`.
- **Key and dependency guard**: `scripts/check-no-key-deps.mjs` fails when `packages/fiscal-port` or `packages/test-signer` (the two packages copied to POS) reach `@cc-suit/mfl-signing-cl`, `@cc-suit/country-cl`, `@cc-suit/mfl-core`, `@cc-suit/numbering`, `node-forge`, `xml-crypto` and the other banned names, or contain a key-material marker; ESLint boundaries limit who may import `signing-cl`; the image check scans for key material.
- **Docker environment**: `compose.yaml` (PostgreSQL 16, PgBouncer, Liquibase with a memory cap, local instance profile), per-worktree `COMPOSE_PROJECT_NAME`, ports through environment variables bound to `127.0.0.1`, `scripts/with-docker-slot.sh` identical to the POS copy, role bootstrap, Liquibase masters per service with reserved number ranges.
- **Verify script**: `npm run verify` (19 steps) and `verify:fast` (15 steps, no Docker).

No product behaviour is written. The only code is tooling, stubs, the in-memory fakes of the instance ports and the conformance suite that proves them.

## Capabilities

### New Capabilities

- `mfl-workspace-monorepo`: workspaces, stubs, paths, lockfile policy, scripts, strictness, shared files, `CLAUDE.md`, verify.
- `mfl-instance-ports`: the six instance ports, the extension host, the neutral handler, fakes, the `SigningStore` conformance suite.
- `mfl-service-stubs`: the Express local-instance image, the three Serverless stubs, the extension folders, the OpenAPI folders and lint.
- `mfl-console-shell`: the Angular 21 console shell, routes, i18n, CSP, one-way core drift.
- `mfl-docker-environment`: compose, ports, project name, slots, roles, Liquibase masters, memory budget.
- `mfl-lane-ownership-check`: `ownership.json` and the check script.
- `mfl-drift-and-key-guard`: shared drift, the K1 and K2 vendor copies and their drift script (A-20), the key-boundary guard, import boundaries, image and artifact scans.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. No provider repo changes.
- `check-shared-drift.sh` in the three Phase 1 repos lists only the three Phase 1 siblings. POS and MFL are added to those lists by change E8 in wave 5. Until then the MFL check passes explicit sibling arguments and nothing in the Phase 1 repos changes.
- Adds a one-sided dependency on the sibling checkouts for drift checks (warning when absent, error in the acceptance mode).
- Reports to the S-1 reviewer (not added here): the gaps found in the ownership table and one scope question on the E7 route rule, listed in `design.md` "Findings for the S-1 reviewer".

## Open questions (defaults taken, see `design.md` section "Open questions")

OQ-E6-1 service directory name `outbox` (closed); OQ-E6-2 `web/` outside the workspaces; OQ-E6-3 ownership amendments (three, accepted and in `parallel-plan.md` section 6); OQ-E6-4 the shape of `KeyCustody`; OQ-E6-5 hooks of the extension host; OQ-E6-6 who may import `signing-cl`; OQ-E6-7 Liquibase memory cap; OQ-E6-8 Node image tag; OQ-E6-9 slot script origin (E3 or E6 first); OQ-E6-10 ninth console area `alerts`; OQ-E6-11 container `/healthz` against the product health route; OQ-E6-12 audit hash input form.
