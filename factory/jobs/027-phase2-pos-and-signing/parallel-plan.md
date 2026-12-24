# Job 027 – parallel plan (specify and build)

Scope: the 48 changes of `architecture.md` (10 enabling, 25 POS, 13 MFL; P22 gated). Repos: `CC_SUIT_POS`, `CC_SUIT_MFL` (new), and the three Phase 1 repos for E0, E1, E2, E8 and P21. Ids (E0.., P01.., M01..) are those of `architecture.md`.
Style follows `factory/jobs/025-pos-master-catalogue-web/parallel-plan.md`: a serial Phase A creates the extension points, then lanes fan out, then a serial integration.

## 1. Machine and team limits

| Limit | Rule |
|---|---|
| Builders at once | At most 4 lanes (job 025 saw about threefold token and CPU use with three). |
| Docker | 6 GB. At most 2 lanes with a database at the same time, at most 3 PostgreSQL containers (the standby pair counts as one lane with two containers). One Postgres container per repo, started by the orchestrator at wave start with `COMPOSE_PROJECT_NAME=027-<repo>`. Lanes in the same repo use their own database name and roles inside that container (as lane C of job 025 did). |
| Docker slots | E3 and E6 each add an identical `scripts/with-docker-slot.sh` (takes a slot with `mkdir /tmp/cc-docker-slots/<n>`, n in 1 and 2, waits when both are taken, releases on exit). Every DB test run and every `db:migrate` goes through it, so a third lane that only needs the database for a short burst (a scaffold verify) cannot exceed two. |
| Liquibase | The `liquibase` service of each new compose file gets `mem_limit: 512m` and `LIQUIBASE_JAVA_OPTS=-Xmx256m` (proposal [U], measure in E3). The Phase 1 QA ran one repo at a time; two JVMs at once are the memory spike to avoid. |
| Jest | Lanes run `jest --maxWorkers=2`. Phase 1 root `verify` took 3.5 to 6 minutes per repo with defaults. |
| Playwright | No lane runs Playwright (job 025 rule 3). Playwright specs are written in lanes and run in wave 6 only. |
| Ports | POS Postgres 55435 and PgBouncer 56435. MFL Postgres 55436 and PgBouncer 56436. Standby pair of lane L13: 55437 and 55438. Dev servers: terminal 4203, fiscal console 4204, POS sync 3300, gateway 3301, reporting 3302, branch server 3303, MFL fiscal-config 3400, local instance 3401, cloud instance 3402, outbox 3403. In use already: 55432 to 55434, 56432 to 56434, 3100, 3200, 3209, 4201, 4202. Every lane checks `lsof -i :<port>` before start. Ports bind to `127.0.0.1` (review L-5). |
| Teardown | Each lane ends with `docker compose down -v` for its project, unless its brief says otherwise. |

## 2. Spec plan (specify in parallel)

Spec writing touches only `openspec/changes/<name>/`, so it parallelises well. Two rules keep it consistent: contracts are specified first, and documents are edited by one writer.

| Step | Specs | Writers | Gate to the next step |
|---|---|---|---|
| S-0 doc updates | `doc-updates.md` (4 items at the end of `architecture.md`), applied in one commit. Round 7 in `answers.md` after the user accepts the defaults. | 1 | User accepts the defaults in "Gates and defaults for open blockers" of `architecture.md` (or amends them). |
| S-1 frozen contracts, part 1 | E7, E1, E4 | 3 in parallel | `openspec validate --strict`. A review pass of the three together (names of ports, error codes, claims). |
| S-1 frozen contracts, part 2 | E5 (needs E4 port names), E7b (needs E7) | 2 in parallel | Same review. After this the contract inventory (section 5) is frozen: any later change to it is a spec update in this step, not a lane decision. |
| S-2 everything else | Group A terminal: P01 to P11, P19, P24, P25. Group B POS cloud and branch: P12 to P18, P20, P21. Group C MFL: M01 to M13. Group D platform: E0, E2, E3, E6, P22, P23. | 4 in parallel, one per group. Within a group the order is the dependency order of `architecture.md` (P05 before P06, M09 before M10, P12 before P13). | Each spec lists "frozen inputs" (file paths of the S-1 contracts) and "owned paths" (section 6). `openspec validate --strict` passes. |
| S-3 consistency | One reviewer reads all 48 specs against the ownership table: no two changes of the same wave own the same path, every port a spec uses exists in an S-1 contract, every task list has the mandatory steps, every UNCONFIRMED item names its fallback. | 1 | Report in this folder. Findings go back to the writer of the spec. |

