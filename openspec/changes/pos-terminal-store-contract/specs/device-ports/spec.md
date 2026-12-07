# Capability: device-ports

`packages/device-ports` (`@cc-suit/device-ports`). The Q7 default of `architecture.md` "Gates and defaults": ESC/POS thermal receipt printer, keyboard-wedge barcode scanner, cash drawer (opened through the printer by the real adapter), a scale port that returns a weight (price-embedded barcodes work with no scale), card payment on an external terminal recorded as a tender with reference text only. Everything runs against fakes until Q7 is answered; real adapters belong to change P22 (gated) and need no spec rewrite.

## ADDED Requirements

### Requirement: Nine ports with typed errors and no dependencies
`@cc-suit/device-ports` SHALL export the interfaces `PrinterPort`, `DrawerPort`, `ScannerPort`, `ScalePort`, `PaymentTerminalPort`, `KeyStorePort`, `SecureRandomPort`, `ClockPort`, `HttpPort` (9), the value types `IsoTimestamp`, `DecimalString`, `Uuid`, and `DevicePortError` with one of 10 codes: `DEVICE_OFFLINE`, `PAPER_OUT`, `COVER_OPEN`, `TIMEOUT`, `NOT_SUPPORTED`, `SCALE_TIMEOUT`, `KEY_STORE_UNAVAILABLE`, `KEY_NOT_FOUND`, `CARD_DATA_REJECTED`, `INJECTED_FAULT`. The package SHALL have no runtime dependency and SHALL compile with `lib: ["ES2022"]` and `types: []`.

#### Scenario: Browser profile compiles
- **WHEN** `tsc -p packages/device-ports/tsconfig.browser.json --noEmit` runs
- **THEN** it SHALL exit 0

#### Scenario: Export list
- **WHEN** the test reads the type exports and the runtime exports of the barrel
- **THEN** all 9 port interfaces and the 10 codes SHALL be present, and `dependencies` of `package.json` SHALL be empty

#### Scenario: Error shape
- **WHEN** a fake throws a `DevicePortError`
- **THEN** it SHALL be an `Error` with a `code` of the list, a message without bodies or secrets, and `JSON.stringify(error)` SHALL contain the code

### Requirement: PrinterPort takes a ready byte stream
`PrinterPort.print({jobId, bytes})` SHALL send the bytes to the printer as given and resolve when the printer accepted them, and SHALL reject with `DEVICE_OFFLINE`, `PAPER_OUT`, `COVER_OPEN` or `TIMEOUT` on failure. `status()` SHALL return `{online, paperOut, coverOpen}`. The port SHALL NOT know receipts, ESC/POS commands or sales.

#### Scenario: Job recorded
- **WHEN** the fake prints job `J1` with bytes `[0x1b, 0x40, 0x41]`
- **THEN** `printer.jobs` SHALL list `J1` with those 3 bytes and `print` SHALL resolve

#### Scenario: Scripted paper out
- **WHEN** `failNext('PAPER_OUT')` is set and `print` is called twice
- **THEN** the first call SHALL reject with `PAPER_OUT` and the second SHALL resolve, and `printer.jobs` SHALL list only the second job

#### Scenario: Failure on a numbered call
- **WHEN** `failOnCall(3, 'DEVICE_OFFLINE')` is set and `print` is called 4 times
- **THEN** only the third call SHALL reject

#### Scenario: Bytes are copied
- **WHEN** the caller mutates the byte array after `print` resolved
- **THEN** the recorded job SHALL keep the original bytes

#### Scenario: Status follows the script
- **WHEN** the fake is set to `paperOut: true`
- **THEN** `status()` SHALL return `{online: true, paperOut: true, coverOpen: false}`

### Requirement: DrawerPort opens and reports nothing else
`DrawerPort.open()` SHALL resolve when the open command was accepted and SHALL reject with `DEVICE_OFFLINE` or `TIMEOUT`. It SHALL expose no state query, because a drawer opened through a printer cannot report its state.

