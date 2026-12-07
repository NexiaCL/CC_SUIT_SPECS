# Capability: fiscal-port-vendoring

How `pos-fiscal-port` is versioned, frozen and copied into `CC_SUIT_POS/vendor/fiscal-port/` with a hash manifest
and a drift check (architecture.md D-3, risk R-4). Details in `design.md` D11 and D12.

## ADDED Requirements

### Requirement: Names and versions
The contract SHALL be named `pos-fiscal-port` and versioned `MAJOR.MINOR.PATCH` starting at `1.0.0`. The version
SHALL be equal in `packages/fiscal-port/package.json`, `CONTRACT.json`, `packages/test-signer/package.json` and the MFL git tag `fiscal-port-v<version>`. The wire SHALL carry only the major as `apiVersion`.
`CONTRACT.json` SHALL state `contract`, `version`, `apiVersions`, `caseCounts` (port 63, plug-in 13) and
`errorCodeCount` (32) and `terminalApi` (`{ version, operations: 7 }`, see "Terminal-facing operations travel in the vendor set").

#### Scenario: Version agreement
- **WHEN** the unit test compares the four version sources
- **THEN** they SHALL be equal and `CONTRACT.json.caseCounts` SHALL equal the lengths of `listCases()` and of the plug-in case list

### Requirement: Terminal-facing operations travel in the vendor set
The 7 operations marked `x-terminal-facing` in `pos-mfl-admin-api-contracts` (`fetchDocumentBySigningKey`, `getLocalHealth`, `getLocalStatus`, `getCloudHealth`, `getCloudStatus`, `registerDevice`, `renewDeviceRegistration`) SHALL reach POS inside the same vendor set. The vendor set SHALL include `packages/fiscal-port/terminal-api/terminal-api.v1.json` and `packages/fiscal-port/terminal-api/README.md`, so the export writes them to `<dir>/fiscal-port/terminal-api/` and they are covered by `VENDOR_MANIFEST.sha256` and by the drift check. The JSON file is generated from the E7b OpenAPI files by the E7b script `scripts/extract-terminal-api.mjs` (E7b owns the script and the generated file; E7 owns the folder, the manifest and the release gate). `CONTRACT.json.terminalApi.version` is the version of that file and follows the compatibility rules below, with an added operation as MINOR. Before E7b is merged the folder SHALL hold only the README and `RELEASES.json` SHALL have no `1.0.0` entry.

#### Scenario: Export carries the terminal API
- **WHEN** the export runs on a checkout where E7b is merged
- **THEN** `<dir>/fiscal-port/terminal-api/terminal-api.v1.json` SHALL exist, be listed in `VENDOR_MANIFEST.sha256`, and list exactly the 7 operation ids above

#### Scenario: Release gate
- **WHEN** `check-fiscal-port-frozen.mjs` runs with a `1.0.0` entry in `RELEASES.json` and `terminal-api.v1.json` is missing or lists a number of operations other than `CONTRACT.json.terminalApi.operations`
- **THEN** it SHALL exit 1 naming the file

#### Scenario: Edited terminal API after release
- **WHEN** `terminal-api.v1.json` changes with no version bump after the `1.0.0` entry
- **THEN** the freeze check SHALL exit 1

### Requirement: Compatibility rules
A change SHALL be MAJOR when it renames or removes a field, changes a type or pattern, adds any request field,
adds a value to a closed enum, changes the meaning of an error code or `retryHint`, changes canonical JSON, the
hash rule, a route, a catalogue HTTP status, or a plug-in method signature. It SHALL be MINOR when it adds an
optional response field, an error code, a submission code, an optional capability or operation, or a case that
requires a new capability. It SHALL be PATCH for documentation, examples, a case asserting behaviour already
normative, or a fix that makes the test signer match the spec. Existing conformance cases SHALL NOT change or
disappear in a MINOR release. `CHANGELOG.md` SHALL state the level and the reason of every release.