Spec conflict surface: none beyond `doc-updates.md` (one writer) and `ownership.json` (section 6, generated once by the orchestrator from the table, read by the check script). A writer who needs a new shared port raises it to the S-1 reviewer; it does not add it to its own spec.

## 3. Phase A: extension points created first (serial)

Wave 0 is Phase A. Its output is what lets lanes avoid editing the same file. Each item is a task in the named change.

### 3.1 CC_SUIT_POS (E3, E4, E5)

| Extension point | What the skeleton pre-creates | Who may edit it later |
|---|---|---|
| Workspaces | Root `package.json` with globs `apps/*`, `packages/*`, `services/*`. Every package and service of the layout exists as a stub: `package.json`, `tsconfig.json`, `jest.config.cjs`, `src/index.ts` (empty barrel). One `package-lock.json` containing all of them. | Orchestrator only. Lanes add dependencies to their own workspace `package.json` and never commit the lockfile; the orchestrator regenerates it after each merge (`npm install --package-lock-only`). Known dependencies are installed in E3 so most lanes add none. |
| TypeScript paths | `tsconfig.base.json` has every `@cc-suit/*` alias. | Orchestrator. |
| `pos-core` areas | `src/{sale,checkout,idempotency,permissions,operators,identity,till,payments,receipt,returns,reporting}/index.ts` and a root barrel that already exports all of them. | Owner of each area (section 6). |
| Terminal routes | `app.routes.ts` lazy-loads `features/<name>/<name>.routes.ts` stubs: `enrolment`, `operator-login`, `checkout`, `checkout/pay` (tender), `till`, `returns`, `receipt`, `sync-status`, `reports`, `supervisor`. | Wired once by E3. Each lane edits its own routes file. |
| Terminal providers | `core/providers.ts` merges `features/<name>/<name>.providers.ts` stubs. Ports are bound there to fakes by default. | Owner of the feature. |
| Status bar slots | A multi-provider token `STATUS_SLOT`. Replica age (P03), sync state (P14), signing level (P24), connectivity (P18) each add a component in their own folder. | Owner of the feature. |
| i18n | One top-level key per feature (`checkout.*`, `till.*`, `tender.*`, ...) in `es-CL.json` and `en.json`, empty and sorted; `check-i18n` pre-wired. | Owner of the key. |
| Local store | Repository interfaces (E4), one in-memory fake and one SQLite stub file per aggregate (`src/repositories/<aggregate>.sqlite.ts` throws NotImplemented), migration folders per area with a fixed number range: replica 1xx, sale 2xx, till 3xx, journal and log 4xx, upload queue 5xx, identity 6xx, fiscal journal 7xx. A registry file lists the areas, not the migrations. | Owner of the area writes only inside its range and its repository file. |
| Repository conformance suite | One suite per aggregate, run against the in-memory fake in E4 and against SQLite as each adapter lands. A lane cannot ship an adapter that fails it. | Aggregate owner. |
| Device ports | Printer, scanner, scale, drawer, payment terminal, key store, secure random, clock; fakes with scripted failures. | E4 only. |
| Cloud services | `services/sync`, `gateway`, `reporting` each have their own `serverless.yml` stub, Liquibase `db/changelog/db.changelog-master.yaml` with `includeAll` over folders per module (`core/`, `operators/`, `events/`, `reporting/`) and reserved number ranges. | Owner of the module. |
| Vendor | `vendor/pos-domain`, `vendor/k4`, `vendor/k9` copied, manifests and `check-vendor-drift.sh` wired into `verify`. `vendor/fiscal-port` is added at the end of wave 0 (3.3). | Orchestrator (copy commits). |
| Lane isolation check | `lanes.json` and `scripts/check-lane-ownership.mjs <lane>`: reads the lane's path globs (section 6), lists `git diff --name-only <wave-base>..HEAD`, fails on any file outside the globs. Lanes run it before the final commit. | Orchestrator. |
| Shared files | Shared set copied from `CC_SUIT_MAESTRA` (`tenant-isolation`, scripts, hooks, `tsconfig.base.json`, eslint, `jest.config.base.cjs`) and `SHARED_MANIFEST.sha256`; `check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` exits 0. | Never edited in POS alone (change in all repos together). |
| Ionic spike | Task in E3: install `@ionic/angular` and `@capacitor/*` on Angular 21, record the result and the fallback in `design.md`. | E3. |
| Phase A gate | `npm run verify` green, spike recorded, E4 repository conformance green on the in-memory fakes, E5 conformance green on the in-memory server, and a reviewer reads the skeleton before fan-out (job 025 risk: a bad skeleton creates the conflicts the plan avoids). | |