#### Scenario: Open counted
- **WHEN** `open()` is called 3 times on the fake
- **THEN** `drawer.openCount` SHALL be 3

#### Scenario: Scripted failure
- **WHEN** `failNext('DEVICE_OFFLINE')` is set
- **THEN** the next `open()` SHALL reject and `openCount` SHALL not change

### Requirement: ScannerPort delivers scans to listeners
`ScannerPort.onScan(listener)` SHALL register a listener and return an unsubscribe function. A scan SHALL be `{code, scannedAt, source}` with `source` one of `KEYBOARD_WEDGE`, `SERIAL`, `FAKE`. The port SHALL deliver scans in arrival order to every registered listener and SHALL NOT deliver to a removed one.

#### Scenario: Order and fan-out
- **WHEN** two listeners are registered and the fake emits `7801234567890` then `7800000000001`
- **THEN** each listener SHALL receive both codes in that order

#### Scenario: Unsubscribe
- **WHEN** a listener unsubscribes and the fake emits a code
- **THEN** that listener SHALL not be called and the other SHALL be called once

#### Scenario: Listener error is isolated
- **WHEN** one listener throws on a scan
- **THEN** the other listeners SHALL still receive that scan, and the fake SHALL record the error without throwing to the emitter

#### Scenario: Scans without listeners are dropped
- **WHEN** 1,000 scans are emitted with no listener, then a listener registers and one more scan is emitted
- **THEN** the listener SHALL receive exactly 1 scan (the port does not buffer)

### Requirement: ScalePort returns a weight in kilograms as a decimal string
`ScalePort.readWeight({timeoutMs})` SHALL resolve with `{value, unit: 'kg', stable, readAt}` where `value` is a `DecimalString`, and SHALL reject with `SCALE_TIMEOUT` when no reading arrives within `timeoutMs` (default 2000). An unstable reading SHALL be returned with `stable: false` and SHALL NOT be rejected.

#### Scenario: Stable reading
- **WHEN** the fake is set to `0.250` stable
- **THEN** `readWeight()` SHALL resolve with `value` `0.250`, `unit` `kg`, `stable` true

#### Scenario: Unstable reading
- **WHEN** the fake is set to `1.2` unstable
- **THEN** the result SHALL have `stable: false`

#### Scenario: Timeout
- **WHEN** the fake has no reading and `readWeight({timeoutMs: 50})` is called
- **THEN** it SHALL reject with `SCALE_TIMEOUT` after at least 50 ms

#### Scenario: Value is never a number
- **WHEN** the type test compiles `const n: number = (await scale.readWeight()).value`
- **THEN** compilation SHALL fail

### Requirement: PaymentTerminalPort records an external payment with reference text only
`PaymentTerminalPort.confirmExternalPayment({saleId, amount, currency})` SHALL resolve with `{approved: true, referenceText}` or `{approved: false, reason: 'DECLINED' | 'CANCELLED'}`. No type of the package SHALL have a field for a card number, expiry, holder or track data. `referenceText` SHALL be at most 64 characters, and the fake SHALL reject text for which `containsCardData` is true with `CARD_DATA_REJECTED`. `containsCardData(text)` SHALL remove spaces and hyphens, find runs of 13 to 19 digits and return true when a run passes the Luhn check.

#### Scenario: Approved with reference
- **WHEN** the fake is scripted to approve with `AUTH 884213`
- **THEN** the result SHALL be `{approved: true, referenceText: 'AUTH 884213'}`

#### Scenario: Declined
- **WHEN** the fake is scripted to decline
- **THEN** the result SHALL be `{approved: false, reason: 'DECLINED'}`

#### Scenario: Card number in the reference
- **WHEN** the fake is scripted with `referenceText` `4111 1111 1111 1111`
- **THEN** the call SHALL reject with `CARD_DATA_REJECTED`

