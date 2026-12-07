# Design: POS terminal enrolment and identity (P04)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L1, wave 1. Sources: `architecture.md` (D-4, gates "OQ-20 PIN", R-6), `docs/pos-platform/02-technical-architecture.md` sections 8.4, 8.5 (device lease row), 8.8 (PIN enrolment, M1, M3, M5, M9), `docs/pos-platform/04-roadmap.md` section 6 (criteria 9 and 12, increment 2.1), the frozen inputs of `proposal.md`, and `../CC_SUIT_TENANT_ADMIN/docs/api.md`, `docs/security-pin.md`. Tax statements: none.

## Context

TENANT_ADMIN already runs the PIN exchange and answers a device credential; after E1 the credential is an opaque string `<tenant_id>.<43 base64url characters>` issued by ADMIN and bound to the device key by `cnf.jkt`. The terminal then trades the credential plus a proof of possession for a 600-second access token (`POST /device/v1/tokens` of ADMIN), and on the LAN it adds a per-request proof (E1 D13). TENANT_ADMIN keeps the 10-digit PIN rules (single use, expiry 72 hours by default, source lockout, uniform failure). The enrolment answer carries `terminal_id`, `tenant_id`, `store_id`, `device_credential` and `device_credential_expires_at`, and, since S-1 amendment A-11 (E1 D10), also `generation`, `credential_id` and `expires_at` (the issuer answer fields).

## Goals / Non-goals

**Goals**
- A terminal enrols once with the PIN, then starts and works with no PIN (criterion 12).
- The key is made on the device and never leaves the key store; no token or PIN is persisted.
- A terminal cannot be turned into a terminal of another tenant by a second enrolment (criterion 9, local half).
- The LAN and cloud request headers are produced in one place (this change is the single owner, amendment A-2) and tested against the E1 fixtures.

**Non-goals**
- Operator sign-in (P06). The one-time-code registration with the local signing instance (P25). K4, K9, upload and fiscal calls (they only use the headers built here). Credential renewal (E1 OQ-E1-1). Enforcing the server certificate pin inside the HTTP stack (OQ-P04-3). Administrator approval of a new device (OQ-20 default: off).

## Decisions

### D1. Module layout

`packages/pos-core/src/identity/` (pure, ports injected): `pin.ts`, `enrol.ts`, `device-auth.ts`, `jws.ts`, `lan.ts`, `lease.ts`, `config.ts`, `errors.ts`, barrel `index.ts` (created by E3). **Exported names** (the whole surface other changes may use, amendment A-2): values `createDeviceAuth`, `createLanFetch`; types `DeviceAuth` (members `warmUp`, `accessToken`, `cloudHeaders`, `lanHeaders`, `authorizer`, `registerLanKey`, `recoverLanAuth`, `state`, `lanKeyState`), `LanHeadersRequest`, `FetchLike`, `AuthState`, `AuthFailure`, `LanKeyState`, `RecoverResult`. P04 is the **only** owner of the compact JWS proof, of the body hash `bh` and of the key registration call: P03 (through the assembly of P07), P06, P14, P18, P24 and P25 build none of them and declare a structural port type (for example `Pick<DeviceAuth, 'lanHeaders'>` or `Pick<DeviceAuth, 'recoverLanAuth'>`) that these functions satisfy; P18 drops its own `LanAuth` implementation. `FetchLike` is the type alias `type FetchLike = HttpPort['fetch']` (type-only import from `@cc-suit/device-ports`, amendment A-8) and is exported from `identity` so that P06 imports it from here. `apps/terminal/src/app/features/enrolment/`: `enrolment.routes.ts`, `enrolment.providers.ts`, `enrolment-gate.component.ts`, `enrolment-page.component.ts`, `device-auth.token.ts` (the token `DEVICE_AUTH`, read by P07 and later lanes), `enrolment-config.ts`. Strings: `enrolment.*` (lane L1 owns the top-level key).

### D2. Configuration of service addresses