### 3.2 CC_SUIT_MFL (E6, E7, E7b)

| Extension point | What the skeleton pre-creates |
|---|---|
| Workspaces, lockfile, paths, shared files, drift script, lane check, docker slot script | As for POS. Packages: `fiscal-port`, `test-signer`, `signing-cl`, `numbering`, `mfl-core`, `country-cl`, `cloud-kit` (M03 fills it). Services: `fiscal-config`, `local-instance`, `cloud-instance`, `outbox`. `web/` Angular shell. |
| Instance ports | `mfl-core/src/ports/`: `SigningStore`, `KeyCustody`, `Clock`, `Signer`, `Submitter`, `RegistryClient`, with in-memory fakes and a `SigningStore` conformance suite (atomic counter, one-transaction semantics, lease bounds). Real adapters come from M05 (PostgreSQL), M06 (sealed custody), M07 (KMS envelope). |
| Service extension folders | `services/local-instance/src/extensions/{standby,registry-client,provisioning}/index.ts`, `services/cloud-instance/src/extensions/{registry-check,provisioning}/index.ts`, composed by a server file that never changes after M06. This is how M08, M10 and M12 add behaviour without editing M06 or M07 files. |
| OpenAPI | `services/<name>/openapi/*.yaml` created by E7b only, and lint-checked. |
| Web shell | Route stubs per console area (`legal-entities`, `certificates`, `caf`, `leases`, `ledger`, `outbox`, `in-doubt`, `provisioning`), i18n namespaces, `core/` and `shared/ui/` copied from TENANT_ADMIN `web` with a one-way drift check against that sibling. |
| Vendored | Nothing at start. K1 and K2 consumer copies come with M03. |
| Phase A gate | `verify` green, `SigningStore` conformance green on the fake, E7 conformance green on the test signer, OpenAPI files lint clean. |

### 3.3 Contract-first stubs and their order

These are the frozen inputs that let lanes proceed without waiting for each other. Order is the order of release at the end of wave 0.

| # | Contract | Built by | Released as | Unblocks |
|---|---|---|---|---|
| 1 | Fiscal port v1: request and response schemas (sign, consult by key, folio status, reconcile, submission status), error codes (`NO_INSTANCE`, `LEASE_EXPIRED`, `KEY_REUSED_DIFFERENT_PAYLOAD`, ...), the conformance suite, the six country plug-in interfaces, the test signer (2.9), and the 7 terminal-facing operations of the admin API as `terminal-api/terminal-api.v1.json` in the same vendor set (extracted by E7b; the tag is cut after E7b) | E7 in MFL, E7b for the terminal API file | MFL tag `fiscal-port-v1.0.0`, then an orchestrator copy commit into `CC_SUIT_POS/vendor/fiscal-port/` | Checkout totals check (P01, P10), returns and credit notes (P11), terminal journal and failover clients (P24, P25), instance core (M05), Chile plug-in (M02). The test signer lets POS finish Phase 2 without any real signing. |
| 2 | Sync upload contract v1: batch upload, per-key answers (accepted, already-known, rejected with code, gap), ack levels, high-water mark query, quarantine reasons, recall claim, `apiVersion`, plus the acceptance matrix as a conformance suite (the five cases of the table of doc 2 section 6.3 plus the high-water-mark counter rule of the paragraph after it as row 6) with an in-memory server | E5 in POS | In POS `contracts/sync-v1/` and `packages/sync-core/conformance/` | Terminal client (P14), branch relay (P15), cloud ingest (P12) in parallel. |
| 3 | Local store contract: repositories, fakes, conformance, device ports | E4 in POS | In POS | P01, P02, P03, P09, P07, P10, P24 |
| 4 | Device credential and access token claims (K2 extension): golden tokens, JWKS example, token exchange request and response, LAN proof schema and example (the LAN model: K2 token plus `X-Device-Proof`, server-only TLS with a pinned certificate; no LAN certificate) | E1 spec and its contract files in ADMIN, copied to POS and MFL as fixtures | `contracts/k2/` in ADMIN | P04, P16, M03 verify with a fake issuer until E1 merges |
| 5 | MFL admin APIs (OpenAPI): fiscal-config, outbox and registry queue, provisioning | E7b in MFL | In MFL | Fiscal console (M13), POS reporting (P20), M04, M09, M10, M12 |
| 6 | K5 sale event schema | P13 in POS wave 2 | `contracts/k5/` | Nothing blocks on it in Phase 2 |