#### Scenario: Guard table
- **WHEN** `containsCardData` runs on `4111111111111111`, `4111-1111-1111-1111`, `5500005555555559`, `1234567890123456`, `AUTH 884213`, `79927398713` and the empty string
- **THEN** it SHALL return true, true, true, false, false, false (11 digits, below 13) and false

#### Scenario: Run inside text
- **WHEN** `containsCardData` runs on `ref 4111 1111 1111 1111 ok`
- **THEN** it SHALL return true

#### Scenario: No card field in any type
- **WHEN** the type test scans the exported declarations for the property names `pan`, `cardNumber`, `cvv`, `expiry`, `holder`, `track`
- **THEN** it SHALL find 0 matches

### Requirement: KeyStorePort holds secrets and signing keys without exposing private keys
`KeyStorePort` SHALL offer `isHardwareBacked()`, `getSecret(alias)` (bytes or `null`), `putSecret(alias, bytes)`, `deleteSecret(alias)`, `createSigningKey(alias, 'ES256')` returning `{publicKeyJwk}`, `getPublicKey(alias): Promise<DeviceKeyJwk | null>` (`null` when no signing key exists under the alias), `deleteKey(alias): Promise<void>` (removes a signing key, public and private part, and is idempotent; `deleteSecret` stays for secrets) and `sign(alias, data)`. The algorithm is ES256 on P-256 as decided by `pos-device-credential-k2-extension` (D3): `publicKeyJwk` SHALL have exactly the members `kty` `EC`, `crv` `P-256`, `x` and `y` (43 base64url characters each), and `sign` SHALL return the 64-byte IEEE P1363 form (r then s), not DER. The package SHALL export `jwkThumbprint(jwk, sha256)` (RFC 7638). Private signing key material SHALL NOT be readable through the port. An unavailable store SHALL reject with `KEY_STORE_UNAVAILABLE`, and `sign` on an unknown alias with `KEY_NOT_FOUND`.

#### Scenario: Secret round trip
- **WHEN** `putSecret('a', [1,2,3])` then `getSecret('a')` and `getSecret('b')`
- **THEN** the results SHALL be the bytes `[1,2,3]` and `null`, and mutating the returned array SHALL NOT change the stored secret

#### Scenario: Signing key is not exportable
- **WHEN** `createSigningKey('device', 'ES256')` runs and the test calls `getSecret('device')`
- **THEN** `getSecret` SHALL return `null`, and the returned JWK SHALL contain no private member (`d`, `p`, `q`, `dp`, `dq`, `qi`)

#### Scenario: Signature verifies
- **WHEN** `sign('device', data)` runs for the key just created
- **THEN** the signature SHALL verify against `publicKeyJwk` with WebCrypto ES256 in the Node test, and fail for altered data

#### Scenario: Key shape and signature form match E1
- **WHEN** `createSigningKey('device', 'ES256')` runs and `sign('device', data)` follows
- **THEN** the JWK SHALL have exactly 4 members (`kty` `EC`, `crv` `P-256`, `x`, `y`, the last two 43 characters), the signature SHALL be 64 bytes, and any other algorithm string SHALL be refused at compile time and with `INVALID_ARGUMENT` at run time

#### Scenario: Thumbprint matches the RFC 7638 text
- **WHEN** the test computes the expected value from the canonical text `{"crv":"P-256","kty":"EC","x":"<x>","y":"<y>"}` with SHA-256 and base64url without padding, for two generated keys, and calls `jwkThumbprint` with the members in a different order
- **THEN** both results SHALL equal the expected value and have 43 characters

#### Scenario: Public key read
- **WHEN** `createSigningKey('device', 'ES256')` returned a JWK `J`, then `getPublicKey('device')` and `getPublicKey('missing')` run, and `putSecret('s', [1])` was called before
- **THEN** the first SHALL resolve with a JWK equal to `J` (exactly the 4 members), the second SHALL resolve with `null`, and `getPublicKey('s')` SHALL resolve with `null` (a secret is not a signing key)