`TerminalConfig` (amendment A-27, P04 is its single owner) has exactly these members and no others:
```ts
interface TerminalConfig {
  masterBaseUrl: string;                 // master K4 host
  adminBaseUrl: string;                  // ADMIN issuer (token exchange)
  tenantAdminBaseUrl: string;            // TENANT_ADMIN device route (enrolment)
  branchServerBaseUrl: string | null;    // null when the store has no branch server
  cloudSyncBaseUrl: string;              // cloud sync API (P14)
  gatewayUrl: string;                    // hint and heartbeat gateway (P18)
  fiscal: { local: string | null; standby: string | null; cloud: string | null }; // Signing Module endpoints (P24, P25)
}
```
`tenantAdminBaseUrl` replaces the former `enrolmentBaseUrl` and `adminBaseUrl` replaces the former `issuerBaseUrl`; `lanServerPin` is no longer a config member (it is entered in the advanced section, validated there and stored in `DeviceCredentialRecord.lanServerPin` by `enrolTerminal`). P14, P18, P24 and P25 read the members they need through `config: () => TerminalConfig` and keep no second configuration object; no other change adds a member (a new member is an amendment of this change). The key `cc-suit.terminal-config` of the WebView storage (JSON) holds the object, written by the advanced section of the enrolment screen (or pre-set by the installer). URL rules, unchanged and applied to every member that is not null, including each of `fiscal.local`, `fiscal.standby` and `fiscal.cloud`: the URL must be `https`, except a loopback host (`127.0.0.1`, `localhost`, `[::1]`) which may be `http` (development); a relative or credential-bearing URL (`user:pass@`) is refused (`CONFIG_URL_INVALID`, naming the member). The URLs of the LAN servers (`branchServerBaseUrl`, `fiscal.local`, `fiscal.standby`) therefore are `https`; the certificate pin of the branch server comes from `DeviceCredentialRecord.lanServerPin`. A missing required member (`masterBaseUrl`, `adminBaseUrl`, `tenantAdminBaseUrl`, `cloudSyncBaseUrl`, `gatewayUrl`) is `CONFIG_MEMBER_MISSING`; an unknown member is refused (`CONFIG_MEMBER_UNKNOWN`) so that nobody adds a private one. `loadTerminalConfig(storage)` validates the object and falls back to the loopback development defaults for the required members (and null for the optional ones) only when the build is a development build (`isDevelopmentBuild()` of the shell; a production build with no config shows "terminal not configured"). OQ-P04-2: no E3 or E4 artefact decides runtime configuration; this is the smallest thing that works and is isolated in `config.ts`.

### D3. PIN handling

`normalisePin(text)` removes spaces and hyphens and requires exactly 10 ASCII digits, else `PIN_FORMAT` (a client-side message only; the server answers the same 401 for a wrong PIN). The PIN is held in a component field only while the request runs, is cleared on success, failure and navigation, is never written to storage, logs, URLs or traces, and the input has `autocomplete="off"`, `inputmode="numeric"` and `autocapitalize="off"`. Playwright specs (written by P23) must type the PIN through the fake enrolment and never record it.

### D4. Enrolment flow (`enrolTerminal`)

