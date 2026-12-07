# Capability: shell-gate-and-selection

The gates, the evidence, the boundary and the shell record. Rationale in `design.md` D1, D2, D6.

## ADDED Requirements

### Requirement: Nothing is built while a gate is closed
The change SHALL NOT start until the Q7 answer and the PoC-4 report exist as described in `design.md` D1. While either is missing, no file outside `openspec/changes/pos-terminal-shell-peripherals/` SHALL be created or edited by this change, and `apps/terminal/shells/` and `packages/device-ports/adapters/` SHALL contain only their `README.md` (the state E3 and E4 leave).

#### Scenario: Q7 not answered
- **WHEN** `answers.md` has no round that answers the hardware list and the PoC-4 report exists
- **THEN** task 1.1 SHALL fail, the report of the change SHALL state "gate Q7 closed", and no code task SHALL start

#### Scenario: PoC-4 report missing
- **WHEN** Q7 is answered and `reports/poc-4-report.md` does not exist
- **THEN** task 1.2 SHALL fail and no code task SHALL start

#### Scenario: The default list is not an answer
- **WHEN** the only list in the repository is the labelled default of `architecture.md`
- **THEN** the gate SHALL stay closed

#### Scenario: Folders are untouched while gated
- **WHEN** a test lists `apps/terminal/shells/` and `packages/device-ports/adapters/` on the integration branch
- **THEN** each SHALL contain only `README.md`

### Requirement: The PoC-4 report is complete before it opens the gate
The report SHALL name: the date; the reference terminal and each device (model, connection) from the Q7 answer; for each device the number of consecutive repetitions (at least 200) and the number of manual restarts (0); any failure with its cause; the chosen shell (H1, H2 or H4 of `02-technical-architecture.md` section 10.2) and its runtime; the version of each driver or SDK used. A report that lacks any of these SHALL NOT open the gate.

#### Scenario: Restart recorded
- **WHEN** the report says 200 repetitions and 1 manual restart for the printer
- **THEN** the gate for the printer SHALL stay closed

#### Scenario: Fewer than 200
- **WHEN** the report says 150 repetitions for the scale
- **THEN** the gate for the scale SHALL stay closed

#### Scenario: Per-device opening
- **WHEN** the printer and scanner pass and the scale does not
- **THEN** the printer and scanner adapters MAY be built and the scale adapter SHALL NOT; the scale stays on its fake

### Requirement: The change touches only its two folders
Every file this change creates or edits SHALL be under `apps/terminal/shells/**` or `packages/device-ports/adapters/**`, or under this change's own folder. `scripts/check-lane-ownership.mjs L18` SHALL pass before the last commit. `packages/device-ports/package.json` SHALL keep an empty `dependencies` and no `capacitor`, `cordova`, `escpos`, `serialport`, `usb` or `bluetooth` name in `dependencies` or `devDependencies`; adapter dependencies live in the adapter's own workspace `package.json`.

#### Scenario: Lane check
- **WHEN** `node scripts/check-lane-ownership.mjs L18` runs on the finished branch
- **THEN** it SHALL exit 0, and a test commit that edits `packages/device-ports/src/index.ts` SHALL make it exit 1

#### Scenario: Port package stays clean
- **WHEN** the E4 test "No native dependency" runs after the adapters exist
- **THEN** it SHALL still pass

#### Scenario: App sources unchanged
- **WHEN** `git diff --name-only <wave-base>..HEAD -- apps/terminal/src` runs
- **THEN** it SHALL print nothing

### Requirement: The shell is a wrapper and exposes devices only through adapters
The shell SHALL load `dist/terminal/browser` unchanged, SHALL apply a Content-Security-Policy no weaker than the one the build applies, SHALL NOT load remote code, and SHALL expose devices to the web content only through the adapters' provider file. The record of the chosen shell SHALL be in `design.md` of this change (section "Shell record") with the PoC-4 report as source.

#### Scenario: Policy not weaker
- **WHEN** a test compares the shell's policy with the build-time policy of `apps/terminal`
- **THEN** every directive of the build policy SHALL be present and no source SHALL be added

#### Scenario: No raw handle
- **WHEN** a test inspects what the web content can reach (the preload or bridge surface)
- **THEN** it SHALL list the provider methods only and no object that holds a device handle, file path or native module

#### Scenario: Shell record present
- **WHEN** the change is reviewed
- **THEN** `design.md` SHALL contain the section "Shell record" naming the shell, its runtime and the PoC-4 report path

### Requirement: The terminal stays key-free and card-data-free
After the change, `npm run check:no-key-deps` and the terminal bundle test (E3) SHALL pass, and no log, store row or report of this change SHALL contain a card number.

#### Scenario: Dependency guard
- **WHEN** `npm run check:no-key-deps` runs
- **THEN** it SHALL exit 0

#### Scenario: Card number never persisted
- **WHEN** a payment adapter test feeds a device answer containing `4111 1111 1111 1111`
- **THEN** the call SHALL reject with `CARD_DATA_REJECTED` and a scan of logs and the local store files SHALL find no 13 to 19 digit Luhn-valid run