Rule: a lane consumes only released, frozen files. If it needs a change, the lane stops, files a spec update against the contract's change, and the orchestrator re-releases. Lanes never patch `vendor/**`.

## 4. Build waves and lanes

Branch per lane: `factory/027-<lane>` in the repo it works in. Integration branch per repo: `factory/027-phase2-pos-and-signing`. Worktrees: `.factory-worktrees/027-<lane>/<RepoDir>`. Each wave starts from a tag `027-wave-<n>-base` on the integration branch of each repo. `worktreeDeps: symlink` works for lanes that add no dependency (the normal case, because wave 0 installs the known ones); a lane that must add one uses `install` for its own worktree and tells the orchestrator.

DB column: D = needs a database during the lane (uses a Docker slot); the other lanes run with no Docker.

### Wave 0, Phase A (3 lanes, 1 long DB lane)

| Lane | Repo | Changes in order | D | Output |
|---|---|---|---|---|
| 0A | POS | E3, E4, E5 | burst | Skeleton, store contract, sync contract (E5 imports the E4 queue types, so E4 comes first; S-1 review). |
| 0B | MFL | E6, E7, E7b | burst | Skeleton, fiscal port v1 and test signer, admin OpenAPI. |
| 0C | admin, tenant-admin, maestra (one repo at a time) | E0, E1, E2 | D | Green repos, device credential issuer and token exchange, security fixes. |

Order inside 0C: E0 in the three repos, then E1 in ADMIN, TENANT_ADMIN, MAESTRA, then E2. E1 and E2 touch the same verifiers, so they are strictly sequential. Gate W0: the three skeleton gates of section 3, the vendor copy of `fiscal-port` into POS (3.3 row 1) with a green drift check, E1 and E2 merged and `verify` green in the three Phase 1 repos with the siblings side by side, and `027-wave-1-base` tags set. E1 does not block the lanes of wave 1 (they use the credential fixtures and fakes); it blocks wave 6.

### Wave 1 (4 lanes, 1 DB)

| Lane | Repo | Changes in order | D |
|---|---|---|---|
| L1 | POS | P01, P04 | no |
| L2 | POS | P02, P03 | no |
| L3 | MFL | M01, M02 | no |
| L4 | MFL | M03, M04 | D (MFL container, databases `mfl_fiscal`) |

L1 and L2 own different packages. P04 uses the key store and secure random ports with fakes. L3 is pure code; M02 uses the E7 plug-in interfaces. L4 is the first long DB lane. Gate W1: each lane's `verify` and lane check green, merge, `verify` on the integration branch, tag wave 2.

### Wave 2 (4 lanes, 2 DB)

| Lane | Repo | Changes in order | D |
|---|---|---|---|
| L5 | POS | P12, P05, P13, P16 | D (POS container, databases `pos_sync`, `pos_gateway`) |
| L6 | MFL | M05, M06 | D (MFL container, databases `mfl_local`) |
| L7 | POS | P07, P08 | no |
| L8 | POS | P09, P10, P11 | no |

L7 and L8 both live in `apps/terminal` and `packages/pos-core`, in different feature folders and different `pos-core` areas. P07 and P10 meet at the route `checkout/pay`, which exists as a stub from wave 0. P10 and P11 call the fiscal port through the test signer. L6 builds the engine on the test signer first and swaps in `signing-cl` through the M02 plug-in at the end of M05. Gate W2 as in W1, plus the lane-L6 uniqueness test (R-1 a to c) and the 200-sale scripted test of P07 on in-memory store (full 200 sales run on SQLite in P23).

