# POS terminal scaffold (E3): workspaces, terminal shell, branch-server image, vendor copies, lane guards

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E3 of `architecture.md`. Roadmap increment 2.2 (base).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`). The repo holds one commit (README only).
- **Roadmap increment**: 2.2 base. It is the Phase A skeleton of lane 0A in `parallel-plan.md` section 3.1.
- **Wave**: 0, first change of lane 0A (order E3, E5, E4).
- **Depends on**: none.
- **Depended on by**: E4 `pos-terminal-store-contract`, E5 `pos-sync-upload-contract`, and through them every POS change (P01 to P25).
- **Frozen inputs** (consumed, never edited here):
  - Provider repos on `main`: `../CC_SUIT_MAESTRA` (shared set, `packages/domain/**`, `contracts/k4/**`, `tests/support/mock-terminal-client.ts`, `src/feed/canonical.ts`), `../CC_SUIT_TENANT_ADMIN` (`contracts/k9/**`, `test-support/k9/**`, `src/fleet-contract/**`, `contracts/k9/SHARED_MANIFEST.sha256`), `../CC_SUIT_ADMIN` and `../CC_SUIT_TENANT_ADMIN` (shared-drift siblings).
  - S-1 change `pos-mfl-fiscal-port` (E7, repo `CC_SUIT_MFL`, `packages/fiscal-port/**` and `packages/test-signer/**`): copied into `vendor/fiscal-port/` after its tag `fiscal-port-v1.0.0`. This change builds the folder, the manifest and the check; it does not define any fiscal port content.
  - S-1 change `pos-device-credential-k2-extension` (E1): referenced only by name. Nothing in this change reads a credential or a claim. Its K2 fixtures (`../CC_SUIT_ADMIN` `contracts/k2/**` at tag `k2-device-v1.0.0`) go to `vendor/k2/` by the orchestrator copy commit at the end of wave 0 (A-20); this change creates only the pending folder.
- **Owned paths** (lane 0A, `parallel-plan.md` section 6): everything at the repo root, `apps/terminal/**` (shell, `core/`, `shared/ui/`, routes, providers, i18n skeleton), every package and service stub, `vendor/**`, `scripts/**`, `.githooks/**`, `docs/**` (skeleton), `ownership.json`. E4 and E5 own the sub-paths named in their own changes; this change creates only the empty stubs of those paths.

## Why

Phase 2 builds 25 POS changes in up to four parallel lanes (`parallel-plan.md` section 1). Job 025 showed that
lanes conflict on the files nobody pre-created: the root manifest, the lockfile, the route table, the i18n
files, the DI providers and the changelog masters. A weak skeleton recreates exactly the conflicts the plan
avoids (plan section 9, first risk). This change builds the skeleton once, serially, so that a lane edits only
files inside its own paths, and proves that with a script that fails any diff outside them.

It also settles four decisions the later changes depend on:

1. The Angular 21 terminal can use Ionic components only if `@ionic/angular` installs and builds on Angular 21
   (risk R-13). A time-boxed spike decides; the fallback (Capacitor plus Tailwind components) is written in
   advance so no lane waits.
2. The branch server is a Docker image running Node.js and Express (round 7), not a Lambda and not the bare
   `node:http` adapter that `architecture.md` D-1 assumed. Round 7 wins over `architecture.md`.
3. The domain library, K4, K9 and the fiscal port are consumed by copy with hash manifests and drift checks,
   so no lane touches provider code (D-3).
4. The terminals hold no key: a dependency test fails if a signing library enters the POS dependency graph (R-5).

## What Changes

- **Workspaces monorepo** `cc-suit-pos`: root `package.json` with `apps/*`, `packages/*`, `services/*`, Node 22, npm 10.9, one lockfile with every stub, `tsconfig.base.json` with every `@cc-suit/*` alias, fixed npm script names, strict TypeScript, ESLint boundaries, secret scan, commit hooks, `CLAUDE.md`.
- **Stubs** for every package and service of `architecture.md` D-1 (`pos-core` with its eleven area folders, `store-ports`, `store-sqlite`, `replica-client`, `sync-core`, `sync-store-pg`, `fiscal-client`, `device-ports`, `cloud-kit`, `services/{sync,gateway,reporting,branch-server}`), each with `package.json`, `tsconfig.json`, `jest.config.cjs` and an empty barrel.
- **Terminal app** `apps/terminal`: Angular 21 standalone, signals, Tailwind v4, Vitest `~4.0.18`, Capacitor, es-CL and en catalogues with one empty key per feature, lazy routes for ten features, a provider merge point, the `STATUS_SLOT` multi-token, CSP applied at build time, and the **Ionic spike** with a recorded decision and fallback.
- **Branch server image** `services/branch-server`: Express app on Node 22, `Dockerfile`, `GET /healthz`, port by environment variable, non-root user, image test.
- **Vendor folders** `vendor/{pos-domain,k4,k9,fiscal-port,k2}` (5; `fiscal-port` and `k2` are created pending and filled by orchestrator copy commits: `k2` at the end of wave 0 after E1 merges, A-20) with per-file SHA-256 manifests, `scripts/check-vendor-drift.sh`, frozen-vector run in Node and in a bare `vm` context, the `cost` import ban and the terminal bundle test.
- **Lane guard**: `ownership.json` generated from `parallel-plan.md` section 6 (POS) and `scripts/check-lane-ownership.mjs <lane>`.
- **Docker environment**: `compose.yaml` (PostgreSQL 16, PgBouncer, Liquibase with a memory cap), per-worktree `COMPOSE_PROJECT_NAME`, ports through environment variables bound to `127.0.0.1`, `scripts/with-docker-slot.sh`, role bootstrap, Liquibase master changelogs with reserved number ranges for `services/sync`, `services/gateway` and `services/branch-server` (A-21; `db:migrate` over `pos_sync`, `pos_gateway`, `pos_branch`).
- **Shared files** copied byte-identical from `CC_SUIT_MAESTRA`, and `check-shared-drift.sh` exits 0 against the three Phase 1 repos.
- **Verify script**: `npm run verify` runs the whole chain, and `verify:fast` the part without Docker.

No product behaviour is written. The only code is tooling, stubs and test support.

## Capabilities

### New Capabilities

- `pos-workspace-monorepo`: workspaces, stubs, paths, lockfile policy, scripts, strictness, shared files, `CLAUDE.md`, verify.
- `terminal-app-shell`: Angular 21 and Capacitor shell, Ionic spike and fallback, routes, providers, status slots, i18n, CSP, bundle rules.
- `branch-server-image`: the Express container.
- `vendor-copies-and-drift`: vendor folders, manifests, drift check, vectors, banned imports and dependencies.
- `lane-ownership-check`: `ownership.json` and the check script.
- `local-docker-environment`: compose, ports, project name, slots, roles, changelog masters, memory budget.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. No provider repo changes.
- Adds the dependency test that the POS graph has no `signing-cl`, `node-forge` or `xml-crypto` (R-5).
- Adds a one-sided dependency on the sibling checkouts for drift checks (warning when absent, error in the acceptance mode).
- `check-shared-drift.sh` in the three Phase 1 repos lists only the three Phase 1 siblings. POS is listed there by change E8 in wave 5. Until then the POS check passes explicit sibling arguments, and nothing in the Phase 1 repos changes.

## S-1 amendments carried (S-3 pass, 2026-12-04; additive)

A-20 `vendor/k2/` pending folder, manifest source entry and drift scenarios (5 vendor folders); A-21 branch-server changelog master and `ranges.json`, `db:migrate` over 3 databases, `check:service-changelogs` over 3 services; A-22 route `''` to `enrolment`, `@noble/hashes` and `jose` in the known dependencies, `terminal:build` runs `npm run prebuild --workspaces --if-present` first; lane rows of `ownership.json` for A-10 and A-14 (L1 `format.ts` and vectors, L9 identity migrations 650 to 699 and `operator.sqlite.ts`, L8 without `payments/format.ts`).

## Open questions (defaults taken, see `design.md` section "Open questions")

OQ-E3-1 name of the ownership file; OQ-E3-2 Ionic outcome; OQ-E3-3 Liquibase memory cap; OQ-E3-4 neutral handler type; OQ-E3-5 slot script in the shared set; OQ-E3-6 POS-only `tsconfig.paths.json` and service changelog checker; OQ-E3-7 Node image tag; OQ-E3-8 Capacitor `appId`; OQ-E3-9 committing the `android/` project; OQ-E3-10 tree shaking of the vendored cost code.
