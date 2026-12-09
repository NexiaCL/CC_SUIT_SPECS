# Capability: vendor-copies-and-drift

`vendor/{pos-domain,k4,k9,fiscal-port,k2}` (5 folders) and `scripts/check-vendor-drift.sh`. Rule 1 of `architecture.md` D-3: nobody edits `vendor/**` in a lane; a change enters through the provider repository and an orchestrator copy commit that regenerates the manifest. Counts are the values on `main` of the providers on 2026-12-04; the tests read the provider checkout wherever it is present.

## ADDED Requirements

### Requirement: Vendor folders keep source-relative paths
Each vendor folder SHALL contain the provider files at their source-relative paths, so imports inside the copy stay byte-identical: `vendor/pos-domain/` holds the contents of `../CC_SUIT_MAESTRA/packages/domain/` (77 files); `vendor/k4/` holds `contracts/k4/**` (12 files), `tests/support/mock-terminal-client.ts` and `src/feed/canonical.ts` of `../CC_SUIT_MAESTRA` (14 files); `vendor/k9/` holds the 37 files listed in `../CC_SUIT_TENANT_ADMIN/contracts/k9/SHARED_MANIFEST.sha256` (14 under `contracts/k9`, 7 under `src/fleet-contract`, 16 under `test-support/k9`) and that manifest file; `vendor/fiscal-port/` holds the files of `../CC_SUIT_MFL/packages/{fiscal-port,test-signer}` after change `pos-mfl-fiscal-port` is tagged `fiscal-port-v1.0.0`, including `fiscal-port/terminal-api/terminal-api.v1.json`, the 7 terminal-facing operations of `pos-mfl-admin-api-contracts` (S-1 review: the export of `pos-mfl-fiscal-port` carries them, no second vendor folder). `vendor/k2/` (amendment A-20) holds `contracts/k2/**` of `../CC_SUIT_ADMIN` at the tag `k2-device-v1.0.0` (the K2 device credential fixtures of change `pos-device-credential-k2-extension`, E1); this change creates the folder with a `PENDING` marker, a `README.md` and its entry in the fixed source list of the drift script, and the orchestrator fills it with the copy commit at the end of wave 0, after E1 is merged (gate W0). Lanes never create or fill it, and the path `contracts/consumed/k2/` is not used in POS: every consumer reads `vendor/k2/`. The aliases `@cc-suit/fiscal-port`, `@cc-suit/fiscal-port/conformance`, `@cc-suit/fiscal-port/terminal-api` and `@cc-suit/test-signer` point into the fiscal-port folder.

#### Scenario: Copy equals source
- **WHEN** the copy test compares each vendor folder with its source path in the sibling checkout
- **THEN** the set of relative paths and every SHA-256 SHALL be equal, and no `.DS_Store`, `node_modules` or `dist` entry SHALL be copied

#### Scenario: K4 import resolves inside the copy
- **WHEN** the test compiles `vendor/k4/tests/support/mock-terminal-client.ts`
- **THEN** its import of `../../src/feed/canonical` SHALL resolve to `vendor/k4/src/feed/canonical.ts` and compile

#### Scenario: Provenance recorded
- **WHEN** the test reads `vendor/<name>/VENDOR_SOURCE.json` of the three populated folders
- **THEN** each SHALL have `source`, `sourcePath`, `sourceCommit` (40 hex characters or `null`), `fileCount` equal to the number of manifest lines, and `copiedAt` as an ISO 8601 UTC timestamp with milliseconds

### Requirement: Manifest per vendor folder
Each populated vendor folder SHALL have `VENDOR_MANIFEST.sha256` with one line `<sha256-hex>  <relative path>` per file (two spaces), sorted with `LC_ALL=C`, excluding the manifest and `VENDOR_SOURCE.json` themselves. The `vendor/k9` manifest SHALL list the same 37 paths and hashes as the provider's `contracts/k9/SHARED_MANIFEST.sha256`.

#### Scenario: Line format
- **WHEN** the manifest test reads `vendor/pos-domain/VENDOR_MANIFEST.sha256`
- **THEN** it SHALL have 77 lines, each matching `^[0-9a-f]{64}  \S.*$`, in sorted order

#### Scenario: K9 manifest equals the provider's
- **WHEN** the test diffs the paths and hashes of `vendor/k9/VENDOR_MANIFEST.sha256` against the copied provider manifest
- **THEN** the difference SHALL be empty

### Requirement: Drift check
`bash scripts/check-vendor-drift.sh [--require-siblings] [<folder>...]` SHALL check each folder in two ways: integrity (files present against the folder's manifest) and sibling (manifest against the hashes recomputed from the provider's source paths). It SHALL exit 0 when both pass, 1 on drift or a missing manifest, and 2 on a usage error, and SHALL never print file contents.