### Wave 3 (4 lanes, 2 DB)

| Lane | Repo | Changes in order | D |
|---|---|---|---|
| L9 | POS | P14, P18, P06 | no (uses the conformance in-memory server and the K9 simulator) |
| L10 | POS | P15, P17 | D (POS container, database `pos_branch`) |
| L11 | MFL | M07 | D (MFL container, database `mfl_cloud`) |
| L14 | MFL | M13 | no (fakes from the E7b OpenAPI) |

L5's operator directory (P05) and `sync-store-pg` (P12) are merged before L9 and L10 start. L10 uses the K9 simulator vendored from TENANT_ADMIN and the gateway from L5. Gate W3: sync-v1 conformance green against terminal client, branch relay and cloud ingest; skew tests of the sync contract written.

### Wave 4 (3 lanes, 2 DB)

| Lane | Repo | Changes in order | D |
|---|---|---|---|
| L12 | MFL | M09, M10 | D (MFL container, database `mfl_outbox`) |
| L13 | MFL | M08 | D (own project, two Postgres containers 55437 and 55438) |
| L15 | POS | P24, P25, P19 | no (fiscal API faked from the vendored port, fault injection in process) |

L12 and L13 are in the same repo with disjoint folders (`services/outbox/**` against `services/local-instance/src/extensions/standby/**` and `deploy/`). M10 adds its lookup client to the cloud and local instances only through `extensions/registry-*` folders. Gate W4: the fault matrix of R-2 passes between L12 and L15 (run by the orchestrator on the integration branches with the fake instance from M05 and the real registry from M10).

### Wave 5 (3 lanes, 2 DB, plus a gated lane)

| Lane | Repo | Changes in order | D |
|---|---|---|---|
| L16 | MFL | M11, M12 | D |
| L17 | POS | P20 | D |
| L18 | POS | P22 | no. Only when Q7 and PoC-4 are answered, otherwise not started. |
| Orch | admin, tenant-admin, maestra | E8 | no (script lists only) |

### Wave 6, integration (serial, exclusive Docker)

1. P21 in TENANT_ADMIN: real gateway, branch server and terminal replace the simulator in the fleet e2e; Playwright runs here.
2. P23: `pos-phase2-acceptance`. Full stack in one compose project (five Postgres containers, about 1 GB), nothing else running. Order of the runs: criteria 1, 2 (200 offline sales and replay, SQLite adapter), 3, 4 (1,000 baskets), 5 to 7, 9, 10, 12, 13, then 11 (propagation) and the 50,000-request uniqueness run of Phase 2S criterion 1, then the skew matrix (R-4), then the web Playwright suites (fiscal console, terminal). Reports go in the change's `reports/` folder.
3. Final QA and review as in job 026 (clone side by side into `/tmp`, `npm run verify` per repo, one DB at a time).

Wave counts: 7 waves (0 to 6), 21 lane runs (20 without the gated L18). The critical path is the MFL chain E6, E7 (wave 0), M04 (1), M05 and M06 (2), M07 (3), M09 and M10 (4), M12 (5), then wave 6. The POS terminal chain is shorter and has slack in waves 4 and 5. Compression option: start L12 (M09) in wave 3 in place of L14 and move M13 to wave 4 next to L15 (it only needs the E7b OpenAPI). This keeps 4 lanes and 2 DB lanes in wave 3 and shortens the critical path by one wave; the cost is that the console ships one wave later.

## 5. Merge order

Per wave, into `factory/027-phase2-pos-and-signing` of each repo. Resolve conflicts in the last lane. After each merge run `npm run verify` in the repo (lockfile regenerated by the orchestrator first).