Inputs: PIN, optional `expectedStoreId` (UUID), optional `lanServerPin` (43 characters of `[A-Za-z0-9_-]`, the `pin-sha256` of the branch server certificate, E1 D13), `TerminalConfig`. Ports: `DeviceCredentialRepository`, `KeyStorePort` (with `getPublicKey` and `deleteKey`, amendment A-5), `LocalStore` (for `wipe`, step 0 of the move path in D6), `ClockPort`, `Sha256Hex`, injected `fetch` of type `FetchLike`.
1. If a credential record exists: `ALREADY_ENROLLED` (D6). Nothing else runs.
2. `keyStore.createSigningKey(alias, 'ES256')`, with the fresh alias described in step 4, returns `{publicKeyJwk}`. The alias is stored as `deviceKeyAlias`. A `KEY_STORE_UNAVAILABLE` stops the flow before any request ("secure storage not available"). The thumbprint is `jwkThumbprint(jwk, sha256)`.
3. `POST {tenantAdminBaseUrl}/device/v1/enrolments` with body `{"pin": "<10 digits>", "device_public_key": "<JSON text of the JWK>", "expected_store_id": "<uuid>"?}`. The JWK text has exactly the members `kty`, `crv`, `x`, `y` in that order, no spaces. `Content-Type: application/json`, no `Authorization` header. A 4,096-character cap of the server on the key text is far above the 130 characters of this key.
4. Answers: 201 with `no-store` and body `{data: {...}}`; 401 `ENROLMENT_REJECTED` (one message for every cause, M9); 429 `TOO_MANY_ATTEMPTS` with `Retry-After` seconds; 422 (a defect: shown as a generic error and reported); 5xx, 503 `ISSUER_UNAVAILABLE`, status 0 or a timeout (15,000 ms, placeholder): "service not reachable, try again". **After any failure** (every exit from the flow other than the stored record of step 6, including a refused answer, a malformed answer and the failed save) the flow calls `keyStore.deleteKey(alias)` for the key of this attempt (amendment A-5; `deleteKey` is idempotent, and a `KEY_STORE_UNAVAILABLE` raised by the delete is swallowed and reported as a code only), so a failed enrolment leaves no key behind. Resolved by S-1 amendment A-5: no orphan key rule remains (OQ-P04-7). To avoid depending on what a second `createSigningKey` for one alias does (E4 does not say), every attempt still uses a fresh alias `device-key-<8 lowercase hex characters from SecureRandomPort.bytes(4)>`, and the alias of the successful attempt is the one stored as `deviceKeyAlias`.
5. On 201: validate the answer shape (all eight fields: `terminal_id`, `tenant_id`, `store_id` UUIDs, `device_credential` matching `^<tenant_id>\.[A-Za-z0-9_-]{43}$`, `device_credential_expires_at` and `expires_at` parsing as UTC, `generation` an integer of at least 1, `credential_id` a UUID; amendment A-11). Build the `DeviceCredentialRecord`: `terminalId`, `storeId`, `tenantId`, `nodeType: 'terminal'`, `generation` (the answer's), `credential`, `credentialId` (the answer's `credential_id`), `credentialExpiresAt` (the answer's `expires_at`), `deviceKeyAlias`, `deviceKeyJkt`, `lanServerPin`, `enrolledAt` from the clock. Resolved by S-1 amendment A-11 (OQ-P04-1): nothing is reconciled later from a token.
6. `credentials.put(record)` inside `store.transaction` (the public key is not copied anywhere: `registerLanKey` reads it with `keyStore.getPublicKey(deviceKeyAlias)`, amendment A-5). If the write fails, retry the write up to 3 times with the same in-memory record (500 ms apart, injected delay); if all fail, show `enrolment.error.notSaved` ("The terminal was accepted but could not be saved. Ask the administrator for a new PIN") and keep nothing. This is the one case the design cannot repair: the PIN is spent (M1) and the credential exists on the server. Probability is the probability of a local storage failure between the 201 and the write; the test proves the retry and the message, not recovery.
7. Return `{terminalId, storeId, tenantId}`; the screen navigates to `operator-login`.
8. Immediately after a successful save, `DeviceAuth.warmUp()` runs one token exchange (D5) so a wrong clock or a rejected credential shows at once; its failure never undoes the enrolment.
The credential string, the PIN and the key are never passed to a logger; a test installs a spy logger and asserts that none of the three strings appears in any call.

### D5. `DeviceAuth`: tokens and proofs

```ts
createDeviceAuth(deps: { credentials: DeviceCredentialRepository; keyStore: KeyStorePort; clock: ClockPort; random: SecureRandomPort; sha256Bytes: (bytes: Uint8Array) => Promise<Uint8Array>; fetch: FetchLike; config: () => TerminalConfig }): DeviceAuth
interface DeviceAuth {
  warmUp(): Promise<AuthState>;
  accessToken(): Promise<{ ok: true; token: string; expiresAt: IsoTimestamp } | { ok: false; state: AuthFailure }>;
  cloudHeaders(): Promise<Result<Record<string,string>>>;                                   // { Authorization: 'Bearer <token>' }
  lanHeaders(request: { method: string; pathAndQuery: string; body: Uint8Array }): Promise<Result<Record<string,string>>>;   // bearer plus X-Device-Proof
  authorizer(target: 'CLOUD' | 'LAN'): (request: { method: string; pathAndQuery: string; bodyBytes: Uint8Array }) => Promise<Record<string,string>>;   // the hook of the replica transport
  registerLanKey(): Promise<'REGISTERED' | 'NOT_APPLICABLE' | 'PENDING' | 'DEFECT'>;           // D10
  recoverLanAuth(): Promise<RecoverResult>;                                                     // D10
  state(): AuthState;                                                                         // for the status bar
  lanKeyState(): LanKeyState;
}
```
1. **Exchange**: `POST {adminBaseUrl}/device/v1/tokens` body `{credential, proof}` (closed, at most 4,096 bytes). `proof` is a compact JWS: header exactly `{"alg":"ES256","typ":"k2-device-pop+jwt"}`, payload exactly `{"aud":"cc-suit-device-token","iat":<int seconds>,"jti":"<uuid v4>","ath":"<base64url SHA-256 of the credential string>"}`, signature the 64 bytes of `keyStore.sign(alias, signingInput)` base64url-encoded (no padding). `iat` comes from the clock plus the learned offset. `jti` from `SecureRandomPort.uuid()`.
2. **Answer**: 200 `{access_token, token_type: "Bearer", expires_in}`. The token is held in memory only (E1 D5), with `expiresAt = now + expires_in`. The client never decodes the token for decisions except the binding check of step 6.
3. **Refresh**: the token is renewed when 80 percent of `expires_in` has passed (480 s for 600 s), or when `accessToken()` is called with less than 60 s left. Calls made while an exchange runs share its promise (single flight). 50 concurrent `accessToken()` calls make 1 exchange.
4. **Failure classes** (state of `DeviceAuth`): status 0, timeout, 408, 425, 429, 500, 502, 503, 504 gives `TRANSIENT` (retry after `fullJitterDelayMs(attempt, random)` imported from `@cc-suit/sync-core`, with the policy `RETRY_POLICY` of E5: base 1,000 ms, factor 2, cap 300,000 ms, full jitter, attempt reset to 1 after a success; no copy of the helper or the constants in this change, amendment A-25; `Retry-After` honoured when larger); 401 `DEVICE_PROOF_STALE` with a `Date` header gives a clock correction `offset = serverDate - localNow` and **one immediate retry**, a second stale answer gives `CLOCK_WRONG`; 401 `DEVICE_CREDENTIAL_INVALID` gives `CREDENTIAL_REJECTED` (the same answer for unknown, replayed proof and bad proof; the terminal cannot tell, and a replay of its own proof is excluded because `jti` is fresh); 401 `DEVICE_CREDENTIAL_REVOKED` gives `REVOKED`; 401 `DEVICE_CREDENTIAL_EXPIRED` gives `CREDENTIAL_EXPIRED`; 403 `TENANT_SUSPENDED` or `TENANT_NOT_ACTIVE` gives `TENANT_BLOCKED`; 422, 413 and other 4xx give `DEFECT`. `CREDENTIAL_REJECTED`, `REVOKED`, `CREDENTIAL_EXPIRED` and `TENANT_BLOCKED` stop the retry loop (retrying cannot succeed) and are shown as "this terminal must be enrolled again or unblocked by the administrator"; selling continues offline within the lease (D8) and sales are never deleted.
5. **Clock offset**: kept in memory, applied to every `iat` and `Date`-based decision of `DeviceAuth`; it is not applied to sale timestamps (the instance time rules documents, doc 3 section 7.2).
6. **Key binding check** (no generation reconciliation: the enrolment answer carries `generation`, amendment A-11): when the first token of a session arrives and its payload (base64url JSON, not verified: the terminal does not hold the JWKS) has a `cnf.jkt` different from the stored `deviceKeyJkt`, the state becomes `KEY_MISMATCH` (a defect) and the record is not changed. `DeviceAuth` never writes the credential record.
7. **LAN headers**: `lanHeaders` first gets `accessToken()` (the token may be expired within the LAN grace of E1 D13, so a LAN call with the last good token is allowed when the issuer is unreachable and the token expired less than the grace ago; the grace is the server's rule and the terminal simply keeps using the last token until `exp + 86,400 s`, a placeholder equal to `LAN_TOKEN_GRACE_SECONDS`), then builds the proof: header exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}`, payload exactly `{"aud":"cc-suit-device-lan","iat","jti","ath","htm","htu","bh"}` where `ath` is the base64url SHA-256 of the access token string, `htm` the upper-case method, `htu` the path and query exactly as sent, `bh` the base64url SHA-256 of the body bytes (the empty string hashes to `47DEQpj8HBSa-_TImW-5JCeuQeRkm5NMpJWZG3hSuFU`). The result is `{Authorization: 'Bearer <token>', 'X-Device-Proof': '<compact JWS>'}`. A new proof for every request.
8. **Nothing persisted, nothing logged**: no token, proof or credential is written anywhere or passed to a logger; error objects carry codes only.

### D6. Isolation and re-enrolment

`ALREADY_ENROLLED` is returned when a credential record exists and the flow is asked to enrol again, **unless** the user explicitly chooses "enrol again with a new PIN" (shown only when the state is `CREDENTIAL_REJECTED`, `REVOKED` or `CREDENTIAL_EXPIRED`). That re-enrolment is allowed only into the **same tenant and the same terminal id**: after the 201, if `tenant_id` or `terminal_id` differs from the stored record, the answer is discarded and the flow ends with `TENANT_CHANGE_REFUSED` (nothing is written, the old record stays, and the key of that attempt is deleted, D4 step 4). On a same-terminal re-enrolment the new record replaces the old one in one transaction and the replica is **not** cleared (same tenant and store, so the data is still correct); after the commit the previous key is removed with `keyStore.deleteKey(previousAlias)`.

**Moving a terminal to another tenant (amendment A-9, resolves OQ-P04-4).** The user chooses "enrol this terminal into another tenant" (a separate action, behind a confirmation that names the loss of local data). `enrolTerminal({ moveToNewTenant: true })` then runs, **before any request**: (1) `store.wipe({ allowUnsynced: false })`; when it throws `UNSYNCED_DATA` the flow stops with the result `UNSYNCED_DATA`, nothing was deleted and nothing was sent ("this terminal holds sales that were not uploaded; connect it to the server first"); this change adds no forced wipe, so unsent sales are never discarded; (2) `keyStore.deleteKey(previousAlias)` for the device key of the wiped record (idempotent); (3) the normal first-enrolment flow of D4 with a fresh alias. The flow reads the previous alias from the record before step 1. P04 holds no other key store secret after amendment A-5 (the `<alias>:public-jwk` secret is gone), so there is no `deleteSecret` call here; the encryption secret of the store belongs to E4 `createKeyStoreBackedEncryption` and stays, because the schema stays encrypted with it. If step 3 fails after the wipe, the terminal is blank and unenrolled and can enrol again with a PIN. The wipe is the only way a credential record of one tenant disappears; `credentials.put` of another tenant never happens on a store that still holds the first tenant's data.
The replica client (P03) refuses pages of another store (`STORE_MISMATCH`), and K4's cursor encodes the tenant, so a terminal enrolled in tenant A never receives or keeps tenant B data (criterion 9, terminal half). Tests: second enrolment refused; answer with another tenant discarded; the stored record unchanged byte for byte; the move path wipes, deletes the key and enrols; the move path with an unsent sale refuses and changes nothing.

### D7. Start without PIN and expiry warning

`EnrolmentGateComponent` is the component of the `enrolment` route. On init it reads the credential record: present gives `router.navigate(['/operator-login'])` (replace URL), absent shows the enrolment page. It shows a loading state while the store opens and a visible error with retry if the store cannot be read. No PIN is asked on any later start; a test starts the app 3 times with the same store and never renders the PIN field after the first success.
Credential expiry (E1: 365 days default, no renewal): `credentialStatus(record, now)` returns `OK`, `EXPIRING` (fewer than 30 days left, 2,592,000 s, placeholder) or `EXPIRED`. `EXPIRING` shows a banner on the operator-login screen through the status slot `identity` of this feature ("Terminal credential expires on <date>; ask the administrator for a new PIN"); `EXPIRED` also sets the `DeviceAuth` state (it cannot get tokens) and the same message. Neither blocks selling (the lease governs, D8).

### D8. Device lease

Doc 3 section 8.5: a terminal offline from every server loses the right to start a sale when the device lease expires; open sales can be finished. Default length 7 days (E7b registration lease, `architecture.md` D-4 item 4, OQ-P2-2): 7 x 86,400 = 604,800 s, configuration `deviceLeaseSeconds`. The clock of the lease is the time of the last **authenticated server reply**, which P03 already stores for every confirmed poll as `ReplicaCursorState.appliedAt` (a verified page or a verified empty delta is an authenticated reply, doc 3 section 6.9); before the first poll the reference is `enrolledAt`. OQ-P04-5.
`evaluateLease({ cursorState, enrolledAt, now, leaseSeconds, expiringWithinSeconds })` returns `{ state: 'VALID' | 'EXPIRING' | 'EXPIRED', expiresAt, remainingSeconds }` with `EXPIRING` when 86,400 s or less remain (placeholder), `EXPIRED` at zero or below. A clock earlier than the reference gives `remainingSeconds` equal to the full lease and sets `clockSkew`. `canStartSale` is false only when `EXPIRED` (the message is "reconnect to a server to continue selling"); it is read by P07. An expired lease never deletes data and never blocks finishing an open sale, tender or document (P10 and P24 do not read it).
The lease is a terminal-side rule only. The authoritative revocation of a device is the issuer (token exchange) and, on the LAN, the registration of the local instance and the branch server's list (P15, P25).

### D9. SQLite repository and migration

`identity/600-device-credential.sql`: `device_credential(id INTEGER PRIMARY KEY CHECK (id = 1), terminal_id TEXT NOT NULL, store_id TEXT NOT NULL, tenant_id TEXT NOT NULL, node_type TEXT NOT NULL CHECK (node_type = 'terminal'), generation INTEGER NOT NULL CHECK (generation >= 1), credential TEXT NOT NULL, credential_id TEXT, credential_expires_at TEXT, device_key_alias TEXT NOT NULL, device_key_jkt TEXT NOT NULL CHECK (length(device_key_jkt) = 43), lan_server_pin TEXT CHECK (lan_server_pin IS NULL OR length(lan_server_pin) = 43), enrolled_at TEXT NOT NULL) STRICT`. At most one row. `device-credential.sqlite.ts` replaces the E4 stub **in place** (`get`, `put` as an upsert of row 1, `clear`); `put` with another `tenantId` than the stored one is allowed by the repository (the flow decides, D6) because the port has no rule for it. Amendment A-10: the wiring file `src/adapter/repositories.ts` was created by E4 with an import of this very file and is never edited, so this change makes no edit to the adapter wiring. The `device-credential` block of `runStoreConformance` runs against SQLite in this change's tests.
The credential string is stored as is: the store is encrypted on Android (P02), and the string is useless without the device key (the exchange needs a proof). On the Node test adapter it is plain text in a temporary file removed after the test.

### D10. LAN key registration (finding F-1 of `pos-branch-server-sync-relay`)

A LAN proof carries no key, so the branch server verifies it against a registered public key (P15 D4): `PUT {branchServerBaseUrl}/lan/v1/device-keys/self`, body `{"devicePublicKey": {"kty":"EC","crv":"P-256","x":"...","y":"..."}}` (closed, at most 1,024 bytes; the member name `devicePublicKey` is amendment A-1 of E1 D13 item 6, the same name as `registerDevice` of the local MFL instance), authenticated by the LAN headers of D5 built over that exact body, with the key taken from the body (the proof is signed with the key being registered). Answers: 200 (idempotent; a repeat with the same key is 200), 422 `DEVICE_KEY_MISMATCH` (the thumbprint of the body key differs from the token's `cnf.jkt`: a defect), 401 uniform. The key is read with `keyStore.getPublicKey(deviceKeyAlias)` (amendment A-5); a `null` answer, or a thumbprint of that key that differs from `deviceKeyJkt`, gives the state `LAN_KEY_DEFECT` with no request. A LAN server that holds no key for `cnf.jkt` answers the uniform 401 and logs `KEY_UNKNOWN` internally; the client reaction is `recoverLanAuth()` below.
`registerLanKey()` (a member of `DeviceAuth`) runs (1) once after a successful enrolment when `branchServerBaseUrl` is set (best effort: a failure leaves the state `LAN_KEY_PENDING`, shown in the status slot as "branch server not set up yet", never undoes the enrolment), and (2) from `recoverLanAuth()`.
`recoverLanAuth()` is the one function every LAN client (P03 through P07's assembly, P06, P14, P18, P24, P25) calls after a 401 from a LAN server: step 1 get a fresh token (an exchange, to cover an expired token and a wrong clock), step 2 `registerLanKey()`, step 3 return `RECOVERED` or `FAILED` with the failure class. The caller retries its own request once on `RECOVERED`. At most one recovery runs at a time (single flight) and a new recovery starts at most 60 s after the last one finished (placeholder), so a branch server that stays down does not receive a registration loop. The 401 body is uniform by design, so the terminal cannot tell `KEY_UNKNOWN` from a stale clock; recovery does both.
`createLanFetch({ deviceAuth, baseFetch, recoverOn401? })` (`baseFetch: FetchLike`, `recoverOn401: boolean`, default `true`) wraps `fetch` for LAN callers that prefer a drop-in: it adds `lanHeaders` for the final method, path, query and body bytes, and, by default, on a 401 calls `recoverLanAuth()` once and repeats the request once. The option `recoverOn401` (default `true`) switches that off: with `recoverOn401: false` the wrapper adds the headers only, never calls `recoverLanAuth` and never repeats a request, and returns the 401 as received. P25 uses `false` for the local MFL instance, whose key registration is `registerDevice` with a one-time code and not the branch server route `PUT /lan/v1/device-keys/self` of `registerLanKey`. It never repeats a request whose body is a stream (all bodies of this system are bytes).
**Signing key alias.** Other changes (P24, P25) read the device key alias only from `DeviceCredentialRecord.deviceKeyAlias` (through `DeviceCredentialRepository.get()`); P04 exports no second accessor and no other change stores an alias.
The local MFL instance has its own registration (`registerDevice` with a one-time code, same member name `devicePublicKey` and same code `DEVICE_KEY_MISMATCH`, E7b and A-1); that is **P25's**, because it needs a screen for the code. P04 does not call it.

### D11. End-to-end specs (written by P23, listed here)

`enrol-with-valid-pin`, `enrol-wrong-pin-uniform-message`, `lan-key-registered-after-enrolment`, `enrol-rate-limited-countdown`, `restart-without-pin`, `enrolled-device-refuses-second-enrolment`, `move-to-another-tenant-refused-with-unsent-sales`, `expiring-credential-banner`. All use the fake enrolment endpoint of the TENANT_ADMIN dev stack or an in-process stub; none records the PIN or the credential.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| The 201 arrives and the write fails | PIN spent, terminal unusable | Retry 3 times, clear message, administrator reissues the PIN (the server keeps the terminal `enrolled`; reissue returns it to `pending`, `docs/api.md` line 297) |
| A second enrolment overwrites an enrolled terminal | Cloned or moved terminal | `ALREADY_ENROLLED`, `TENANT_CHANGE_REFUSED`; the move path wipes first and refuses unsent data (`UNSYNCED_DATA`) |
| Access token or proof in a log or trace | Impersonation for up to 10 minutes | Memory only, spy-logger test, Playwright rule |
| Terminal clock wrong | Every exchange refused with `DEVICE_PROOF_STALE` | Offset from the `Date` header, one immediate retry, `CLOCK_WRONG` shown |
| Backoff storms after an issuer outage | Load on ADMIN (R-E1-1) | Shared `fullJitterDelayMs` with the E5 cap of 300 s, single flight |
| Lease measured from a replica poll that is itself stale | Terminal sells for longer than 7 days | The poll time only advances on a verified authenticated reply (P03 D2 step 8) |
| Browser shell cannot pin the server certificate | LAN man in the middle | OQ-P04-3: pin enforced by native shells; browser mode is development only |

## Resolved by S-1 amendments and still open

Resolved by S-1 amendment (register in `factory/jobs/027-phase2-pos-and-signing/s1-review.md`):

1. Resolved by S-1 amendment A-11: the enrolment answer carries `generation`, `credential_id` and `expires_at`; the reconcile-from-first-token step is gone (D4 step 5, D5 step 6).
2. Resolved by S-1 amendment A-5: `KeyStorePort.deleteKey` and `getPublicKey`; no orphan key rule and no `<alias>:public-jwk` secret (D4 steps 4 and 6, D10).
3. Resolved by S-1 amendment A-22 (a): `app.routes.ts` redirects `''` to `enrolment` (exact match). E3 owns it; this change requests nothing.
4. Resolved by S-1 amendment A-8: `FetchLike` is an alias of `HttpPort['fetch']`, exported from `identity` for P06 (D1). E4 defines no injection token for `HttpPort`; the app provider that binds the global `fetch` is this feature's (`HTTP_FETCH` in `device-auth.token.ts`, task 5.6).
5. Resolved by S-1 amendment A-1: the LAN key source and the body member `devicePublicKey` (D10); the local MFL instance registration is P25's.
6. Resolved by S-1 amendment A-2: this change is the single owner of `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey` and `recoverLanAuth` (D1).
7. Resolved by S-1 amendment A-9: re-enrolment into another tenant through `LocalStore.wipe({ allowUnsynced: false })` then `deleteKey` (D6, OQ-P04-4).
8. Resolved by S-1 amendment A-10: `device-credential.sqlite.ts` replaces the stub in place; no wiring edit (D9).
9. Resolved by S-1 amendment A-20: the K2 fixtures are read from `vendor/k2/contracts/k2/examples/` (the copy at source-relative paths made by the orchestrator at the end of wave 0), not from a sibling path and not from `contracts/consumed/k2/`.

Still open:

10. **Runtime configuration** of the service addresses (D2, amendment A-27, the members listed there) is not decided by E3. Stored in WebView storage; a build-time alternative changes `config.ts` only.
11. **Server certificate pin enforcement.** `lanServerPin` is stored in `DeviceCredentialRecord` and exposed; the HTTP stack that enforces it is native (Capacitor plugin) and belongs to the shell change P22 and to P15 on the server. Not built here.
12. **The LAN registration route** is defined by P15 (`pos-branch-server-sync-relay` D4) and E1 D13 item 6, not by this change. P04 follows the register text (`devicePublicKey`); P15 D4 still names the body member `publicKey` and must switch (register A-1, consumers list).
13. **The two expiry members of the 201 answer.** The register adds `expires_at` while `device_credential_expires_at` stays. D4 step 5 stores `expires_at`; the relation of the two members is not stated in the register (E1 should say they are equal).
14. **No forced wipe.** The move path of D6 refuses unsent data and offers no administrator override; whether one is wanted (and who may approve it) is a product decision.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P04-1 | `generation` in the enrolment answer | Resolved by A-11: part of the answer, required | None |
| OQ-P04-2 | Runtime configuration | WebView storage key, https except loopback | Build-time config |
| OQ-P04-3 | Pin enforcement in the browser shell | Not possible, development only | Native shells enforce it |
| OQ-P04-4 | Re-enrol into another tenant | Resolved by A-9: explicit move path, `wipe({allowUnsynced: false})` then `deleteKey`, refused with unsent sales | A forced wipe is a later product decision |
| OQ-P04-5 | Lease clock | Last confirmed poll, else enrolment time | A dedicated record or the registration renewal of E7b |
| OQ-P04-6 | Credential expiry warning | 30 days before expiry | Constant |
| OQ-P04-7 | Unused keys after a failed attempt | Resolved by A-5: `deleteKey` after any failed attempt | None |
| OQ-P04-8 | Request timeouts | 15,000 ms enrolment, 10,000 ms exchange | Constants |
| OQ-P04-9 | Minimum interval between LAN recoveries | 60 s | Constant |
