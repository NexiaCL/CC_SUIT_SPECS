# Design: MFL scaffold (E6)

## Context

`CC_SUIT_MFL` is the Signing Module (MFL) repository: it holds the code that carries certificate and numbering-authorization private keys (`architecture.md` D-1, D-2). It is empty on `main`. Lane 0B builds the skeleton (this change), then the fiscal port (E7) and the admin API contracts (E7b), all in wave 0 (`parallel-plan.md` section 4). Wave 1 starts four lanes at once, two of them in MFL (L3: M01, M02; L4: M03, M04), so every file two lanes might touch must exist before they start (plan section 3.2).

Round 7 of `factory/jobs/003-pos-platform-discovery/answers.md` fixes the stack: Docker with Node.js and Express for the local instance, Serverless Framework `^3.40.0` (`frameworkVersion: '3'`, `nodejs22.x`) for every cloud service including the cloud instance, Angular 21 for the console, no N2 contingency, Mexico out of scope. The same Express app and Lambda handlers call the same core code (doc 3 section 7.2, "Unit and runtime").

This change mirrors `openspec/changes/pos-terminal-scaffold/` (E3) so a lane that knows one repository knows the other. Counts below are the values expected on 2026-12-04; tests read the repository, not the literals, wherever a sibling is the source.

## Goals / Non-Goals

**Goals**
- One skeleton after which lanes edit only files inside their own rows of `parallel-plan.md` section 6, proven by a script.
- The instance ports (`SigningStore`, `KeyCustody`, `Clock`, `Signer`, `Submitter`, `RegistryClient`), their in-memory fakes and the `SigningStore` conformance suite, so M05 (engine) and M06 (PostgreSQL adapter) are written against a proven contract and the in-memory fake.
- A structural, tested guarantee that nothing shipped to POS can reach key-bearing code.
- Shared files, drift checks, Docker rules, ports and Liquibase layout identical in style to POS.

**Non-Goals**
- No fiscal port content (E7), no OpenAPI path (E7b), no signing code (M01), no numbering logic (M04), no engine (M05), no adapter other than the in-memory fakes.
- No production Docker bundle (compose for the branch server is POS `deploy/branch-server/`, Phase 3).
- No AWS adapter. `serverless package` runs without credentials.
- No Playwright run (plan section 1).

## Decisions

### D1. Layout and the root manifest

```
package.json                  private, workspaces ["packages/*","services/*"], engines node >=22 <23, packageManager npm@10.9.x
packages/fiscal-port/         @cc-suit/fiscal-port      stub here, content E7. Copied to POS vendor/fiscal-port/
packages/test-signer/         @cc-suit/test-signer      stub here, content E7. Copied to POS vendor/fiscal-port/
packages/signing-cl/          @cc-suit/mfl-signing-cl   stub here, content M01 (the only name that is not @cc-suit/<dir>, architecture D-2)
packages/numbering/           @cc-suit/numbering        stub here, content M04 (pure, no IO)
packages/mfl-core/            @cc-suit/mfl-core         ports (this change) and seven area folders
packages/country-cl/          @cc-suit/country-cl       stub here, content M02
packages/cloud-kit/           @cc-suit/cloud-kit        stub here, content M03
services/fiscal-config/       @cc-suit/fiscal-config    Serverless v3 stub, port 3400, database mfl_fiscal
services/local-instance/      @cc-suit/local-instance   Express + Docker image, port 3401, database mfl_local
services/cloud-instance/      @cc-suit/cloud-instance   Serverless v3 stub, port 3402, database mfl_cloud
services/outbox/              @cc-suit/outbox           Serverless v3 stub, port 3403, database mfl_outbox
web/                          cc-suit-mfl-console       Angular 21, own package.json and lockfile, NOT an npm workspace, port 4204
vendor/k1/ vendor/k2/         PENDING until the orchestrator copy commit at the end of wave 0 (A-20): ADMIN contracts/k1/** and contracts/k2/** (tag k2-device-v1.0.0)
scripts/ docker/ docs/ test-support/ .githooks/ ownership.json compose.yaml tsconfig.base.json tsconfig.paths.json eslint.config.mjs eslint.boundaries.config.mjs
```

11 workspaces (7 packages, 4 services). `architecture.md` D-1 calls the fourth service `services/outbox` and says it holds the central outbox and the sale-key registry. The directory is `outbox` (the ownership table, the plan and E7b paths all use `services/outbox/**`); the name `outbox-registry` is not used for any directory, package or script (S-1 review, OQ-E6-1 closed).

`web/` is outside the workspace globs, like the three consoles: Angular and its tool chain have their own lockfile and their own `npm ci`, the Jest and Vitest runners differ, and `ng` must not hoist into the backend tree. Both lockfiles (`package-lock.json`, `web/package-lock.json`) are orchestrator-only after this change (D12). OQ-E6-2.

Package names: `@cc-suit/<directory>` everywhere except `signing-cl`, whose name `@cc-suit/mfl-signing-cl` is fixed by `architecture.md` D-2 and is the name the POS dependency test bans. `packages/cloud-kit` is a stub; M03 fills it and POS P12 makes its own copy (architecture "Placement decisions", last row).

### D2. Strictness and shared files