#### Scenario: Delete a signing key
- **WHEN** `createSigningKey('device', 'ES256')` ran and `deleteKey('device')` runs, then `getPublicKey('device')`, `sign('device', data)` and `deleteKey('device')` run
- **THEN** `getPublicKey` SHALL resolve `null`, `sign` SHALL reject with `KEY_NOT_FOUND`, and the second `deleteKey` SHALL resolve (idempotent, no error)

#### Scenario: Delete of an unknown alias
- **WHEN** `deleteKey('never-created')` runs
- **THEN** it SHALL resolve with no error

#### Scenario: Delete key leaves secrets alone
- **WHEN** `putSecret('s', [1,2,3])` and `createSigningKey('device', 'ES256')` ran and `deleteKey('device')` runs, then `deleteKey('s')`
- **THEN** `getSecret('s')` SHALL still return `[1,2,3]` after both calls (`deleteKey` removes signing keys only) and `deleteSecret('s')` SHALL remove it

#### Scenario: Key store down for the new members
- **WHEN** the fake is scripted `failNext('KEY_STORE_UNAVAILABLE')` and `getPublicKey('device')` runs, then `failNext('KEY_STORE_UNAVAILABLE')` and `deleteKey('device')` runs
- **THEN** each call SHALL reject with that code and the call after each SHALL succeed

#### Scenario: Unknown alias
- **WHEN** `sign('missing', data)` runs
- **THEN** it SHALL reject with `KEY_NOT_FOUND`

#### Scenario: Store down
- **WHEN** the fake is scripted `failNext('KEY_STORE_UNAVAILABLE')`
- **THEN** the next call of any method SHALL reject with that code and the following call SHALL succeed

#### Scenario: Software fake reports it
- **WHEN** `isHardwareBacked()` is read on the fake
- **THEN** it SHALL be false

### Requirement: HttpPort is a structural subset of fetch
`HttpPort` SHALL be `{ fetch(url: string, init?: HttpRequestInit): Promise<HttpResponse> }`, with `HttpRequestInit { method?, headers?, body?, signal? }` and `HttpResponse { status, headers.get(name), text(), json(), arrayBuffer() }`, declared in the package so that the global `fetch` is assignable to `HttpPort['fetch']` (the package compiles with `lib: ["ES2022"]` and `types: []`, so the member types are declared locally and use no DOM type). `HttpPort` SHALL NOT retry, cache, add headers or know any endpoint: it is one request and one answer. A transport failure SHALL reject; an HTTP status of 4xx or 5xx SHALL resolve as a response. The fake (`FakeHttp`) SHALL serve scripted responses and scripted failures, SHALL record every request, and SHALL carry `kind = 'FAKE'`. The consumers' `FetchLike` types (P03, P04) are aliases of `HttpPort['fetch']`.

#### Scenario: Global fetch is assignable
- **WHEN** the Node type test assigns `globalThis.fetch` to a variable of type `HttpPort['fetch']`
- **THEN** it SHALL compile, and an object with only `fetch` and a stub function SHALL be assignable to `HttpPort`

#### Scenario: Scripted response
- **WHEN** the fake is scripted with a response `{status: 200, headers: {'Content-Type': 'application/json'}, body: '{"a":1}'}` and `fetch('http://branch.local/x', {method: 'POST', body: '{}'})` runs
- **THEN** the response SHALL have `status` 200, `headers.get('content-type')` SHALL return `application/json` (names are case-insensitive), `json()` SHALL resolve `{a: 1}`, and `http.requests` SHALL list 1 request with url, method `POST` and body `{}`

#### Scenario: Body readers
- **WHEN** a response scripted with the body `abc` is read with `text()`, and another response scripted with the same body is read with `arrayBuffer()`
- **THEN** `text()` SHALL resolve `abc` and `arrayBuffer()` SHALL resolve 3 bytes `[97, 98, 99]`

#### Scenario: Missing header
- **WHEN** `headers.get('x-missing')` is called on a response without that header
- **THEN** it SHALL return `null`