| Wave | POS order | MFL order | Reason |
|---|---|---|---|
| 0 | E3, E4, E5, then vendor copy of fiscal-port | E6, E7, E7b | Skeleton first, then the store contract, then the sync contract that uses its types. |
| 1 | L2 (store, replica), L1 (domain, identity) | L3 (library, plug-in), L4 (numbering) | Smaller and independent lanes first. L4 is the largest. |
| 2 | L8, L7, L5 | L6 | L5 last (cloud ingest, largest). L7 and L8 have different feature folders. |
| 3 | L9, L10 | L14 then L11 | L11 touches DB changelogs last. |
| 4 | L15 | L13, L12 | L12 (outbox, registry) is the largest and is merged last. |
| 5 | L17 (and L18 if started) | L16 | |
| 6 | orchestrator | orchestrator | |

Expected conflicts and who resolves them: `package-lock.json` (orchestrator regenerates, never merged by hand), `tsconfig.base.json` (no lane edits it), `es-CL.json` and `en.json` (separate top-level keys, none expected), `serverless.yml` of a service (single owner per service per wave), Liquibase master changelogs (`includeAll` folders, none expected). The lane check blocks the rest before merge.

## 6. File ownership per lane

A path not listed for a lane is not editable by it. Where a path is "extension", the lane edits only the files inside the named subfolder. All paths are relative to the repo.

### CC_SUIT_POS

| Lane | Changes | Owned paths |
|---|---|---|
| 0A | E3, E4, E5 | Everything at the root, `apps/terminal/**` (shell, `core/`, `shared/ui/`, routes, providers, i18n skeleton), all package and service stubs, `vendor/**`, `scripts/**`, `.githooks/**`, `docs/**` (skeleton), `contracts/sync-v1/**`, `packages/store-ports/**`, `packages/device-ports/**`, `packages/sync-core/{conformance,src/contract}/**`, `lanes.json` |
| L1 | P01, P04 | `packages/pos-core/src/{sale,checkout,idempotency,permissions,identity}/**`, `packages/pos-core/conformance/sale/**`, `apps/terminal/src/app/features/enrolment/**`, `packages/store-sqlite/src/repositories/device-credential.sqlite.ts` with its test `tests/repositories/device-credential.sqlite.test.ts`, and `src/migrations/identity/**` (range 6xx) |
| L2 | P02, P03 | `packages/store-sqlite/**` except the till, identity, fiscal aggregates (their repository and, for identity, the repository test `tests/repositories/device-credential.sqlite.test.ts` that L1 owns) and their migration ranges, `packages/replica-client/**`, `apps/terminal/src/app/features/replica-status/**` |
| L7 | P07, P08 | `apps/terminal/src/app/features/checkout/**`, i18n key `checkout.*` |
| L8 | P09, P10, P11 | `packages/pos-core/src/{till,payments,receipt,returns}/**`, `apps/terminal/src/app/features/{till,tender,receipt,returns}/**`, i18n keys `till.*`, `tender.*`, `receipt.*`, `returns.*`, `packages/store-sqlite/src/repositories/{till,tender}.sqlite.ts` and `src/migrations/till/**` (range 3xx) |
| L5 | P12, P05, P13, P16 | `services/sync/**` (including `src/{core,operators,events}/`, `db/changelog/{core,operators,events}/`), `packages/sync-store-pg/**`, `packages/cloud-kit/**`, `contracts/k5/**`, `services/gateway/**` |
| L9 | P14, P18, P06 | `packages/sync-core/src/{client,hint}/**`, `packages/pos-core/src/operators/**`, `apps/terminal/src/app/features/{sync-status,operator-login,fleet-heartbeat}/**`, i18n keys `sync.*`, `operator.*`, `fleet.*`, `packages/store-sqlite/src/repositories/operator.sqlite.ts` (range 6xx, after L1 merged) |
| L10 | P15, P17 | `services/branch-server/**` |
| L15 | P24, P25, P19 | `packages/fiscal-client/**`, `packages/pos-core/src/reporting/**`, `apps/terminal/src/app/features/{reports,supervisor}/**`, `packages/store-sqlite/src/repositories/fiscal-journal.sqlite.ts` and `src/migrations/fiscal/**` (range 7xx) |
| L17 | P20 | `services/reporting/**`, `services/sync/db/changelog/reporting/**` |
| L18 (gated) | P22 | `apps/terminal/shells/**`, `packages/device-ports/adapters/**` (adapters only, no port edits) |

### CC_SUIT_MFL