For the folder `fiscal-port` the source list is not kept in POS: the provider's export script `scripts/export-fiscal-port.mjs` of `../CC_SUIT_MFL` (list `packages/fiscal-port/vendor-files.json`, tag `fiscal-port-v1.0.0`, layout `fiscal-port/**`, `test-signer/**`, `VENDOR_MANIFEST.sha256`, `VENDOR_SOURCE.json`) is the single definition of the vendor set. `--write vendor/fiscal-port <mfl-dir>` runs it with `--out`; the sibling check runs it with `--check` and reports its problem lines as drift; the integrity check verifies the files against the `VENDOR_MANIFEST.sha256` of the export (same line format). The other folders keep the fixed source list of the script.

#### Scenario: Clean
- **WHEN** the check runs on the finished skeleton with all siblings present
- **THEN** it SHALL print one `ok` line for each of the 3 populated folders (`pos-domain`, `k4`, `k9`) and one `pending` line for each of `vendor/fiscal-port` and `vendor/k2`, and exit 0

#### Scenario: Edited vendor file
- **WHEN** a test changes one byte of `vendor/pos-domain/src/decimal.ts` in a temporary copy without regenerating the manifest
- **THEN** the check SHALL exit 1 naming `vendor/pos-domain/src/decimal.ts` and the reason `integrity`

#### Scenario: Added vendor file
- **WHEN** a test adds `vendor/k4/extra.ts`
- **THEN** the check SHALL exit 1 naming the file as not in the manifest

#### Scenario: Removed vendor file
- **WHEN** a test deletes `vendor/k9/contracts/k9/hint.v1.schema.json`
- **THEN** the check SHALL exit 1 naming the file as missing

#### Scenario: Provider moved on
- **WHEN** a test changes a source file in a temporary copy of the MAESTRA sibling
- **THEN** the check SHALL exit 1 naming the file and the reason `sibling`

#### Scenario: Sibling absent
- **WHEN** the check runs with `../CC_SUIT_TENANT_ADMIN` absent
- **THEN** it SHALL print a warning naming the sibling, still run the integrity check for `vendor/k9`, and exit 0

#### Scenario: Sibling required for acceptance
- **WHEN** the check runs with `--require-siblings` and one sibling is absent
- **THEN** it SHALL exit 1 naming the sibling

#### Scenario: Usage error
- **WHEN** the check runs with an unknown folder name
- **THEN** it SHALL exit 2 and list the five valid names (`pos-domain`, `k4`, `k9`, `fiscal-port`, `k2`)

### Requirement: Pending fiscal-port and k2 folders
Until change `pos-mfl-fiscal-port` is released and copied, `vendor/fiscal-port/` SHALL contain only a `PENDING` marker file and a `README.md` stating the source and the tag awaited (`fiscal-port-v1.0.0`). Until the orchestrator copy commit at the end of wave 0 (after E1 merges), `vendor/k2/` SHALL be in the same state, with the README naming `../CC_SUIT_ADMIN`, `contracts/k2/**` and the tag `k2-device-v1.0.0`. The drift check SHALL report each pending folder as pending and pass; with `--require-siblings` it SHALL fail. After the orchestrator copy commit the marker SHALL be removed and the folder SHALL be checked like the others.

#### Scenario: Pending passes normally
- **WHEN** the check runs and `vendor/fiscal-port/PENDING` exists
- **THEN** the output SHALL contain `pending` for that folder and the exit code SHALL be 0

#### Scenario: Pending fails acceptance
- **WHEN** the check runs with `--require-siblings` and `PENDING` exists
- **THEN** it SHALL exit 1 naming `vendor/fiscal-port`

#### Scenario: Terminal API file is covered
- **WHEN** `vendor/fiscal-port` is populated and one byte of `vendor/fiscal-port/fiscal-port/terminal-api/terminal-api.v1.json` changes with `VENDOR_MANIFEST.sha256` untouched
- **THEN** the drift check SHALL exit 1 naming that file, and a populated folder without that file SHALL exit 1 naming it

#### Scenario: K2 folder is pending with its source entry
- **WHEN** the test reads `vendor/k2/` and the source list of `scripts/check-vendor-drift.sh` on the finished skeleton
- **THEN** `vendor/k2/` SHALL contain only `PENDING` and `README.md`, the README SHALL name `../CC_SUIT_ADMIN`, `contracts/k2/**` and the tag `k2-device-v1.0.0`, the source list SHALL hold an entry `k2` for `../CC_SUIT_ADMIN` and `contracts/k2/**`, and the check SHALL print `pending` for `vendor/k2`

