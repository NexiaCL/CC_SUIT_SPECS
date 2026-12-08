# Capability: mfl-drift-and-key-guard

Shared-file drift against the other units, the K1 and K2 vendor copies (S-1 amendment A-20, MFL part), the guard that keeps `signing-cl` and key material out of everything shipped to POS (risk R-5), the import boundaries and the bridge parity stub. Rationale in `design.md` D10 and D11.

## ADDED Requirements

### Requirement: Shared files are byte-identical with the Phase 1 repositories
The repository SHALL contain the shared set of `../CC_SUIT_MAESTRA/scripts/check-shared-drift.sh` (`test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`, `scripts/check-secrets.sh`, `scripts/check-changelog.mjs`, `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, `.githooks/*`) byte-identical, and a `test-support/SHARED_MANIFEST.sha256` produced by that script. MFL-only needs SHALL live in other files (`tsconfig.paths.json`, `eslint.boundaries.config.mjs`, `scripts/check-service-changelogs.mjs`, `scripts/lint-openapi.mjs`, `scripts/check-no-key-deps.mjs`).

#### Scenario: Drift check passes with the three siblings
- **WHEN** `bash scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` runs with the siblings on `main`
- **THEN** it SHALL print `identical to` once per sibling and exit 0

#### Scenario: A shared file edited in MFL alone
- **WHEN** a test changes one byte of `tsconfig.base.json` in a temporary copy
- **THEN** the check SHALL exit 1 and name `tsconfig.base.json`

#### Scenario: Missing sibling is a warning
- **WHEN** the check runs with a sibling path that does not exist
- **THEN** it SHALL print a warning naming the sibling, skip it, and exit 0 if the others match

#### Scenario: Npm script uses the three siblings
- **WHEN** the test reads the script `check:shared-drift`
- **THEN** the script SHALL be `bash scripts/check-shared-drift.sh` with no path argument, so the shared script checks its default siblings `../CC_SUIT_ADMIN`, `../CC_SUIT_MAESTRA`, `../CC_SUIT_TENANT_ADMIN` and no path of POS or MFL (E8 adds those in wave 5). Reason (found in S1 of lane 0B): the shared `check-secrets.sh` rejects a `../` path in `package.json`, so the three paths cannot be written there

### Requirement: K1 and K2 vendor copies with a manifest and a drift script (S-1 amendment A-20)
The repository SHALL contain `vendor/k2/` (source `../CC_SUIT_ADMIN` `contracts/k2/**`, read at tag `k2-device-v1.0.0`) and `vendor/k1/` (source `../CC_SUIT_ADMIN` `contracts/k1/**`, the tenant lifecycle events), both created by this change. Each folder SHALL keep the provider files at their source-relative paths (for example `vendor/k2/contracts/k2/jwks.v1.schema.json`), SHALL have a `VENDOR_MANIFEST.sha256` (one line `<sha256-hex>  <relative path>`, two spaces, sorted with `LC_ALL=C`, excluding the manifest and `VENDOR_SOURCE.json`) and, once populated, a `VENDOR_SOURCE.json` (`source`, `sourcePath`, `sourceCommit` 40 hex characters or `null`, `fileCount`, `copiedAt`). `scripts/check-vendor-drift.sh [--write <folder> <source-dir>] [--require-siblings] [<folder>...]` SHALL hold one entry per folder (the two above) and the root script `check:vendor-drift` SHALL run it. Until the orchestrator copy commit each folder SHALL hold a `PENDING` marker and an empty manifest. The orchestrator SHALL make the copy commit at the end of wave 0, after E1 `pos-device-credential-k2-extension` has merged (gate W0); no lane SHALL create or edit these folders, and the path `contracts/consumed/k2/` SHALL NOT exist in this repository. This requirement is the owner of the copy mechanism for MFL: no later change adds it.

#### Scenario: Pending folders pass with a warning
- **WHEN** `bash scripts/check-vendor-drift.sh` runs before the copy commit (both folders hold `PENDING` and an empty manifest)
- **THEN** it SHALL print `pending` for `vendor/k1` and `vendor/k2`, warn, and exit 0, and with `--require-siblings` it SHALL exit 1 naming both folders

#### Scenario: Placeholders are what the spec says
- **WHEN** the scaffold test lists `vendor/`
- **THEN** it SHALL find exactly `vendor/k1/` and `vendor/k2/`, each with `PENDING` and an empty `VENDOR_MANIFEST.sha256` and nothing else, and no other folder

#### Scenario: K1 copy equals the sibling
- **WHEN** a temporary copy of `vendor/k1/` is populated with `--write vendor/k1 ../CC_SUIT_ADMIN` and checked
- **THEN** the set of relative paths and every SHA-256 SHALL equal `contracts/k1/**` of the sibling (10 files on ADMIN `main` of 2026-12-04; the test reads the sibling, not a literal), no `.DS_Store` SHALL be copied and the check SHALL exit 0

#### Scenario: K2 copy is read at the tag
- **WHEN** the sibling carries the tag `k2-device-v1.0.0` and the working tree of `contracts/k2/` has moved on after it
- **THEN** `--write vendor/k2` SHALL copy the files as they are at the tag, and the sibling check SHALL compare against the tag, not the working tree

#### Scenario: Missing tag is a warning
- **WHEN** the sibling has no tag `k2-device-v1.0.0`
- **THEN** the `k2` sibling check SHALL print a warning naming the tag and pass, and with `--require-siblings` it SHALL exit 1

#### Scenario: Drift is caught
- **WHEN** one byte of a populated vendor file changes with the manifest untouched, or a file is added or removed
- **THEN** the integrity check SHALL exit 1 naming the file; and when the provider moves on, the sibling check SHALL exit 1 naming the files

#### Scenario: Lanes cannot touch the folders
- **WHEN** lane `L4` changes `vendor/k2/README.md` or lane `0B` changes `vendor/k1/PENDING`
- **THEN** `check:ownership` SHALL exit 1 (`forbidden` and `excluded`); the placeholder commit and the copy commit are made with the lane identity `orchestrator`

#### Scenario: No consumed path and no alias
- **WHEN** the scaffold test searches the repository for the path `contracts/consumed/k2` and reads `tsconfig.paths.json`
- **THEN** it SHALL find no such path and no alias for `vendor/k1` or `vendor/k2`

#### Scenario: Vendor drift is in the chain
- **WHEN** `verify:fast` lists its steps
- **THEN** `vendor-drift` SHALL be step 13, after `core-drift` and before `unit-tests`

### Requirement: The packages exported to POS cannot reach key-bearing code
`npm run check:no-key-deps` (`scripts/check-no-key-deps.mjs`) SHALL check the two roots `packages/fiscal-port` and `packages/test-signer` in three ways. (1) The dependency closure, built from the `dependencies`, `peerDependencies`, `optionalDependencies` and `devDependencies` of the workspace graph and from the `packages` map of the root lockfile, SHALL contain none of the 13 banned names `@cc-suit/mfl-signing-cl`, `@cc-suit/country-cl`, `@cc-suit/mfl-core`, `@cc-suit/numbering`, `@cc-suit/cloud-kit`, `node-forge`, `xml-crypto`, `xmldsigjs`, `xmlbuilder2`, `jsrsasign`, `pkijs`, `@peculiar/x509`, `@aws-sdk/client-kms`, and the runtime closure (all fields except `devDependencies`) SHALL be a subset of `scripts/shippable-allowlist.json` (initially `@cc-suit/fiscal-port` and `@cc-suit/test-signer`; each later entry carries a `reason`). (2) Every file under the two packages (excluding `node_modules` and `dist`) SHALL contain none of the 13 markers `-----BEGIN ` and `RSASK` (text) and `createPrivateKey`, `createSign`, `createSecretKey`, `generateKeyPair`, `generateKeyPairSync`, `privateEncrypt`, `privateDecrypt`, `KeyObject`, `subtle.sign`, `subtle.importKey`, `subtle.generateKey` (code). (3) The exported function `assertShippable(paths)` SHALL reject a path outside the two packages and any basename matching `*.pem`, `*.p12`, `*.pfx`, `*.key`, `*.jks`, `*.keystore`, `*.crt`, `*.cer`, `*.der`, `.env*` or `caf*.xml`. The script SHALL print the path from the root to a banned name, or the file, line and marker, and SHALL never print the content of a line.

#### Scenario: Clean skeleton
- **WHEN** `npm run check:no-key-deps` runs on the skeleton
- **THEN** it SHALL exit 0 and report 2 roots, the size of the runtime closure (2 packages) and 0 markers

#### Scenario: Banned package reached directly
- **WHEN** a test adds `@cc-suit/mfl-signing-cl` as a dependency of `packages/test-signer` in a temporary copy
- **THEN** the check SHALL exit 1 and print `packages/test-signer -> @cc-suit/mfl-signing-cl`

#### Scenario: Banned package reached through a transitive path
- **WHEN** a test makes `packages/test-signer` depend on `@cc-suit/numbering` and `packages/numbering` depend on `node-forge`, in a temporary copy
- **THEN** the check SHALL exit 1 and print the path `packages/test-signer -> @cc-suit/numbering -> node-forge`

#### Scenario: Banned external only in devDependencies
- **WHEN** a test adds `xml-crypto` to `devDependencies` of `packages/fiscal-port`
- **THEN** the check SHALL exit 1 (the banned list covers every field)

#### Scenario: Unlisted runtime dependency
- **WHEN** a test adds `lodash` to `dependencies` of `packages/fiscal-port` and does not list it in the allow list
- **THEN** the check SHALL exit 1 naming `lodash` and the allow-list file; with an entry that has a `reason` the check SHALL pass, and with an entry without a `reason` it SHALL exit 1

#### Scenario: PEM header in a source file
- **WHEN** a test writes, at run time, a file under `packages/fiscal-port/src/` whose text contains the PEM header marker
- **THEN** the check SHALL exit 1 printing the file, the line number and the marker, and SHALL NOT print the line

#### Scenario: Code marker
- **WHEN** a test adds a line calling `createSign` under `packages/test-signer/src/`
- **THEN** the check SHALL exit 1 naming the file, line and `createSign`

#### Scenario: The phrase "private key" in documentation is allowed
- **WHEN** a README or a comment in the two packages contains the lower-case words `private key`
- **THEN** the check SHALL NOT report it

#### Scenario: Shippable list
- **WHEN** `assertShippable` receives `packages/fiscal-port/schemas/v1/sign.request.schema.json`, `packages/test-signer/src/index.ts`, `packages/fiscal-port/examples/cert.pem`, `packages/numbering/src/index.ts` and `packages/fiscal-port/.env.local`
- **THEN** it SHALL accept the first two and reject the other three, naming each with its reason (`key-like file name`, `outside the exported packages`, `key-like file name`)

#### Scenario: Mutation spot check
- **WHEN** the test mutates each of the three checks once (adds a banned name, adds a marker, passes a bad path) in a temporary copy
- **THEN** the check SHALL fail each time with a different message

### Requirement: Import boundaries are enforced by lint
`eslint.boundaries.config.mjs` SHALL forbid: importing `@cc-suit/mfl-signing-cl` from any workspace other than `packages/country-cl`, `services/local-instance`, `services/cloud-instance` and `services/fiscal-config`; any import from `packages/fiscal-port`, `packages/test-signer` or `packages/numbering` of another workspace except `@cc-suit/fiscal-port` (from `test-signer`); importing `pg` outside `packages/mfl-core/src/pg/**` and `services/*/src/db/**`; any import from `web/` of a path outside `web/`; and any relative import that crosses a workspace root.

#### Scenario: Signing library from a forbidden package
- **WHEN** a lint fixture imports `@cc-suit/mfl-signing-cl` from `packages/test-signer/src/x.ts`
- **THEN** `npm run lint` SHALL report the boundary rule for that file

#### Scenario: Signing library from an allowed package
- **WHEN** a fixture imports it from `packages/country-cl/src/x.ts`
- **THEN** no boundary error SHALL be reported

#### Scenario: Database driver outside its folders
- **WHEN** a fixture imports `pg` from `services/outbox/src/handlers/x.ts`
- **THEN** the rule SHALL report it, and the same import from `services/outbox/src/db/x.ts` SHALL pass

#### Scenario: Relative import across workspaces
- **WHEN** a fixture in `services/outbox/src/x.ts` imports `../../../packages/mfl-core/src/index`
- **THEN** the rule SHALL report it

#### Scenario: Console isolation
- **WHEN** a fixture in `web/src/app/x.ts` imports `../../../packages/fiscal-port/src/index`
- **THEN** the rule SHALL report it

### Requirement: Bridge parity script exists as a stub
`scripts/check-bridge-parity.sh` SHALL exist with the root script `check:bridge-parity`, print `PENDING: M01 (pos-mfl-signing-library-extraction)` and exit 0 while `packages/signing-cl/src/index.ts` is an empty barrel. Lane `L3` replaces its content (it is in that lane's `allowForbidden`).

#### Scenario: Stub passes
- **WHEN** `npm run check:bridge-parity` runs on the skeleton
- **THEN** it SHALL print the `PENDING` line and exit 0

#### Scenario: Stub is listed in the verify chain
- **WHEN** `verify:fast` lists its steps
- **THEN** `bridge-parity` SHALL be step 9, after `key-guard` and before `ownership`

### Requirement: Build artifacts hold no key material
The image check (capability `mfl-service-stubs`), the packaged Serverless artifacts and the built console SHALL be scanned with the same text markers (`-----BEGIN `, `RSASK`) and file-name patterns as the shippable list, and the scan helper SHALL be one function shared by the three checks.

#### Scenario: One scan helper
- **WHEN** the test greps the three check scripts for their scan call
- **THEN** all three SHALL call the same exported function of `scripts/lib/scan-artifacts.mjs`

#### Scenario: Planted marker is found in each artifact kind
- **WHEN** a test plants a file named `x.pem` in a temporary copy of each artifact (image layer listing fixture, unpacked serverless zip, web dist)
- **THEN** each scan SHALL report it
