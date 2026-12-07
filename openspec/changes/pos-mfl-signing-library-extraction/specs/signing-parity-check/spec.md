# Capability: signing-parity-check

`scripts/check-bridge-parity.sh` and the parity section of `packages/signing-cl/README.md`. Replaces the E6 stub. Normative detail in `design.md` D2.

## ADDED Requirements

### Requirement: Parity script fails on drift in either direction
`scripts/check-bridge-parity.sh` SHALL exit 0 when every `identical` file equals both the manifest and the bridge original. It SHALL exit 1 with `COPY_CHANGED <path>` when a copy differs from the manifest, `BRIDGE_CHANGED <path>` when the bridge original differs from the manifest, and `UNLISTED_FILE <path>` for a file under `src/` that is in neither the manifest nor the own-file list.

#### Scenario: Clean
- **WHEN** the script runs on the committed tree with the sibling present
- **THEN** it SHALL print `signing-cl parity: 17 identical, 1 adapted` and exit 0

#### Scenario: Copy edited
- **WHEN** one byte of `packages/signing-cl/src/services/ted.service.ts` changes (temporary copy of the repository in the test)
- **THEN** the script SHALL exit 1 naming `COPY_CHANGED services/ted.service.ts`

#### Scenario: Bridge edited
- **WHEN** a temporary copy of the bridge sibling has one byte changed in `src/utils/signature-profile.ts`
- **THEN** the script SHALL exit 1 naming `BRIDGE_CHANGED utils/signature-profile.ts` and the message SHALL name `packages/signing-cl/README.md`

#### Scenario: Unlisted file
- **WHEN** a file `src/services/extra.ts` is added
- **THEN** the script SHALL exit 1 naming `UNLISTED_FILE services/extra.ts`

### Requirement: Missing sibling is a warning, required in acceptance
Without `../DTE-SII-BRIDGE` the script SHALL print a warning and exit 0. With `PARITY_REQUIRE_SIBLING=1` it SHALL exit 2.

#### Scenario: Warning
- **WHEN** the sibling path is absent and the variable is unset
- **THEN** the exit code SHALL be 0 and the output SHALL contain `WARN`

#### Scenario: Required
- **WHEN** the sibling path is absent and `PARITY_REQUIRE_SIBLING=1`
- **THEN** the exit code SHALL be 2

### Requirement: Wired into verification and documented
`npm run check:bridge-parity` SHALL run the script and SHALL be a step of `verify:fast` (wired by E6). `packages/signing-cl/README.md` SHALL describe the propagation procedure (re-run generator, review vector diff, recopy, update manifest, one commit).

#### Scenario: Script name resolves
- **WHEN** `npm run check:bridge-parity` runs
- **THEN** it SHALL no longer print `PENDING: M01`