#### Scenario: New optional response field
- **WHEN** a field is added to a response schema as optional
- **THEN** the release SHALL be at least MINOR and the unchanged conformance cases SHALL still pass

#### Scenario: New request field
- **WHEN** an optional field is added to a request schema
- **THEN** the freeze check SHALL require a MAJOR version because a request is a closed schema

### Requirement: Frozen release record
`RELEASES.json` SHALL map each released version to the SHA-256 of `CONTRACT_MANIFEST.sha256` and SHALL be
append-only. `scripts/check-fiscal-port-frozen.mjs` SHALL fail when: the version of `CONTRACT.json` is in
`RELEASES.json` and the digest of the current manifest differs; a released entry was removed or altered; the
version was lowered; or files of the vendor set changed with no new `CHANGELOG.md` entry for a higher version.
Before the first release there SHALL be no entry and the check SHALL pass. The release task SHALL add the
`1.0.0` entry as the last commit before the tag.

#### Scenario: Edited after release
- **WHEN** `RELEASES.json` contains `1.0.0` and a schema file changes with no version bump
- **THEN** the check SHALL exit 1 and name the changed file

#### Scenario: Entry removed
- **WHEN** a released entry is deleted from `RELEASES.json`
- **THEN** the check SHALL exit 1

#### Scenario: Pre-release
- **WHEN** `RELEASES.json` is empty and files change
- **THEN** the check SHALL exit 0 and only require that `CONTRACT_MANIFEST.sha256` is current

### Requirement: Vendor set, export and manifest
`packages/fiscal-port/vendor-files.json` SHALL list the vendor set: all of `packages/fiscal-port` and
`packages/test-signer`, except `tests/**`, `node_modules/**` and `dist/**`. `scripts/export-fiscal-port.mjs --out
<dir>` SHALL write `<dir>/fiscal-port/**`, `<dir>/test-signer/**`, `<dir>/VENDOR_MANIFEST.sha256` and
`<dir>/VENDOR_SOURCE.json` (contract, version, tag, files; no commit id and no date). The manifest SHALL have one line
per file, `<64 hex sha256>`, two spaces, the path relative to the vendor root with forward slashes, sorted in
byte order, LF line ends and one final LF, and SHALL NOT list itself. `--check <dir>` SHALL exit 1 on any
differing, missing or extra file or manifest line.

#### Scenario: Reproducible export
- **WHEN** the export runs twice into two empty directories
- **THEN** the two directories SHALL be byte-identical, including `VENDOR_MANIFEST.sha256`

#### Scenario: Manifest format
- **WHEN** `VENDOR_MANIFEST.sha256` is read
- **THEN** every line SHALL match `^[0-9a-f]{64}  [^ ].*$`, lines SHALL be sorted by path in byte order, and the file SHALL end with exactly one LF

#### Scenario: Extra file
- **WHEN** a file not in the vendor set is added under the exported folder
- **THEN** `--check` SHALL exit 1 naming the file

### Requirement: Verifier that travels with the copy
`fiscal-port/tools/verify-manifest.mjs <vendor-root> [--source <mfl-root>]` SHALL use only Node built-ins. Without
`--source` it SHALL check that every file under the vendor root matches its manifest line and that no file is
missing or extra. With `--source` it SHALL also recompute the manifest from the MFL checkout and require equality.
It SHALL exit 0 when equal, 1 on drift (printing each path with the expected and actual hash) and 2 on a usage
error. It SHALL NOT read the network and SHALL NOT write any file.

#### Scenario: Tampered vendored file
- **WHEN** one byte of `vendor-root/fiscal-port/schemas/v1/sign.request.schema.json` is changed
- **THEN** the verifier SHALL exit 1 and print that path with both hashes

#### Scenario: Source ahead of the copy
- **WHEN** the MFL checkout has a changed schema and the copy was not regenerated
- **THEN** `--source` SHALL exit 1 naming the file, while the check without `--source` SHALL exit 0