| Lane | Changes | Owned paths |
|---|---|---|
| 0B | E6, E7, E7b | Root (except `vendor/**`), `packages/fiscal-port/**` (including `terminal-api/terminal-api.v1.json`, written by `scripts/extract-terminal-api.mjs`), `packages/test-signer/**`, `packages/mfl-core/src/ports/**`, `services/*/openapi/**`, all stubs including the extension folders, `web/` shell, `scripts/**` |
| L3 | M01, M02 | `packages/signing-cl/**`, `packages/country-cl/**`, `scripts/{check-bridge-parity.sh,generate-bridge-vectors.mjs}` |
| L4 | M03, M04 | `packages/cloud-kit/**`, `packages/numbering/**`, `services/fiscal-config/**` (except `src/provisioning/**` and `db/changelog/provisioning/**`), `db/` roles for `mfl_fiscal` |
| L6 | M05, M06 | `packages/mfl-core/src/{engine,audit,limits,pg}/**`, `services/local-instance/**` (except `src/extensions/**`) |
| L11 | M07 | `services/cloud-instance/**` (except `src/extensions/**`) |
| L14 | M13 | `web/src/app/features/**`, `web/src/assets/i18n/**` (the console catalogues), `web/e2e/**` (written, not run) |
| L12 | M09, M10 | `services/outbox/**`, `services/local-instance/src/extensions/registry-client/**`, `services/cloud-instance/src/extensions/registry-check/**` |
| L13 | M08 | `services/local-instance/src/extensions/standby/**`, `deploy/standby/**`, `packages/mfl-core/src/standby/**` |
| L16 | M11, M12 | `packages/mfl-core/src/levels/**`, `services/fiscal-config/src/provisioning/**`, `services/fiscal-config/db/changelog/provisioning/**` (range 0200 to 0299), `services/{local-instance,cloud-instance}/src/extensions/provisioning/**` |

### Existing repos (lane 0C and wave 5, E8)

| Change | Owned paths |
|---|---|
| E0 | `web/scripts/check-core-drift.mjs` and `web/README.md` of ADMIN and TENANT_ADMIN, bookkeeping files in the specs workspace |
| E1 | ADMIN `contracts/k2/**`, `src/issuer/device-credentials.ts` (new), `src/handlers/**` and `serverless.yml` for new routes, `db/changelog/**` (new changesets for `device_credential` and `device_proof_seen`); TENANT_ADMIN `src/adapters/dev-credential-issuer.ts`, `dev-device-credential.ts`, `src/fleet/ingest.ts`, `src/terminals/enrolment/exchange.ts` and their tests; MAESTRA `src/auth/token-verifier.ts` and tests. **Additional paths (E1 design D12, accepted in the S-1 review):** ADMIN `src/issuer/device-*.ts`, `src/tokens/token-service.ts` and test, `src/config/index.ts` and `load-config.test.ts`, `src/app/{routes,deps,compose}.ts`, `tests/isolation/admin-registry.ts`, `tests/db/roles.db.test.ts`, `tests/contracts/k2-contract.test.ts` and `tests/contracts/k2-device-*.test.ts`, `serverless/params.*.yml`, `scripts/generate-k2-golden.ts`, `docs/contracts.md`, `docs/api.md`, `CLAUDE.md`; TENANT_ADMIN `src/ports/terminal-ports.ts`, `src/adapters/admin-device-credential-issuer.ts` (new), `src/auth/verify-tenant-token.ts` and test, `src/fleet-contract/ports.ts`, `src/fleet/wire.ts`, `src/fleet/fleet-types.ts`, `src/app/compose.ts`, `src/config/index.ts`, `test-support/k9/credentials.ts`, `test-support/k9-http/http-driver.ts`, `test-support/k2/**` (new), `contracts/consumed/k2/**` (new), `serverless.yml`, `serverless/params.*.yml`, `.env.example`, `web/playwright.config.ts`, `web/e2e/fleet.spec.ts`, `web/e2e/zz-resilience.spec.ts` (smallest edit only), `docs/security-pin.md`, `docs/contracts.md`, `docs/dev-environment.md`, `CLAUDE.md`; MAESTRA `test-support/k2/test-issuer.ts`, `src/http/feed/snapshot.db.test.ts`, `test-support/feed-api.ts`, `contracts/consumed/k2/**` (new), `contracts/consumed/README.md`, `tests/contracts/provider-k2-fixtures.test.ts` (new), `docs/dev-environment.md`. None is in the shared set |
| E2 | The files named in the Phase 1 security review items M-1 to M-6 and L-1, L-4, L-8 (list is in that report) |
| E8 | `scripts/check-shared-drift.sh` default sibling list in the three repos |
| P21 | TENANT_ADMIN `web/e2e/fleet/**` and `web/e2e/support/**` only |

