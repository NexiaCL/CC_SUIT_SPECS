# Capability: lan-key-registration

`pos-core/src/identity/lan.ts`. Registering the device public key with the branch server and recovering from a LAN 401. Design D10. Route owned by `pos-branch-server-sync-relay` (P15 D4), key source and body member from E1 D13 item 6 (amendment A-1). This change is the single owner of the LAN proof builder (amendment A-2).

## ADDED Requirements

### Requirement: Register the public key after enrolment
When `branchServerBaseUrl` is set, `registerLanKey()` SHALL `PUT {branchServerBaseUrl}/lan/v1/device-keys/self` with the closed body `{"devicePublicKey": {kty, crv, x, y}}` read with `KeyStorePort.getPublicKey(deviceKeyAlias)`, with LAN headers built over that exact body, and SHALL treat 200 as registered. A failure SHALL leave the state `LAN_KEY_PENDING` and SHALL NOT undo the enrolment.

#### Scenario: Request shape
- **WHEN** registration runs against a stub branch server
- **THEN** the stub SHALL receive one PUT whose body has exactly the key `devicePublicKey` with exactly 4 members, at most 1,024 bytes, and an `X-Device-Proof` whose `bh` is the hash of that body

#### Scenario: Repeat is fine
- **WHEN** registration runs twice and the stub answers 200 both times
- **THEN** the state SHALL be `LAN_KEY_REGISTERED` and no error SHALL show

#### Scenario: Branch server down after enrolment
- **WHEN** the stub is unreachable
- **THEN** enrolment SHALL still succeed, the state SHALL be `LAN_KEY_PENDING` and the status slot SHALL show the pending text

#### Scenario: Key mismatch
- **WHEN** the stub answers 422 `DEVICE_KEY_MISMATCH`
- **THEN** the state SHALL be `LAN_KEY_DEFECT` and no retry loop SHALL start

#### Scenario: Key missing from the key store
- **WHEN** `getPublicKey(deviceKeyAlias)` returns null, or returns a key whose thumbprint differs from the stored `deviceKeyJkt`
- **THEN** the state SHALL be `LAN_KEY_DEFECT` and no request SHALL be made

#### Scenario: No branch server
- **WHEN** `branchServerBaseUrl` is null
- **THEN** `registerLanKey()` SHALL return `NOT_APPLICABLE` and make no request

### Requirement: Recovery after a LAN 401
`recoverLanAuth()` SHALL get a fresh token, then register the key, then return `RECOVERED` or `FAILED` with the failure class; it SHALL run single-flight and SHALL not start sooner than 60 s after the previous recovery finished.

#### Scenario: Stale clock and unknown key together
- **WHEN** the terminal clock is 3 minutes behind and the branch server has no key for it
- **THEN** recovery SHALL correct the offset, register the key and return `RECOVERED`

#### Scenario: Throttled
- **WHEN** recovery is called again 30 s after it finished with `FAILED`
- **THEN** it SHALL return `FAILED` with class `THROTTLED` and make no request

#### Scenario: Single flight
- **WHEN** 20 LAN clients call `recoverLanAuth()` together
- **THEN** exactly 1 token exchange and 1 registration SHALL be made

#### Scenario: Credential rejected
- **WHEN** the token exchange answers `DEVICE_CREDENTIAL_REVOKED`
- **THEN** recovery SHALL return `FAILED` with class `REVOKED` and make no registration

### Requirement: One owner of the LAN proof
`identity` SHALL export `createDeviceAuth`, `createLanFetch` and the types `DeviceAuth` (with the members `lanHeaders`, `registerLanKey` and `recoverLanAuth`), `LanHeadersRequest`, `FetchLike`, `AuthState`, `AuthFailure`, `LanKeyState` and `RecoverResult`, and nothing else is the public surface for LAN authentication. No other change SHALL build a compact JWS proof, hash a body for `bh` or call the key registration; P03 (through P07), P06, P14, P18, P24 and P25 SHALL declare a structural port type that `DeviceAuth` and `createLanFetch` satisfy.

#### Scenario: Structural port is satisfied
- **WHEN** a type test assigns a `DeviceAuth` to `Pick<DeviceAuth, 'lanHeaders'>`, to `Pick<DeviceAuth, 'recoverLanAuth'>` and a `createLanFetch` result to `FetchLike`
- **THEN** each assignment SHALL compile

#### Scenario: FetchLike is the port's fetch
- **WHEN** a type test assigns the global `fetch` and the `HttpPort` fake's `fetch` to `FetchLike`, and `FetchLike` to `HttpPort['fetch']`
- **THEN** each assignment SHALL compile (amendment A-8)

#### Scenario: No other builder
- **WHEN** a static test greps the other lanes' folders in the repository for the strings `k2-device-lan-pop+jwt` and `X-Device-Proof`
- **THEN** only `packages/pos-core/src/identity/**` and test fixtures SHALL contain them

### Requirement: A drop-in LAN fetch
`createLanFetch({deviceAuth, baseFetch, recoverOn401})` (`baseFetch` of type `FetchLike`) SHALL add the LAN headers for the final method, path, query and body bytes of every request, and, unless the option `recoverOn401` is `false` (default `true`), on a 401 SHALL call `recoverLanAuth()` once and repeat the request once, returning the second answer. With `recoverOn401: false` it SHALL add the headers, send the request once, never call `recoverLanAuth` and return the answer as received (used by P25 for the local MFL instance, whose key registration is `registerDevice`, not `registerLanKey`).

#### Scenario: Retry once
- **WHEN** the first answer is 401 and the second 200
- **THEN** the wrapper SHALL return the 200 and the stub SHALL have seen 2 requests with different `jti`

#### Scenario: Still 401
- **WHEN** both answers are 401
- **THEN** the wrapper SHALL return the second 401 and make no third request

#### Scenario: Not repeated for other statuses
- **WHEN** the answer is 403 or 500
- **THEN** the wrapper SHALL return it with no recovery and no repeat

#### Scenario: Recovery switched off
- **WHEN** `createLanFetch` is built with `recoverOn401: false` and the first answer is 401
- **THEN** the wrapper SHALL return that 401, the stub SHALL have seen exactly 1 request, and `recoverLanAuth` SHALL have been called 0 times

#### Scenario: Default keeps recovery
- **WHEN** `createLanFetch` is built without the option, and with `recoverOn401: true`
- **THEN** both SHALL behave as in "Retry once"

### Requirement: The signing key alias has one source
Other changes SHALL read the device key alias only from `DeviceCredentialRecord.deviceKeyAlias`; `identity` SHALL export no other accessor for it.

#### Scenario: Alias read from the record
- **WHEN** a test enrols a terminal with a fake key store and reads the credential through `DeviceCredentialRepository.get()`
- **THEN** `deviceKeyAlias` SHALL equal the alias used by `KeyStorePort.createSigningKey`, and the public surface of `identity` SHALL contain no function named `getKeyAlias` or equivalent
