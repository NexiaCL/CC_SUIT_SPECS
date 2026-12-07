# Capability: no-key-on-terminal

Guards for risk R-5 and Phase 2S criterion 3 (terminals hold no key). Design D1 and the risk table. The device key of the terminal (E1) is not a fiscal key and is checked by E4 and P04.

## ADDED Requirements

### Requirement: No signing or certificate library in the terminal graph
The dependency graph of `apps/terminal` and of `packages/fiscal-client` SHALL contain none of `signing-cl`, `node-forge`, `xml-crypto`, `jsrsasign`, `pkijs`, `xmldsigjs`, `@peculiar/x509`, and `check:no-key-deps` of E3 SHALL pass.

#### Scenario: Banned list
- **WHEN** the test reads the lockfile reachability for the two roots
- **THEN** none of the 7 names SHALL be reachable

#### Scenario: Package manifest
- **WHEN** `packages/fiscal-client/package.json` is read
- **THEN** it SHALL have no dependency from the banned list and no dependency on `@cc-suit/pos-core`

#### Scenario: Script runs
- **WHEN** `npm run check:no-key-deps` runs
- **THEN** it SHALL exit 0

### Requirement: No key material after signing
After 100 signings through the test signer, the SQLite file and its WAL, the captured logs and events, every journal entry and a heap snapshot of the test process SHALL contain none of the markers `-----BEGIN`, `PRIVATE KEY`, `CERTIFICATE`, `<RSASK>`, `<RSAPUBK>`, `<CAF`, `RSAPK`, `p12`, and no 64-hex-digit run equal to a test key canary planted in the instance.

#### Scenario: Files and logs
- **WHEN** the store directory and the captured logs are scanned after the 100 signings
- **THEN** no marker SHALL be found

#### Scenario: Heap
- **WHEN** a heap snapshot is written and searched for the markers and the canary
- **THEN** none SHALL be found in strings owned by the client, the store or the journal (the instance's own canary lives in the signer object and is excluded by an allow-list naming the signer module)

#### Scenario: The scan can fail
- **WHEN** a planted `-----BEGIN PRIVATE KEY-----` string is written to the journal in a negative test
- **THEN** the scan SHALL find it and the test SHALL report the leak

#### Scenario: Responses carry no key
- **WHEN** the signed responses are scanned
- **THEN** `signed.data` SHALL be the test signer's public bytes and no member SHALL hold key material

### Requirement: The test signer is not in a production bundle
The terminal bundle SHALL contain no module of `@cc-suit/test-signer`, and the default policy SHALL require fiscal-grade documents.

#### Scenario: Bundle
- **WHEN** `check:terminal-build` runs after `terminal:build`
- **THEN** it SHALL find no test-signer module and no `features/**/testing` module

#### Scenario: Policy default
- **WHEN** the supervisor providers are installed with no override
- **THEN** `FISCAL_POLICY` SHALL be `{ requireFiscalGrade: true }`

#### Scenario: Test document refused
- **WHEN** the client talks to the test signer under the production policy
- **THEN** `requestDocument` SHALL return `NON_FISCAL_REFUSED` and no sale SHALL complete

### Requirement: Terminals reach the signer only through the instance API
The only network targets of the fiscal code SHALL be the instance base URLs of `TerminalConfig.fiscal` (P04, amendment A-27), and the terminal SHALL never call the bridge.

#### Scenario: Host allow-list
- **WHEN** the test records every URL requested during 100 signings, a probe cycle and a recovery pass
- **THEN** every host SHALL be one of the configured targets and none SHALL be a bridge host

#### Scenario: Static check
- **WHEN** the source of the terminal and of `packages/fiscal-client` is searched for the bridge API names (`signEnvelope`, `submitEnvelope`) and its base URL variable
- **THEN** none SHALL be found