Cross-lane rules:
1. A lane may read any path in the repo and the vendored contracts. It may write only the paths above. `scripts/check-lane-ownership.mjs <lane>` must pass before the lane's last commit and before merge.
2. Lanes of different repos that depend on a contract wait for its release tag. They never copy files by hand.
3. A database lane adds Liquibase changesets only in its own folder and number range and registers its tables in the isolation harness of its own service. Tenant tables follow the tenant-table template, with forced RLS.
4. Commits are small and conventional, rebased on the wave base, never on another lane. No push. No secret, certificate, CAF or key in any commit; test certificates and CAF files are generated by the test helpers at run time.
5. A lane that finds a spec defect updates the OpenSpec artifacts first (AGENTS.md section 7), names the change in its report, and continues only after the orchestrator confirms the artifact edit does not touch a frozen contract.

## 7. Lane contents that need Docker, summarised

| Needs Docker | Lanes |
|---|---|
| Yes, long | 0C, L4, L5, L6, L10, L11, L12, L13 (two containers), L16, L17, wave 6 (all containers, alone) |
| Short bursts only (scaffold verify, harness self-tests) | 0A, 0B (through the slot script) |
| No | L1, L2, L3, L7, L8, L9, L14, L15, L18, E8 |

Maximum concurrent DB lanes per wave: 0: 1 (plus bursts), 1: 1, 2: 2, 3: 2, 4: 2, 5: 2, 6: serial.

## 8. Gate checklist per wave (orchestrator)

1. Every lane report states commands and real summary output (build-common rule), ticks only tasks it ran.
2. `check-lane-ownership` clean, no `vendor/**` diff, no lockfile commit from a lane.
3. Merge in the order of section 5, regenerate the lockfile, `npm run verify` green on the integration branch of each repo touched, sibling drift checks green with siblings present.
4. Docker is clean (`docker ps`, `docker volume ls` show no `027-*` leftovers) before the next wave.
5. Tags `027-wave-<n+1>-base` set. Specs of the changes merged in the wave are ticked and `openspec validate --strict` passes.

## 9. Risks of the plan

| Risk | Effect | Mitigation |
|---|---|---|
| A weak skeleton in wave 0 | Lanes edit the same files and conflict | Skeleton review before fan-out and the lane check script. Add an extension point to the skeleton when a lane reports a conflict, rather than allowing the edit. |
| Contract change after release (fiscal port, sync-v1, K2 claims) | Rework in 3 to 5 lanes | Contracts are specified and reviewed alone in S-1; a post-release change goes through a spec update and one re-release. |
| E1 slips | Wave 6 integration blocked, no earlier lane blocked | Lanes use fixtures and fakes of the claims; E1 starts in wave 0 on its own lane. |
| MFL chain is the critical path and has one DB lane per wave in waves 1 to 3 | Calendar time | The compression option in section 4; two MFL lanes already run in wave 4. |
| Four builders at once | Token and CPU use | Cap of 4 stays. Do not add lanes to "use the slack" of the POS chain in waves 4 and 5. |
| `cc-suit-mfl` repo not created before wave 0 | MFL lanes cannot start | Fallback: the same layout under `CC_SUIT_POS/packages/mfl-*` and `services/mfl-*`, with an eslint boundary that bans imports from `apps/terminal` and `packages/fiscal-client` into them, and a dependency test. Specs refer to logical package names, so this is a move of folders, not a rewrite. Everything marked "terminals hold no key" then rests on the boundary test. |
| Playwright never runs until wave 6 | UI defects late | Component and unit tests in each lane use the Angular test builder; a smoke e2e of each console is written in its lane and run in wave 6. |
| Lockfile handled only by the orchestrator | Orchestrator becomes a bottleneck | Wave 0 installs the known dependencies, so merges rarely change it. |
