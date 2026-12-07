# Capability: device-adapters

Real adapters behind the eight E4 ports. Rationale in `design.md` D2 and D3. Applies only to devices whose gates are open (spec `shell-gate-and-selection`).

## ADDED Requirements

### Requirement: Every adapter passes the contract suite of its port unchanged
Each adapter under `packages/device-ports/adapters/<name>/` SHALL pass the contract suite of its port exported by `@cc-suit/device-ports/conformance` (`runPrinterContract`, `runDrawerContract`, `runScannerContract`, `runScaleContract`, `runPaymentTerminalContract`, `runKeyStoreContract`), without a change to the suite, the fake or the port. Where the suite needs a scripted failure the adapter test SHALL provide a fault-injecting transport in place of the device. The two E4 mutants SHALL still fail their suites.

#### Scenario: Suite runs against a loopback transport
- **WHEN** the printer contract runs against the printer adapter with a recording loopback transport
- **THEN** every test SHALL pass and the transport SHALL have received the exact bytes of each job

#### Scenario: Suite files unchanged
- **WHEN** `git diff --name-only <wave-base>..HEAD -- packages/device-ports/conformance packages/device-ports/src` runs
- **THEN** it SHALL print nothing

#### Scenario: Mutants still fail
- **WHEN** the E4 mutant tests run after the adapters exist
- **THEN** both SHALL still report at least one failed test

### Requirement: Printer and drawer
The printer adapter SHALL send the bytes of a `PrinterPort.print` job to the device exactly as given, resolve when the device accepted them, and map device conditions to `DEVICE_OFFLINE`, `PAPER_OUT`, `COVER_OPEN` and `TIMEOUT`. It SHALL NOT interpret, split or re-encode the bytes. The drawer adapter SHALL open through the path the Q7 answer names and SHALL open once per call, also when a call is retried after a `TIMEOUT` that the device did execute.

#### Scenario: Bytes arrive unchanged
- **WHEN** a 4,096-byte stream containing every byte value from 0 to 255 is printed against the loopback
- **THEN** the loopback SHALL record the same 4,096 bytes in the same order

#### Scenario: Paper out
- **WHEN** the transport reports paper out on the second job of three
- **THEN** job 2 SHALL reject with `PAPER_OUT`, jobs 1 and 3 SHALL resolve, and `status()` SHALL report `paperOut` true while the condition lasts

#### Scenario: Drawer opened once
- **WHEN** a drawer call times out after the device executed the pulse and the caller does not retry
- **THEN** the transport SHALL have recorded exactly one pulse

### Requirement: Scanner
The scanner adapter SHALL deliver each scan to every listener in order with the code, the time and the source `KEYBOARD_WEDGE` or `SERIAL`. In keyboard-wedge mode it SHALL separate a scan from typing by inter-key timing and a terminator, both configuration values with no built-in default number, so that a scan never appears as typed text in a focused field and typed text is never delivered as a scan.

#### Scenario: Scan is not typed text
- **WHEN** a recorded burst of the 13 keys of an EAN-13 code and a terminator arrives while a text field has focus
- **THEN** the field SHALL stay empty and one scan with the 13 characters SHALL be delivered

#### Scenario: Typing is not a scan
- **WHEN** the same 14 keys arrive with the inter-key gap of a human typist (a value above the configured threshold)
- **THEN** the field SHALL hold the typed characters and no scan SHALL be delivered

#### Scenario: Configuration is mandatory
- **WHEN** the adapter starts without the timing configuration
- **THEN** it SHALL fail with an error naming the missing key and SHALL NOT assume a value

#### Scenario: Listener error isolated
- **WHEN** one of two listeners throws
- **THEN** the other SHALL still receive the scan (E4 behaviour kept)

### Requirement: Scale
The scale adapter SHALL return the weight in kilograms as a decimal string, never a number, with the device's stability flag, SHALL reject with `SCALE_TIMEOUT` when no reading arrives within `timeoutMs`, and SHALL never report an unstable reading as stable.

#### Scenario: Decimal string
- **WHEN** the device sends a reading of 0.750 kg
- **THEN** `value` SHALL be the string `"0.750"` (or the device's own scale of decimals), `unit` SHALL be `kg` and `typeof value` SHALL be `string`

#### Scenario: Unstable
- **WHEN** the device sends readings flagged unstable
- **THEN** `stable` SHALL be false for each

#### Scenario: Timeout
- **WHEN** no reading arrives within 2,000 ms
- **THEN** the call SHALL reject with `SCALE_TIMEOUT`

### Requirement: Payment terminal records a reference only
The payment adapter SHALL return `{approved: true, referenceText}` with at most 64 characters or `{approved: false, reason}`, SHALL reject with `CARD_DATA_REJECTED` when the device answer contains a run of 13 to 19 digits that passes the Luhn check (the `containsCardData` guard of `@cc-suit/device-ports`), and SHALL NOT log, store or return any card field.

#### Scenario: Reference kept
- **WHEN** the device approves with `AUTH 884213`
- **THEN** the result SHALL be `{approved: true, referenceText: 'AUTH 884213'}`

#### Scenario: Card number in the device answer
- **WHEN** the device answer contains `4111 1111 1111 1111`
- **THEN** the call SHALL reject with `CARD_DATA_REJECTED` and no log line or file SHALL contain the digits

#### Scenario: Long text is cut
- **WHEN** the device answer text is 100 characters
- **THEN** `referenceText` SHALL be at most 64 characters

### Requirement: Key store holds the device key without exporting it
The key-store adapter SHALL create an ES256 key on curve P-256 in the protected storage the shell offers, return the public key as the JWK `{kty:'EC', crv:'P-256', x, y}`, sign to 64 bytes IEEE P1363, report `isHardwareBacked()` truthfully, and offer no operation that returns the private key. It SHALL export `jwkThumbprint` behaviour only through the port package.

#### Scenario: Signature verifies
- **WHEN** the adapter signs `hello` and the public key verifies the 64-byte signature with a standard P-256 verifier
- **THEN** verification SHALL succeed

#### Scenario: Private key never readable
- **WHEN** the test inspects every method of the adapter and the files of the app data folder after creating a key and signing
- **THEN** no method SHALL return private key bytes and the folder SHALL contain no PKCS8 or JWK private member (`d`)

#### Scenario: Hardware flag is honest
- **WHEN** the adapter stores the key in a software store
- **THEN** `isHardwareBacked()` SHALL return false

### Requirement: Adapters are selected by configuration and fall back to fakes only in development
The shell's provider file SHALL bind each port to its real adapter when the hardware profile names the device, and SHALL fail at start-up when the profile names a device whose adapter is missing. It SHALL bind a fake only when the profile says `development`. A production profile with a fake SHALL refuse to start.

#### Scenario: Profile names a device with no adapter
- **WHEN** the profile names a scale and no scale adapter exists
- **THEN** start-up SHALL fail naming the port

#### Scenario: Production profile with a fake
- **WHEN** `profile: production` is combined with the fake printer
- **THEN** start-up SHALL refuse with a message naming the port