#### Scenario: K2 pending fails acceptance
- **WHEN** the check runs with `--require-siblings` and `vendor/k2/PENDING` exists
- **THEN** it SHALL exit 1 naming `vendor/k2`

#### Scenario: K2 copy by the orchestrator only
- **WHEN** `--write vendor/k2 ../CC_SUIT_ADMIN` runs in a temporary copy with `FACTORY_LANE` unset or `orchestrator`, then the check runs, and then `FACTORY_LANE=L1` is set and `--write vendor/k2 ../CC_SUIT_ADMIN` runs again
- **THEN** the first run SHALL write `VENDOR_MANIFEST.sha256` and `VENDOR_SOURCE.json`, remove `PENDING`, and the check SHALL exit 0 with `ok` for `vendor/k2`; the second run SHALL exit 2 with the message that vendor copies are orchestrator-only

#### Scenario: K2 path is not used elsewhere
- **WHEN** the test searches the tracked files of the skeleton for the path `contracts/consumed/k2`
- **THEN** it SHALL find 0 matches

#### Scenario: Populated without a manifest
- **WHEN** `PENDING` is absent and the folder holds files but no `VENDOR_MANIFEST.sha256`
- **THEN** the check SHALL exit 1 naming the missing manifest

### Requirement: Copy mode writes the manifest
`bash scripts/check-vendor-drift.sh --write <folder> <source-dir>` SHALL copy the files of the folder's fixed source list from `<source-dir>`, write `VENDOR_MANIFEST.sha256` and `VENDOR_SOURCE.json`, and remove `PENDING` if present. It SHALL refuse to run inside a lane worktree whose lane id (environment `FACTORY_LANE`) is set and is not `orchestrator`.

#### Scenario: Write then check
- **WHEN** the test runs `--write vendor/k4 ../CC_SUIT_MAESTRA` in a temporary copy and then the check
- **THEN** the check SHALL exit 0 and the folder SHALL hold 14 files plus the two metadata files

#### Scenario: Lane cannot write
- **WHEN** `FACTORY_LANE=L2` is set and `--write` runs
- **THEN** the script SHALL exit 2 with the message that vendor copies are orchestrator-only

### Requirement: Frozen vectors run in Node and in a bare vm context
`npm run check:vectors` SHALL (1) run `node vendor/pos-domain/scripts/check-vectors.mjs`, which fails when an expected value of a frozen vector file of the current major version changed (the frozen file `conformance/frozen/v0.1.0.json` holds 59 vectors), (2) run the vendored library tests `vectors.test.ts`, `vector-compatibility.test.ts`, `second-environment.test.ts` (the bare `node:vm` run with no host globals) and `purity.test.ts` through a root Jest config `jest.vendor.config.cjs` that lives outside the vendor folder, and (3) run `vendor/pos-domain/scripts/build-bundles.mjs --out <temporary directory>` and evaluate the browser bundle in a bare `vm` context to confirm it defines the global `PosDomain`. Doc 3 section 5.3 asks for an N-1 rule on the library version; it is exercised by the skew matrix of change P23 (risk R-4), not here.

#### Scenario: Frozen vectors pass
- **WHEN** `npm run check:vectors` runs on the skeleton
- **THEN** step 1 SHALL report 59 vectors checked with 0 changed, and the command SHALL exit 0

#### Scenario: Library tests pass inside POS
- **WHEN** step 2 runs
- **THEN** the four named test files SHALL pass with 0 failures and 0 skipped

#### Scenario: Bundle runs in a bare context
- **WHEN** step 3 evaluates `pos-domain.browser.js` in a `vm` context created with no globals other than the language built-ins
- **THEN** the context SHALL define `PosDomain` and SHALL NOT define `process`, `Buffer` or `require`

#### Scenario: Tampered vector
- **WHEN** a test changes one expected value in a temporary copy of `frozen/v0.1.0.json`
- **THEN** step 1 SHALL exit 1 naming the vector id

#### Scenario: Vendor tests stay outside the lanes
- **WHEN** `jest.config.cjs` of any workspace is read
- **THEN** none SHALL include a path under `vendor/` in `testMatch`, so a lane test run never executes vendor tests, and only `jest.vendor.config.cjs` does

### Requirement: K4 consumer expectations list no cost field
The POS pipeline SHALL assert that the vendored K4 consumer expectation files (`vendor/k4/contracts/k4/consumer/terminal-pricing.expect.json` and `terminal-sale.expect.json`) contain no field whose name contains `cost`.

#### Scenario: No cost field
- **WHEN** the test walks both JSON files
- **THEN** it SHALL find 0 keys matching `/cost/i`

#### Scenario: A cost field is introduced upstream
- **WHEN** a test adds `"unitCost"` to a temporary copy of one file
- **THEN** the test SHALL fail naming the file and the key path