Same as E3 D2: `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, `scripts/check-commit-msg.mjs`, `scripts/check-secrets.sh`, `scripts/check-changelog.mjs`, `.githooks/*` and `test-support/tenant-isolation/**` are copied byte-identical (`cp -p`) from `../CC_SUIT_MAESTRA`, with `scripts/check-shared-drift.sh` and `test-support/SHARED_MANIFEST.sha256`. MFL-only needs live in other files: `tsconfig.paths.json` (aliases), `eslint.boundaries.config.mjs`, `scripts/check-service-changelogs.mjs` (copied from the E3 design of the same name, the POS copy if present, otherwise written from the E3 spec), `scripts/lint-openapi.mjs`, `scripts/check-no-key-deps.mjs`.

`scripts/check-node-major.mjs` and its test are copied from `../CC_SUIT_MAESTRA` (not in the shared set, as in E3 task 1.5). The shared `check-changelog.mjs` is copied for the drift manifest and has no npm script here (the reserved ranges break its "one `changes/` folder, gapless" assumption by design; same decision as E3 OQ-E3-6).

### D3. Instance ports (`packages/mfl-core/src/ports/`)

The ports are the seam between the engine (M05) and everything that differs between the local instance, the standby and the cloud instance. They are owned by lane 0B and frozen after wave 0: later lanes get the paths in `forbiddenForLanes` (D9), and a change is a spec update of this change.

Files: `types.ts`, `signing-store.ts`, `key-custody.ts`, `clock.ts`, `signer.ts`, `submitter.ts`, `registry-client.ts`, `http-neutral.ts`, `extension-host.ts`, `index.ts` (barrel), `fakes/{in-memory-signing-store,fake-key-custody,fake-clock,fake-signer,fake-submitter,fake-registry-client,fake-extension-host}.ts`, `conformance/signing-store.conformance.ts`, `conformance/audit-chain.ts`.

Shared types (`types.ts`). They are structurally the same as the `Lease`, `DocumentKind` and `Environment` types of `pos-mfl-fiscal-port` design D9 and D3, but are declared here because E7 is built after E6; the parity test (D3.1) closes the loop.

```ts
export type IsoDateTime = string;                       // UTC, exactly three fraction digits (fiscal-port D3)
export type DocumentKind = 'receipt' | 'invoice' | 'credit_note';
export type Environment = 'certification' | 'production' | 'test';
export interface LeaseGrant { readonly leaseId: string; readonly kind: DocumentKind; readonly series: string | null;
  readonly first: number; readonly last: number; readonly expiresAt: IsoDateTime }
export interface LeaseRecord extends LeaseGrant { readonly lastAssigned: number | null }
export type LeaseState = 'active' | 'expired' | 'exhausted' | 'none';
```

`SigningStore` (`signing-store.ts`). All writes of one sign happen in one `transaction`. The store, not the engine, owns the counter, so the atomic counter is a property of each adapter (in-memory, PostgreSQL in M05 and M06, the cloud counter in M07) and the conformance suite proves it.

```ts
export type TakeNumberResult =
  | { readonly ok: true; readonly leaseId: string; readonly series: string | null; readonly number: number }
  | { readonly ok: false; readonly reason: 'no_lease' | 'lease_expired' | 'lease_exhausted' };

export interface KeyRecord { readonly signingKey: string; readonly payloadHash: string; readonly kind: DocumentKind;
  readonly series: string | null; readonly number: number; readonly leaseId: string; readonly documentRef: string;
  readonly signedAt: IsoDateTime; readonly terminalRef: string }
export interface StoredDocument { readonly documentRef: string; readonly legalEntityRef: string; readonly kind: DocumentKind;
  readonly typeCode: string; readonly series: string | null; readonly number: number; readonly issuedAt: IsoDateTime; readonly environment: Environment; readonly documentHash: string;
  readonly signedBytes: Uint8Array; readonly mediaType: string; readonly representation: Readonly<Record<string, unknown>> }
export interface OutboxRow { readonly outboxId: string; readonly signingKey: string; readonly kind: DocumentKind;
  readonly series: string | null; readonly number: number; readonly documentHash: string; readonly createdAt: IsoDateTime }
export interface AuditDraft { readonly at: IsoDateTime; readonly event: string; readonly kind: DocumentKind | null;
  readonly number: number | null; readonly documentHash: string | null; readonly terminalRef: string | null;
  readonly result: 'ok' | 'refused' }
export interface AuditEntry extends AuditDraft { readonly seq: number; readonly previousHash: string; readonly hash: string }
export interface FolioView { readonly kind: DocumentKind; readonly leaseState: LeaseState; readonly lease: LeaseGrant | null;
  readonly nextNumber: number | null; readonly available: number; readonly used: number; readonly annulled: number }

export class KeyExistsError extends Error { readonly code = 'KEY_EXISTS' }
export class LeaseOverlapError extends Error { readonly code = 'LEASE_OVERLAP' }

export interface SigningTransaction {
  findKeyRecord(signingKey: string): Promise<KeyRecord | null>;
  takeNextNumber(kind: DocumentKind, now: IsoDateTime): Promise<TakeNumberResult>;
  saveSigned(input: { readonly keyRecord: KeyRecord; readonly document: StoredDocument }): Promise<void>; // KeyExistsError when the key exists
  enqueueOutbox(row: OutboxRow): Promise<void>;
  appendAudit(draft: AuditDraft): Promise<AuditEntry>;
}
export interface SigningStore {
  transaction<T>(work: (tx: SigningTransaction) => Promise<T>): Promise<T>;   // commit when work resolves, roll back when it rejects
  consult(signingKey: string): Promise<{ readonly keyRecord: KeyRecord; readonly document: StoredDocument } | null>;
  folio(kind: DocumentKind, now: IsoDateTime): Promise<FolioView>;
  installLease(grant: LeaseGrant): Promise<void>;                              // LeaseOverlapError
  pendingOutbox(limit: number): Promise<readonly OutboxRow[]>;                // commit order
  markRelayed(outboxIds: readonly string[]): Promise<void>;
  auditChain(fromSeq: number, limit: number): Promise<readonly AuditEntry[]>;
}
```

Audit hash (runtime independent, no JSON): `hash = sha256Hex(previousHash + "\n" + seq + "\n" + at + "\n" + event + "\n" + (kind ?? "") + "\n" + (number ?? "") + "\n" + (documentHash ?? "") + "\n" + (terminalRef ?? "") + "\n" + result)`; the genesis `previousHash` is 64 zeros; `seq` starts at 1 and has no gaps. `verifyAuditChain(entries)` returns the first bad `seq` or `null`. The audit chain in the cloud (copy of the instance's) is M05 and M12.

`KeyCustody` (`key-custody.ts`). No method returns key bytes, a certificate or a numbering authorization (doc 3 section 7.2, "No operation exports the certificate or any key"). The handle is opaque (branded type); the signer adapter receives it and asks the custody adapter to use it. How the adapter performs RSA-SHA1 over the handle (decrypt into memory for the call, as the PoC-3 default says) is the adapter's business (M06 sealed, M07 envelope-KMS).

```ts
export interface KeyRef { readonly purpose: 'document_signing' | 'numbering_authorization'; readonly id: string }
export interface KeyDescription { readonly ref: KeyRef; readonly fingerprintSha256: string; readonly notBefore: IsoDateTime | null;
  readonly notAfter: IsoDateTime | null; readonly environment: Environment; readonly state: 'active' | 'retired' | 'revoked' }
declare const keyHandleBrand: unique symbol;
export interface KeyHandle { readonly [keyHandleBrand]: true }
export interface SealedPackage { readonly deliveryId: string; readonly manifest: readonly { readonly type: 'certificate' | 'numbering_authorization'; readonly fingerprintSha256: string }[]; readonly ciphertext: string }
export class KeyUnavailableError extends Error { readonly code: 'KEY_NOT_FOUND' | 'KEY_REVOKED' | 'KEY_EXPIRED' | 'CUSTODY_LOCKED' }
export interface KeyCustody {
  describe(ref: KeyRef): Promise<KeyDescription | null>;      // public metadata only
  open(ref: KeyRef): Promise<KeyHandle>;                      // KeyUnavailableError
  install(delivery: SealedPackage): Promise<readonly KeyDescription[]>;   // used by provisioning (M12); the plaintext never leaves the adapter
  remove(ref: KeyRef): Promise<void>;
}
```

The fake custody (`fake-key-custody.ts`) holds only descriptions and issues handles; it holds no key and does no cryptography. The fake signer (`fake-signer.ts`) produces deterministic bytes `fake-signed:<sha256 of the unsigned canonical text>`.

Others (short):

```ts
export interface Clock { now(): IsoDateTime; monotonicMs(): number }                      // fake: set(), advance(ms)
export interface SignedOutput { readonly bytes: Uint8Array; readonly mediaType: string; readonly documentHash: string;
  readonly representation: Readonly<Record<string, unknown>>; readonly authority: { readonly reference: string | null; readonly state: string | null; readonly text: string | null } | null }
export interface SignInput<TUnsigned = unknown> { readonly document: TUnsigned; readonly legalEntityRef: string;
  readonly environment: Environment; readonly now: IsoDateTime; readonly keys: KeyHandle }
export interface Signer<TUnsigned = unknown> { sign(input: SignInput<TUnsigned>): Promise<SignedOutput> }
export interface RelayItem { readonly outboxId: string; readonly signingKey: string; readonly payloadHash: string; readonly legalEntityRef: string;
  readonly kind: DocumentKind; readonly typeCode: string; readonly series: string | null; readonly number: number; readonly issuedAt: IsoDateTime;
  readonly environment: Environment; readonly terminalRef: string; readonly documentHash: string; readonly signedBase64: string }
export interface RelayAck { readonly outboxId: string; readonly outcome: 'stored' | 'duplicate' | 'rejected'; readonly code: string | null }
export interface InstanceRegistrySettings { readonly failClosedOnInDoubt: boolean; readonly holdWindowSeconds: number | null; readonly version: number }   // S-1 amendment A-19
export interface Submitter { relay(items: readonly RelayItem[]): Promise<readonly RelayAck[]>;   // at least once; the receiver is idempotent
  settings(): InstanceRegistrySettings | null }   // last value of the `settings` member of a relay answer; null before the first answer
export type RegistryAnswer =
  | { readonly status: 'unknown' }
  | { readonly status: 'known'; readonly instanceId: string; readonly instanceKind: 'local' | 'standby' | 'cloud'; readonly kind: DocumentKind; readonly series: string | null; readonly number: number }
  | { readonly status: 'unreachable' };
export interface RegistryEntry { readonly signingKey: string; readonly kind: DocumentKind; readonly series: string | null; readonly number: number; readonly signedAt: IsoDateTime; readonly terminalRef: string }
export interface RegistryClient { lookup(signingKey: string): Promise<RegistryAnswer>; publish(entries: readonly RegistryEntry[]): Promise<'accepted' | 'unreachable'>;
  settings(): InstanceRegistrySettings | null }   // last value of the `settings` member of a publish answer; null before the first answer
```

`RegistryClient` and `Submitter` never throw for an unreachable peer: they answer `unreachable`, because the port semantics (`registryCheck: "unchecked"`, fiscal-port D4.3) depend on telling "unknown" from "could not ask". Their shapes are written to match the operations of change E7b (`lookupRegistryKey`, `publishRegistryEntries`, `relayDocuments`, in `services/outbox/openapi/outbox.v1.yaml`): `legalEntityRef` is the `legalEntityId` of fiscal-config, `terminalRef` is the terminal id of the credential. E7b's tasks carry a parity test and any difference is fixed by a spec update of whichever change is wrong (both in lane 0B). **Spec update from S-1 amendment A-19:** E7b adds a `settings` member (`InstanceRegistrySettings`: `failClosedOnInDoubt`, `holdWindowSeconds`, `version`) to the 200 answers of `relayDocuments` and `publishRegistryEntries`. The two ports keep their method results unchanged (additive) and gain a synchronous accessor `settings()` that returns the last value the adapter received, `null` before the first answer; the adapter (M09, M10) caches it and the fakes script it. M10 reads it on the instance side and keeps its per-instance operator value as the fallback until the first answer. The other E7b additions (`EnvelopeItem`, `LedgerEvent`, A-16 and A-17) belong to the M07 and M09 adapters and need no E6 type.

`http-neutral.ts`: `NeutralRequest { method, path, query, headers, body: unknown }`, `NeutralResponse { status, headers, body: unknown }`, `NeutralHandler = (request: NeutralRequest) => Promise<NeutralResponse>`. The Express adapter (`toExpressHandler`) lives in `services/local-instance`, the Lambda adapter (`toLambdaHandler`) in `services/cloud-instance`, `services/fiscal-config` and `services/outbox` (one copy per service in E6, a shared one moves to `cloud-kit` when M03 decides; pattern note below).

#### D3.1 Parity with the fiscal port

`packages/mfl-core/src/ports/conformance/fiscal-port-parity.test.ts` asserts, with `expectTypeOf`-style compile-time checks, that `LeaseGrant` equals the fiscal-port `Lease`, `DocumentKind` equals the port `DocumentKind` and `Environment` equals the port `Environment`. The test is created skipped with the reason `fiscal-port types not yet released (E7)` and a `// UNSKIP-IN: pos-mfl-fiscal-port` marker; the Phase A gate (tasks group 18) un-skips it after E7. A skip with no marker fails a scaffold test.

#### D3.2 The `SigningStore` conformance suite

`runSigningStoreConformance(createStore: () => Promise<SigningStoreUnderTest>)` registers 16 numbered cases (`SS-1` to `SS-16`, table in the spec). `SigningStoreUnderTest` adds `reset()`, `faults.failAfter(step)` where `step` is `takeNextNumber`, `saveSigned`, `enqueueOutbox`, `appendAudit`, and `close()`. Cases use only the port, `faults` and a `Clock`, so the PostgreSQL adapter (M05, M06) and the cloud adapter (M07) run the same file. The in-memory fake serialises transactions with a mutex, which is stricter than a database with row locks, so the suite also has to pass when transactions interleave: cases SS-3 and SS-11 start their transactions in the same tick.

Five mutants of the fake (`mutants.ts`) prove the suite detects broken stores: counter not rolled back (`noRollback`), number taken beyond `last` (`overrun`), key not unique (`dupKeys`), audit hash not linked to the previous entry (`unlinkedAudit`), non-atomic counter under concurrency (`racyCounter`). The suite must fail at least one case for each mutant (the case ids that catch each are recorded in the spec).

### D4. Extension host and service composition

`ExtensionHost` (`extension-host.ts`) is the only way an extension lane adds behaviour. It has: `capabilities: Set<string>` (the capability tags of the fiscal port, for example `registry-check`), `routes.add(method, pattern, handler)`, `provide(name, impl)` for the two ports an extension may supply (`RegistryClient`, `Submitter`), and `lifecycle.onStart(fn)` and `lifecycle.onStop(fn)`. `ExtensionRegistrar = (host: ExtensionHost) => void`.

Local instance: `services/local-instance/src/extensions/index.ts` exports `registerExtensions(host)` that calls, in fixed order, the registrars of `extensions/standby/index.ts`, `extensions/registry-client/index.ts` and `extensions/provisioning/index.ts`, each an empty registrar. `src/server.ts` builds the Express app, creates the host, calls `registerExtensions`, mounts the routes the host collected, and never lists an extension by name. After M06 nobody edits `server.ts` or `extensions/index.ts` (they are not in any later lane's row: `services/local-instance/**` of L6 excludes `src/extensions/**`, so even `extensions/index.ts` is outside L6; it is created complete by this change). Cloud instance: the same with `extensions/{registry-check,provisioning}`.

Why the host has no "hook before assign": the engine (M05) calls `RegistryClient.lookup` through the port when `registry-check` is in `capabilities`, so the registry-check extension only has to provide the `RegistryClient` and the capability. If M08 (standby promotion) or M10 find they need a hook, that is a spec update of this change (OQ-E6-5), not a lane decision.

### D5. Local instance as an Express image (round 7)

`services/local-instance` mirrors E3 D4 (`branch-server`): `src/server.ts` builds the app without listening, `src/main.ts` listens, `src/config.ts` reads `LOCAL_INSTANCE_PORT` (default 3401), `LOCAL_INSTANCE_HOST` (default `127.0.0.1`), `LOG_LEVEL`; `GET /healthz` returns `{"status":"ok"}` (container liveness only: it is not the product health probe, which is `GET /instance/v1/health` of change E7b; M06 decides whether the two share a handler, OQ-E6-11). Express `^5` with `@types/express ^5`, `supertest ^7` as dev dependency. The image is multi-stage, non-root uid 10001, `HEALTHCHECK`, `.dockerignore` excludes `.git`, `node_modules`, `**/*.test.ts`, `.env*`, `*.pem`, `*.p12`, `*.pfx`, `*.key`.

Unlike the POS branch server, this image will contain `signing-cl` and key-bearing adapters from M06 on, so the image check does not ban those module names. It bans key material: no file named like a key or certificate, no `-----BEGIN ... PRIVATE KEY-----`, no `RSASK`, no `.env`, no `AKIA` in any layer or file (D10).

### D6. Cloud service stubs and the OpenAPI folders

`services/{fiscal-config,cloud-instance,outbox}/serverless.yml`: `frameworkVersion: '3'`, `runtime: nodejs22.x`, stage from `--stage`, no `${ssm:}` in the main file (Phase 1 lesson: Serverless 3.40 resolves `${ssm:}` in every loaded params file; stage parameters live in `params/<stage>.yml` loaded only for the selected stage), CORS with `exposedResponseHeaders`, SQS option `functionResponseType: ReportBatchItemFailures` wherever a queue appears (none in E6; the rule is in `CLAUDE.md`), `package.patterns` allow-list `dist/src/**`, one `health` function (`GET /health`), `provider.logs` unset. `serverless package --stage local` must run with no credentials. Dependencies `serverless ^3.40.0`, `esbuild`-free (plain `tsc` build, as in the siblings).

`services/<name>/openapi/` exists in all four services with a `.gitkeep`. `scripts/lint-openapi.mjs <file...>` (built here, used by E7b) checks: the file parses; it validates against OpenAPI 3.0 with `@apidevtools/swagger-parser`; every operation has an `operationId` unique across the four services; every operation lists the error envelope response for 401 or 403 unless it declares `security: []`; no property name, in any schema, matches the key-bearing deny list `privateKey|private_key|secretKey|pkcs12|pfx|p12|passphrase|password|rsask|keyPem|certificatePem` unless the pair (schema, property) is on the allow list `scripts/openapi-keyword-allowlist.json` (entries `{ schema, property, direction: "request", reason }`, the lint refuses an entry whose schema a response reaches; empty at the end of E6; E7b adds entries with a reason); no `format: binary` response; no media type `application/x-pkcs12`, `application/x-pem-file`, `application/pkix-cert`. The deny list covers the rule "no operation may export a key or certificate" structurally; the semantic rule is reviewed in E7b.

### D7. Fiscal console shell (`web/`)

Angular 21 (`~21.2`), standalone components, signals, Tailwind v4, Vitest `~4.0.18`, `packageManager npm@10.9.x`, no `@NgModule`. `web/src/app/core/**` and `web/src/app/shared/ui/**` are copied from `../CC_SUIT_TENANT_ADMIN/web/src/app` with `cp -p` and `core/auth/auth.service.ts` is adapted (provenance header; sign-in endpoints differ per console, exactly why the sibling excludes it from its hash). Scripts copied with a provenance header: `apply-csp.mjs`, `csp.mjs`, `check-build.mjs`, `check-i18n.mjs`, `check-sources.mjs` and their tests. `src/app/app.routes.ts` lazy-loads nine area route files under `src/app/features/<area>/<area>.routes.ts`: `legal-entities`, `certificates`, `caf`, `leases`, `ledger`, `outbox`, `in-doubt`, `provisioning` (the eight of plan section 3.2) and `alerts` (OQ-E6-10: E7b has four alert operations and the console needs a place for them; adding a route needs a file outside `features/**`, which lane L14 does not own). Each stub renders a placeholder page that says the area is not built. `src/assets/i18n/{es-CL,en}.json` have one empty top-level key per area (9), sorted. `public/config.json` holds runtime base URLs (`fiscalConfigBaseUrl`, `outboxBaseUrl`, `issuerBaseUrl`) with local defaults on the ports of D8.

One-way drift (plan 3.2, architecture D-6): `web/scripts/check-core-sibling-drift.mjs` hashes `src/app/core/**` and `src/app/shared/ui/**` of the MFL console (excluding `*.spec.ts` and `core/auth/auth.service.ts`, as the sibling does) and compares each file with the same path in `../CC_SUIT_TENANT_ADMIN/web/core-manifest.sha256`. It fails when a file differs, is missing, or exists in the MFL folders and not in the sibling manifest (unless listed in `web/core-local-additions.json` with a reason). It never writes to the sibling and the sibling needs no script change (MAESTRA policy). `--write` writes `web/core-manifest.sha256` (own manifest, detects own drift). A missing sibling prints a warning and exits 0, except under `--require-sibling` (acceptance mode).

### D8. Docker environment, ports, project name, slots

`compose.yaml` (`name: ${COMPOSE_PROJECT_NAME:?run through scripts/compose.sh or set COMPOSE_PROJECT_NAME}`), services `db` (`postgres:16.16-alpine`, the tag the siblings use), `pgbouncer` (profile `pooler`), `liquibase` (profile `migrate`, `mem_limit: 512m`, `LIQUIBASE_JAVA_OPTS=-Xmx256m`, E3 OQ-E3-3), `local-instance` (profile `local`, builds `services/local-instance`). The standby pair (two PostgreSQL containers 55437 and 55438) is built by M08 in `deploy/standby/` with its own project; this change only reserves the two ports.

| Variable | Default | Used by |
|---|---|---|
| `MFL_DB_PORT` | 55436 | PostgreSQL |
| `MFL_PGBOUNCER_PORT` | 56436 | PgBouncer |
| `FISCAL_CONFIG_PORT` | 3400 | `services/fiscal-config` dev server |
| `LOCAL_INSTANCE_PORT` | 3401 | local-instance container and dev run |
| `CLOUD_INSTANCE_PORT` | 3402 | `services/cloud-instance` dev server |
| `OUTBOX_PORT` | 3403 | `services/outbox` dev server |
| `FISCAL_CONSOLE_PORT` | 4204 | `ng serve` of `web/` |

All bound to `127.0.0.1`. `scripts/ports.json` is the single source (7 variables). It has a `reserved` list of ports used by other repositories (18: the 11 of E3 plus the 7 POS ports 55435, 56435, 4203, 3300, 3301, 3302, 3303) and a `laneReserved` list (2: 55437 and 55438, the standby pair of lane L13). Recomputed: the 11 Phase 1 ports are 55432 to 55434, 56432 to 56434, 3100, 3200, 3209, 4201, 4202. No MFL default is in either list. `scripts/check-ports-free.mjs <variable>...` is the POS script (copy of the E3 design; it fails naming the variable).

Project name: `scripts/compose-project-name.mjs` as E3 with prefix `mfl-` (`mfl-<job directory>` inside a linked worktree, `mfl-<branch>` otherwise; the orchestrator sets `COMPOSE_PROJECT_NAME=027-cc-suit-mfl` at wave start). `scripts/compose.sh` is the only caller of `docker compose`.

Databases and roles in one container (one per lane that needs one, plan section 1): migrator `mfl_migrator`; databases `mfl_fiscal` (L4), `mfl_local` (L6), `mfl_cloud` (L11), `mfl_outbox` (L12); application roles `mfl_fiscal_app`, `mfl_local_app`, `mfl_cloud_app`, `mfl_outbox_app` (4); all roles `NOSUPERUSER NOBYPASSRLS NOCREATEROLE NOCREATEDB`, only the migrator owns schema objects, `CONNECT` revoked from `PUBLIC`, cross-database connection refused. Development placeholders only.

Slots: `scripts/with-docker-slot.sh` is byte-identical to the POS file (E3 D6, seven scenarios). Whichever of E3 and E6 is built first writes it from the E3 spec; the other copies it with `cp -p` and the identity test compares both when `../CC_SUIT_POS` exists, and otherwise compares the file hash with the one in `docs/docker-slots.md` (OQ-E6-9).

Liquibase masters with reserved ranges (file names `NNNN-slug.sql`, ids `NNNN-slug`), `ranges.json` next to each master, empty folders carry `.gitkeep`:

| Service (database) | Folder | Range | Owner lane |
|---|---|---|---|
| fiscal-config (`mfl_fiscal`) | `core/` | 0001 to 0099 | L4 |
| fiscal-config | `numbering/` | 0100 to 0199 | L4 |
| fiscal-config | `provisioning/` | 0200 to 0299 | L16 (OQ-E6-3 amendment) |
| local-instance (`mfl_local`) | `core/` | 0001 to 0099 | L6 |
| local-instance | `audit/` | 0100 to 0199 | L6 |
| cloud-instance (`mfl_cloud`) | `core/` | 0001 to 0099 | L11 |
| cloud-instance | `audit/` | 0100 to 0199 | L11 |
| outbox (`mfl_outbox`) | `core/` | 0001 to 0099 | L12 |
| outbox | `registry/` | 0100 to 0199 | L12 |

9 folders, 4 masters. The extension lanes (L12 registry-client, L13 standby, L16 provisioning on the two instances) own no changelog folder in the instance services in the plan table. The default is that they need none (standby replicates the whole database physically, the registry client keeps state in `outbox`, the delivery state lives in `fiscal-config`). If one finds it needs a table, that is a spec update of this change that adds a folder and a range (finding F-4).

### D9. Lane ownership file and check

`ownership.json` (E3 D7 format) with lanes from `parallel-plan.md` section 6, MFL table: `0B` (wave 0; E6, E7, E7b), `L3` (1; M01, M02), `L4` (1; M03, M04), `L6` (2; M05, M06), `L11` (3; M07), `L14` (3; M13), `L12` (4; M09, M10), `L13` (4; M08), `L16` (5; M11, M12), and the pseudo-lane `orchestrator`: 9 lanes plus 1. The check script is the E3 script with the MFL file; the spec restates it because the POS copy is not an S-1 contract. `jsonKeys` is not used: the only web lane (L14) owns both catalogues whole.

| Lane | Include | Exclude |
|---|---|---|
| `0B` | `**` | `vendor/**` |
| `L3` | `packages/signing-cl/**`, `packages/country-cl/**`, `scripts/check-bridge-parity.sh`, `scripts/generate-bridge-vectors.mjs` | none |
| `L4` | `packages/cloud-kit/**`, `packages/numbering/**`, `services/fiscal-config/**`, `db/roles/**` | `services/fiscal-config/src/provisioning/**`, `services/fiscal-config/db/changelog/provisioning/**` (amendment), `services/fiscal-config/openapi/**` |
| `L6` | `packages/mfl-core/src/engine/**`, `packages/mfl-core/src/audit/**`, `packages/mfl-core/src/limits/**`, `packages/mfl-core/src/pg/**`, `services/local-instance/**` | `services/local-instance/src/extensions/**`, `services/local-instance/openapi/**` |
| `L11` | `services/cloud-instance/**` | `services/cloud-instance/src/extensions/**`, `services/cloud-instance/openapi/**` |
| `L14` | `web/src/app/features/**`, `web/e2e/**`, `web/src/assets/i18n/**` (amendment) | none |
| `L12` | `services/outbox/**`, `services/local-instance/src/extensions/registry-client/**`, `services/cloud-instance/src/extensions/registry-check/**` | `services/outbox/openapi/**` |
| `L13` | `services/local-instance/src/extensions/standby/**`, `deploy/standby/**`, `packages/mfl-core/src/standby/**` | none |
| `L16` | `packages/mfl-core/src/levels/**`, `services/fiscal-config/src/provisioning/**`, `services/fiscal-config/db/changelog/provisioning/**` (amendment), `services/local-instance/src/extensions/provisioning/**`, `services/cloud-instance/src/extensions/provisioning/**` | none |

`forbiddenForLanes` (every lane except `0B` and `orchestrator`): `package-lock.json`, `web/package-lock.json`, `package.json`, `vendor/**`, `tsconfig.base.json`, `tsconfig.paths.json`, `eslint.config.mjs`, `eslint.boundaries.config.mjs`, `jest.config.base.cjs`, `test-support/**`, `.githooks/**`, `scripts/**`, `ownership.json`, `compose.yaml`, `docker/**`, `docs/**`, `CLAUDE.md`, `web/src/app/core/**`, `web/src/app/shared/ui/**`, `web/core-manifest.sha256`, `packages/fiscal-port/**`, `packages/test-signer/**`, `packages/mfl-core/src/ports/**`, `services/*/openapi/**`. The last four are the frozen contracts and ports: after wave 0 nobody edits them in a lane. Lane `L3` carries `allowForbidden: ["scripts/check-bridge-parity.sh", "scripts/generate-bridge-vectors.mjs"]`, the two files plan section 6 gives it inside `scripts/**` (the check lets a path named literally in `allowForbidden` pass the forbidden list).

The exclusions of `services/*/openapi/**` in the rows above are redundant with the forbidden list and kept so that the overlap test reads the row exactly. The amended entries are marked `"amendment": "OQ-E6-3"` in the file so the orchestrator can accept or reject them at the S-3 review without reading the code.

**Wave 1 prep (orchestrator, 2026-12-09).** (O1) L16 owns `services/fiscal-config/src/provisioning/**` but the routing belongs to L4. The extension point is pre-created and wired once: `src/provisioning/index.ts` exports an empty `provisioningRoutes` list (re-exported by `src/index.ts`, the only router file of the stub) and `src/provisioning/functions.yml` is an empty functions map that `serverless.yml` includes once as `functions: [ ${file(./src/provisioning/functions.yml)}, {health} ]`. L16 edits only those two files, which its `src/provisioning/**` glob owns. (O2) The L4 include `db/**` was wider than the plan row "db/ roles for mfl_fiscal" and gave L4 the shared `db/templates/tenant-table.sql`; it is narrowed to `db/roles/**` (the plan fixture path `db/roles/mfl_fiscal.sql`; the role bootstrap that exists today is `docker/initdb/01-roles.sql`, forbidden for lanes). No existing test broke, so no amendment entry is needed. (O3) Dependency and lockfile changes in any workspace `package.json` go through the orchestrator (`docs/onboarding-lanes.md`).

### D10. Key-boundary guard

What leaves this repository for POS is `packages/fiscal-port` and `packages/test-signer` (architecture D-3 row 4; E7 builds `scripts/export-fiscal-port.mjs`). The guard `scripts/check-no-key-deps.mjs` has three checks:

1. **Dependency closure.** From the roots `packages/fiscal-port` and `packages/test-signer` follow `dependencies`, `peerDependencies`, `optionalDependencies` and `devDependencies` through the workspace graph and the root lockfile (`packages` map). The closure must not contain a banned name: `@cc-suit/mfl-signing-cl`, `@cc-suit/country-cl`, `@cc-suit/mfl-core`, `@cc-suit/numbering`, `@cc-suit/cloud-kit`, `node-forge`, `xml-crypto`, `xmldsigjs`, `xmlbuilder2`, `jsrsasign`, `pkijs`, `@peculiar/x509`, `@aws-sdk/client-kms` (13 names), and the runtime closure (all fields except `devDependencies`) must be a subset of `scripts/shippable-allowlist.json`, which starts as `["@cc-suit/fiscal-port","@cc-suit/test-signer"]`; each entry added later carries a `reason`. The failure prints the path from the root to the offender.
2. **Source markers.** Every file under the two packages (excluding `node_modules` and `dist`) is scanned for the two text markers `-----BEGIN ` (any PEM block) and `RSASK` (the private-key tag of a CAF) and the eleven code markers `createPrivateKey`, `createSign`, `createSecretKey`, `generateKeyPair`, `generateKeyPairSync`, `privateEncrypt`, `privateDecrypt`, `KeyObject`, `subtle.sign`, `subtle.importKey`, `subtle.generateKey` (13 markers; the phrase `PRIVATE KEY` alone is not a marker, so documentation may say it). The scan prints file, line and marker, never the line.
3. **Shippable file list.** `assertShippable(paths)` (exported, called by E7's export script) rejects any path whose basename matches `*.pem|*.p12|*.pfx|*.key|*.jks|*.keystore|*.crt|*.cer|*.der|.env*|caf*.xml` or that sits outside the two packages.

ESLint boundaries (`eslint.boundaries.config.mjs`) add: `@cc-suit/mfl-signing-cl` may be imported only from `packages/country-cl`, `services/local-instance`, `services/cloud-instance` and `services/fiscal-config` (CAF and certificate parsing at import time is a fiscal-config need, OQ-E6-6); `packages/fiscal-port`, `packages/test-signer` and `packages/numbering` import no other workspace except `@cc-suit/fiscal-port` (test-signer); `pg` only in `packages/mfl-core/src/pg/**` and `services/*/src/db/**`; `web/` imports nothing outside `web/`; no relative import crosses a workspace root. Each rule has a failing fixture first.

### D11. Drift checks

Shared files: `scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` exits 0 (script copied from MAESTRA, default sibling list unchanged; E8 adds POS and MFL to the three Phase 1 repos in wave 5). Console core: D7. Vendor (S-1 amendment A-20, MFL part): two folders, both created by this change and both owned by it as a mechanism.

| Folder | Source | Files | At the start |
|---|---|---|---|
| `vendor/k2/` | `../CC_SUIT_ADMIN`, `contracts/k2/**`, read **at tag `k2-device-v1.0.0`** (the E1 release; on ADMIN `main` of 2026-12-04 the folder holds 3 files, the tag adds the device-credential files) | read from the tag at copy time | `PENDING` marker, empty `VENDOR_MANIFEST.sha256` |
| `vendor/k1/` | `../CC_SUIT_ADMIN`, `contracts/k1/**` (the four tenant lifecycle event schemas, `tenant-state` and `examples/`; path verified on ADMIN `main` on 2026-12-04: 10 files, so no other K1 path is needed) | read from the sibling checkout at copy time | `PENDING` marker, empty `VENDOR_MANIFEST.sha256` |

Counts are the values of 2026-12-04; the manifest and the sibling, not this table, are the authority and the tests read them. Layout, `VENDOR_MANIFEST.sha256` (`<sha256-hex>  <path relative to the vendor folder>`, sorted with `LC_ALL=C`, no header) and `VENDOR_SOURCE.json` follow the POS pattern of `pos-terminal-scaffold` D3 (source-relative paths, so `vendor/k2/contracts/k2/...`). `scripts/check-vendor-drift.sh [--write <folder> <source-dir>] [--require-siblings] [<folder>...]` has one entry per folder (the table above is its data) and does: (1) integrity of the folder against its manifest; (2) sibling comparison, which for `k2` reads the sibling **at the tag** through `git` (not the working tree) and for `k1` reads the sibling checkout; (3) a missing sibling or a missing tag prints a warning and passes, `--require-siblings` fails; (4) a folder with `PENDING` is reported `pending` and passes with a warning, `--require-siblings` fails on it; (5) exit 0 pass, 1 drift or missing manifest, 2 usage; contents are never printed. Root script `check:vendor-drift`, one step in `verify` and `verify:fast` (D12).

Who does what: **E6 creates** the two folders with their marker and empty manifest, the script, its tests and the root script (the placeholder files are committed with the lane identity `orchestrator` because lane `0B` excludes `vendor/**` in the ownership table, D9; the rule "nobody edits `vendor/**` in a lane" is unchanged). **The orchestrator makes the copy commit at the end of wave 0, after E1 merges** (gate W0): `check-vendor-drift.sh --write` for each folder, which removes `PENDING`, writes the manifest and `VENDOR_SOURCE.json`. Lanes never create or edit them. M03, M06 and the other consumers read `vendor/k2/` and `vendor/k1/`; the path `contracts/consumed/k2/` is not used in MFL. The sentence in M03's proposal that M03 adds the copy mechanism is superseded by this paragraph (M03 is not edited here). The bridge parity script (`check:bridge-parity`) exists as a stub that prints `PENDING: M01` and exits 0, because lane L3 may not edit root `package.json` (forbidden list) and the npm script name must exist before it starts.

### D12. Verify chain and fixed scripts

The 29 root scripts: `typecheck`, `lint`, `test:unit`, `test:db`, `test:isolation`, `test`, `db:up`, `db:down`, `db:destroy`, `db:migrate`, `db:reset`, `check:service-changelogs`, `check:secrets`, `check:openapi`, `check:shared-drift`, `check:no-key-deps`, `check:bridge-parity`, `check:ownership`, `check:ports`, `check:i18n`, `check:core-drift`, `check:vendor-drift`, `check:image`, `web:test`, `web:build`, `check:web-build`, `verify`, `verify:fast`, `prepare`. Lane 0B adds more scripts in E7 (`export:fiscal-port`, `check:fiscal-port-frozen`) because it may edit `package.json`; the scaffold test asserts that the 28 names exist, not that no other exists.

`verify:fast` (15 steps, no Docker), in order: node major, typecheck, lint, secrets, service changelogs, openapi lint, shared drift, key guard, bridge parity, ownership, i18n, core drift, vendor drift, unit tests, web tests. `verify` is `verify:fast` then web build, web build check, image check and database tests (19 steps; the last two through the slot script). Jest scripts carry `--maxWorkers=2`, database scripts `--runInBand`.

### D13. Documentation and `CLAUDE.md`

`CLAUDE.md` has the nine headings of E3 D10 (`Purpose and boundaries`, `Where the specifications live`, `Working rules`, `Commands`, `Workspace layout`, `Vendor rules`, `Lane rules`, `Docker and ports`, `Security rules`), the relative link `../CC_SUIT_SPECS`, and states: this repo holds key-bearing code; nothing in `packages/fiscal-port` and `packages/test-signer` may import it; no key, certificate, CAF or `.env` is ever committed (test helpers generate them at run time); only the orchestrator commits the two lockfiles; nobody edits `vendor/**` in a lane. `docs/dev-environment.md`, `docs/docker-slots.md`, `docs/onboarding-lanes.md` belong to lane 0B. Verification reports of every change are written in the specs workspace (`openspec/changes/<change>/reports/`), not in `CC_SUIT_MFL`.

## What differs from E3

| Topic | POS (E3) | MFL (E6) | Why |
|---|---|---|---|
| Workspace globs | `apps/*`, `packages/*`, `services/*` | `packages/*`, `services/*` | no app; the console is `web/` with its own lockfile (OQ-E6-2) |
| Workspaces | 14 | 11 | |
| Express service | `branch-server` (no key, no signing) | `local-instance` (key-bearing from M06) | image scan bans key material, not module names |
| Key guard | `check-no-key-deps` over `apps/terminal`, `fiscal-client`, `branch-server` | `check-no-key-deps` over the two packages exported to POS, plus source markers and a shippable list | the roles are reversed: POS must not reach the keys, MFL must not leak them |
| Vendor folders | four at the start | two, `k1` and `k2`, created `PENDING` here and populated by the orchestrator at the end of wave 0 (A-20) | MFL consumes the K1 and K2 contracts only |
| Ports | 7 POS variables | 7 MFL variables, standby pair reserved | |
| Liquibase | sync (4 folders), gateway (1) | fiscal-config (3), local-instance (2), cloud-instance (2), outbox (2) | |
| Console | no console in POS | `web/` shell with one-way core drift | architecture D-6 |
| Ports of the domain | store ports | instance ports with a conformance suite | plan 3.2 |
| Lane table | 11 lanes + orchestrator | 9 lanes + orchestrator | |
| Frozen folders | none beyond vendor | fiscal-port, test-signer, ports, openapi forbidden to lanes | contract-first |

## Findings for the S-1 reviewer

These are plan or contract points the writer met and did not resolve alone (brief: do not add a port or contract that is not in an S-1 contract).

- **F-1** `parallel-plan.md` section 6: lane L16 (M12) owns `services/fiscal-config/src/provisioning/**` but its Liquibase folder `db/changelog/provisioning/` falls under L4's `services/fiscal-config/**`. Amendment applied in `ownership.json` (marked) and needs confirmation.
- **F-2** Lane L14 (M13) owns `web/src/app/features/**` and `web/e2e/**` and needs the i18n catalogues (`web/src/assets/i18n/*.json`) and a route for the alerts area. Amendment applied for the catalogues; the route stub is built here (ninth area).
- **F-3** Lane L3 owns two files inside `scripts/**`, which is otherwise forbidden to lanes. Handled by `allowForbidden` and by the pre-created script name `check:bridge-parity`.
- **F-4** The extension lanes (L12, L13, L16) own no changelog folder in the instance services. Default: none needed.
- **F-5 (resolved)** `pos-mfl-fiscal-port` (E7) now says "any other route under `/fiscal/v1/` answers `UNKNOWN_OPERATION`" (S-1 review). Paths outside `/fiscal/v1/`, such as `/instance/v1/` of E7b, belong to the host server.
- **F-6 (resolved)** The fourth service is `services/outbox` everywhere (OQ-E6-1).
- **F-7** E7's design text `Needed but not in an S-1 contract` item 5 asks for `ai-specs/agents/cc-mfl-agent.md` and the MFL `CLAUDE.md`. `CLAUDE.md` is built here. The agent file is outside this repo and outside this change (doc-updates item).

## Measurements at the lane gate (2026-12-09, lane 0B)

- Resolved versions: Node 22.22.3 on the host, image `node:22.22-alpine` (three stages), PostgreSQL `postgres:16.16-alpine`, Liquibase `4.29`, TypeScript 5.9.3, Jest 29.7.0, ESLint 9.39.5, Express 5.3.0, Angular `^21.2.0`. Local-instance image `cc-suit-mfl-local-instance:local`: 165 MB.
- Liquibase peak memory seen by `docker stats` during `db:migrate` (0 change sets): 90 MiB of the 512 MiB limit (`-Xmx256m`).
- 11 npm workspaces (`packages/*`, `services/*`) plus `web/`; key guard: 2 roots, runtime closure of 2 packages, 0 markers.
- Full `npm run verify`: 19 steps, 364 s on the host with Docker; DB state before and after the DB tests is identical (4 application databases plus `postgres`, 5 application roles plus `postgres`, only Liquibase tables).
- `check-lane-ownership.mjs 0B` reports 4 paths outside the lane: `vendor/k1/PENDING`, `vendor/k2/PENDING` and the two `VENDOR_MANIFEST.sha256` placeholders, committed by the orchestrator identity (A-20); they are not lane 0B files.
- Findings for later changes: (1) a test that collects state in one `it` and asserts it in the last `it` fails under `jest --randomize`; use `afterAll` (fixed in `tests/openapi/no-export.test.ts`); (2) `--testPathPattern` with `--selectProjects unit` at the root ran all 73 suites in this repository, so target a workspace by `cd packages/<name> && npx jest`; (3) the mutation spot check of a shared file is detected by `check-shared-drift.sh`, not by its Jest test (the test uses temporary copies).

## Risks of this change

| Risk | Effect | Mitigation in this change |
|---|---|---|
| Skeleton misses a shared file | Two lanes edit the same file in wave 1 | `ownership.test` fails when a skeleton file has two same-wave owners; Phase A gate reviewer reads the skeleton |
| Ports are wrong for PostgreSQL | M05 and M06 rework | Conformance suite with interleaved transactions and 5 mutants; PostgreSQL adapter runs the same file |
| `KeyCustody` too narrow for the signing library | M01 or M06 cannot sign through the handle | OQ-E6-4; spec update of this change before wave 2; the fake proves only the shape |
| A signing library enters the exported packages | Terminals hold key code (R-5) | Three-part guard, run in `verify` and by E7's export script |
| Docker memory (R-14) | Verify kills Docker | Slot script, Liquibase cap, `--maxWorkers=2`, `--runInBand` |
| Console core copied then sibling moves on | One-way drift fails MFL | Known cost of the MAESTRA policy; the failure message names the files to recopy |
| Two scaffolds write the slot script differently | Two Docker budgets | Identity test across repos (OQ-E6-9) |

## Open questions

| Id | Question | Default taken |
|---|---|---|
| OQ-E6-1 | Directory name of the outbox and registry service | `services/outbox` (plan, architecture, ownership table, E7b paths), closed by the S-1 review |
| OQ-E6-2 | Is `web/` an npm workspace? | No: own `package.json` and lockfile, like the three consoles |
| OQ-E6-3 | Accept the three ownership amendments (L16 changelog folder, L14 i18n catalogues, 0B exclusion of `vendor/**`)? | Accepted by the S-1 review and written into `parallel-plan.md` section 6 (the marks in `ownership.json` stay as provenance) |
| OQ-E6-4 | Is an opaque `KeyHandle` plus `Signer.sign(input)` enough for the signing library (RSA-SHA1 over a key in function memory)? | Yes for the skeleton. M01 or M06 raise a spec update if the library needs a scoped callback |
| OQ-E6-5 | Does the extension host need hook points (before assign, after commit)? | No; capabilities, routes, provided ports and lifecycle only |
| OQ-E6-6 | Which workspaces may import `signing-cl`? | `country-cl`, `local-instance`, `cloud-instance`, `fiscal-config` |
| OQ-E6-7 | Liquibase memory cap | `mem_limit: 512m`, `-Xmx256m` as E3; measured in task 4.9, raise by spec update on exit 137 |
| OQ-E6-8 | Node image tag | Node 22 Alpine of the `.nvmrc` minor, recorded in `docs/dev-environment.md` at task time |
| OQ-E6-9 | Who writes the slot script first, E3 or E6? | Whoever lands first writes it from the E3 spec; the other copies it |
| OQ-E6-10 | Ninth console area `alerts` | Added; `overview` is not added (default route redirects to `legal-entities`) |
| OQ-E6-11 | `/healthz` of the container against `GET /instance/v1/health` of E7b | `/healthz` is liveness only; M06 may alias |
| OQ-E6-12 | Move the audit hash input to canonical JSON later? | No: the delimiter form of D3 is the contract of the store; changing it is a spec update |
