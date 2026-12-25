# Capability: signing-library-copy

`packages/signing-cl/` of `../CC_SUIT_MFL`, package `@cc-suit/mfl-signing-cl`. Normative detail in `design.md` D1, D6.

## ADDED Requirements

### Requirement: Copied files are byte-identical to the bridge
The package SHALL contain the 18 files of `design.md` D1 (classes `identical`) under the same relative paths as `../DTE-SII-BRIDGE/src/`, and SHALL hold the adapted `src/utils/config.ts` exporting only `MAX_INLINE_RESPONSE_BYTES` and `responseInlineThresholdBytes`. `PARITY_MANIFEST.json` SHALL list the 19 files with their classes and SHA-256 values.

#### Scenario: Manifest matches the tree
- **WHEN** the manifest test hashes every file listed
- **THEN** each `sha256OfCopy` SHALL equal the hash of the file on disk and the manifest SHALL list exactly the files under `src/` except `index.ts`, `key-use.ts` and `test-support/**`

#### Scenario: Identical to the original
- **WHEN** the sibling `../DTE-SII-BRIDGE` is present and the test hashes each `identical` original
- **THEN** each SHALL equal `sha256OfBridgeOriginal` and `sha256OfCopy`

#### Scenario: Adapted file is minimal
- **WHEN** a test parses `src/utils/config.ts`
- **THEN** it SHALL export exactly two names and SHALL read no environment variable except `RESPONSE_INLINE_THRESHOLD_BYTES`

### Requirement: No network or cloud code
The package SHALL NOT contain or import envelope signing, dispatch, status query, SII authentication, SII upload, archive, notification, certificate loading from S3 or the router. No file SHALL import `@aws-sdk/*`, `node:http`, `node:https` or `https`.

#### Scenario: Absent files
- **WHEN** a test checks the bridge files named as "not copied" in `design.md` D1
- **THEN** none SHALL exist under `packages/signing-cl/src/`

#### Scenario: Import scan
- **WHEN** a test scans every `src/**/*.ts` import specifier
- **THEN** none SHALL match `@aws-sdk/`, `node:http`, `node:https` or `https`

### Requirement: Dependencies pinned to the bridge
`packages/signing-cl/package.json` SHALL declare `@xmldom/xmldom 0.9.12`, `bwip-js 4.11.4`, `fast-xml-parser 5.12.1`, `iconv-lite 0.7.3`, `node-forge 1.4.3` and `xml-crypto 6.4.0` as exact versions, and no other runtime dependency.

#### Scenario: Pins equal the bridge
- **WHEN** the test reads the dependency versions of the bridge `package.json` for the same six names
- **THEN** every version SHALL equal the pin of the package

#### Scenario: Never shipped to POS
- **WHEN** `npm run check:no-key-deps` runs
- **THEN** it SHALL exit 0 and `@cc-suit/mfl-signing-cl` SHALL NOT be in `scripts/shippable-allowlist.json`

### Requirement: The signature profile stays in one module
SHA-1 and RSA-SHA1 SHALL be referenced only in `src/utils/signature-profile.ts`. The profile SHALL NOT be reachable from a request field, an environment variable or configuration.

#### Scenario: One module
- **WHEN** a test greps `src/**` (except `utils/signature-profile.ts`) for code references to the profile (`createHash`, `createSign`, `createVerify`, `md.sha1`, `'sha1'` literals, `rsa-sha1` and `xmldsig#sha1` URIs)
- **THEN** it SHALL find no hit (the byte-identical copies `caf.service.ts` and `ted.service.ts` name `SHA1withRSA` in comments only; comments are not hits and the copies cannot be edited)

#### Scenario: No switch
- **WHEN** a test greps `src/**` for `process.env`
- **THEN** the only hit SHALL be `RESPONSE_INLINE_THRESHOLD_BYTES` in `utils/config.ts` and the `SCHEMA_VALIDATION_MODE` read of `services/schema-validation.service.ts` (fails closed to the structural gate; it is not a signature-profile switch)