#### Scenario: Responses are served in order
- **WHEN** 3 responses with status 200, 503 and 200 are scripted and `fetch` is called 3 times
- **THEN** the calls SHALL receive them in that order, the 503 SHALL resolve (not reject), and a fourth call with nothing scripted SHALL reject

#### Scenario: Scripted failure
- **WHEN** `failNext('TIMEOUT')` is set and `fetch` is called twice with a response scripted
- **THEN** the first call SHALL reject with `DevicePortError` code `TIMEOUT` and the second SHALL resolve with the scripted response

#### Scenario: Failure on a numbered call
- **WHEN** `failOnCall(2, 'DEVICE_OFFLINE')` is set and `fetch` is called 3 times
- **THEN** only the second call SHALL reject

#### Scenario: Aborted signal
- **WHEN** `fetch` is called with a signal that is already aborted
- **THEN** it SHALL reject and `http.requests` SHALL not list the request

#### Scenario: Recorded request is a copy
- **WHEN** the caller mutates the `headers` object and the body bytes passed to `fetch` after the call resolved
- **THEN** `http.requests` SHALL keep the original values

#### Scenario: Request body and headers are not logged or put in errors
- **WHEN** `fetch` rejects through a scripted failure for a request with the header `Authorization: probe-token-5c1e`
- **THEN** `error.message` and `JSON.stringify(error)` SHALL NOT contain `probe-token-5c1e`

### Requirement: SecureRandomPort and ClockPort are injectable
`SecureRandomPort.bytes(length)` SHALL return `length` bytes (1 to 1024, otherwise reject synchronously with a `RangeError`) and `uuid()` a lowercase v4 `Uuid`. `ClockPort.nowIso()` SHALL return an `IsoTimestamp` and `monotonicMs()` a number that never decreases. The fakes SHALL allow a scripted sequence and a settable clock.

#### Scenario: Random fake is deterministic when scripted
- **WHEN** the fake is seeded with 42 and `uuid()` is called 3 times in two separate instances with the same seed
- **THEN** both instances SHALL return the same 3 UUIDs, each matching `^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`

#### Scenario: Length bounds
- **WHEN** `bytes(0)` and `bytes(1025)` are called
- **THEN** each SHALL throw a `RangeError`

#### Scenario: Clock moves forward
- **WHEN** the clock fake is advanced by 1,500 ms
- **THEN** `monotonicMs()` SHALL grow by 1,500 and `nowIso()` SHALL grow by the same amount, never going back

### Requirement: Contract suites for every port, with failing mutants
`@cc-suit/device-ports/conformance` SHALL export `runPrinterContract`, `runDrawerContract`, `runScannerContract`, `runScaleContract`, `runPaymentTerminalContract`, `runKeyStoreContract`, `runSecureRandomContract`, `runClockContract`, `runHttpContract` (9), each taking a factory. Every fake SHALL pass its suite. Two mutants outside `src/` (a printer that swallows a scripted failure; a scale that reports an unstable reading as stable) SHALL each fail at least one test.

#### Scenario: Fakes pass
- **WHEN** the 9 suites run against the 9 fakes
- **THEN** all tests SHALL pass

#### Scenario: Mutants fail
- **WHEN** the printer suite runs against the swallowing mutant and the scale suite against the always-stable mutant
- **THEN** each SHALL report at least 1 failed test

### Requirement: Real adapters are gated on Q7
`packages/device-ports/adapters/` SHALL contain only a `README.md` that names change P22 (lane L18), the gates Q7 and PoC-4, and the rule that an adapter passes the contract suite of its port. No adapter, no vendor SDK dependency and no native plugin SHALL exist in this change.

#### Scenario: Folder content
- **WHEN** the test lists `packages/device-ports/adapters/`
- **THEN** it SHALL contain only `README.md`

#### Scenario: No native dependency
- **WHEN** the test reads `dependencies` and `devDependencies` of `packages/device-ports/package.json`
- **THEN** no name SHALL match `capacitor`, `cordova`, `escpos`, `serialport`, `usb` or `bluetooth`