#### Scenario: Usage error
- **WHEN** the vendor root does not exist
- **THEN** the verifier SHALL exit 2

### Requirement: Requirements on the POS drift check
The consumer side (script and wiring owned by change E3, lane 0A) SHALL: run the verifier on `vendor/fiscal-port`
inside `npm run verify`, with `--source ../CC_SUIT_MFL` when the sibling exists and a printed warning when it does
not (an error in the Phase 2 acceptance run); fail when a file under `vendor/fiscal-port` changes and
`VENDOR_MANIFEST.sha256` does not; run `vendor/fiscal-port/fiscal-port/conformance` against
`vendor/fiscal-port/test-signer` in the POS pipeline; and keep `vendor/fiscal-port/test-signer` out of the terminal
production bundle. This change SHALL provide a fixture test that simulates a POS vendor folder in a temporary
directory and exercises these properties with the real verifier; it SHALL NOT edit any CC_SUIT_POS path.

#### Scenario: Simulated POS folder, clean
- **WHEN** the fixture test exports into a temporary folder and runs the verifier with and without `--source`
- **THEN** both SHALL exit 0

#### Scenario: Simulated POS folder, drift
- **WHEN** the fixture test changes one exported file and keeps the manifest
- **THEN** the verifier SHALL exit 1 in both modes

#### Scenario: Copy passes the suite
- **WHEN** the fixture test runs the conformance suite of the exported folder against the exported test signer
- **THEN** all 63 cases SHALL pass in the HTTP target

### Requirement: Release and copy sequence
The orchestrator SHALL release in this order: MFL `verify` green; entry added to `RELEASES.json` and
`CHANGELOG.md`; tag `fiscal-port-v1.0.0`; export into `../CC_SUIT_POS/vendor/fiscal-port`; one POS commit
`chore(vendor): fiscal-port v1.0.0`; POS `verify` green with the sibling present. Nobody SHALL edit
`vendor/fiscal-port` by hand; a lane that needs a change files a spec update against this change and the
orchestrator re-releases.

#### Scenario: Re-release after a defect
- **WHEN** a defect needs a contract change after `fiscal-port-v1.0.0`
- **THEN** a spec update to this change SHALL precede the code, the version SHALL be raised by the rule above, and a new copy commit SHALL follow

### Requirement: The vendor set lists the standard reason code constant
The vendor set (`vendor-files.json`, `CONTRACT_MANIFEST.sha256` and the exported `VENDOR_MANIFEST.sha256`) SHALL list `fiscal-port/src/credit-note-reasons.ts` (S-1 amendment A-15) together with the other `src/**` files of `packages/fiscal-port`, so that P11 reads the constant from `vendor/fiscal-port/` under the same manifest and drift check.

#### Scenario: Constant file is in both manifests
- **WHEN** the test reads `vendor-files.json` and the exported `VENDOR_MANIFEST.sha256`
- **THEN** both SHALL contain `credit-note-reasons.ts` under `fiscal-port/src/` (`packages/fiscal-port/src/` in the first), and the file SHALL contain none of the key markers of the scan

### Requirement: Key-free vendor set
The vendor set SHALL contain no private key, certificate, numbering authorization, password, secret or import of a
signing library. A test SHALL scan the set for `PRIVATE KEY`, `BEGIN CERTIFICATE`, `<RSASK>`, `<CAF`, `node-forge`
and `xml-crypto`, with an allow list limited to the scanner and the conformance strings that assert absence.

#### Scenario: Clean set
- **WHEN** the scan runs on the vendor set
- **THEN** it SHALL find no match outside the allow list

#### Scenario: Planted marker
- **WHEN** a test writes `-----BEGIN PRIVATE KEY-----` into a temporary copy of a source file
- **THEN** the scan SHALL fail naming the file
