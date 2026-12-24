# Capability: branch-cloud-relay

The relay worker, the gap-confirmation relay, and the identity and token manager of the branch server. Design D6 and D8. Cloud calls in tests use a fake cloud client (the in-memory `CLOUD` server of E5) and a fake token endpoint; no network.

## ADDED Requirements

### Requirement: Keys and bodies travel unchanged
The relay SHALL build each request from stored rows, with `kind`, `key`, `createdAt`, `bodySha256` and `body` equal to the stored values, a new `batchId`, the branch `storeId`, `apiVersion` `1`, and `X-Sync-Api-Version: 1`. It SHALL never create a key and never edit a body.

#### Scenario: Byte equality
- **WHEN** 10 items are relayed
- **THEN** for each item the canonical JSON of the body sent SHALL equal `body_text` of the row and `sha256` of it SHALL equal `bodySha256`, and the key parts SHALL equal the stored ones

#### Scenario: Return travels like a sale
- **WHEN** a `SALE`-kind item with body `{"kind":"RETURN",...}` (sequence 6) and one with `{"kind":"SALE",...}` (sequence 5) of the same terminal are relayed
- **THEN** both SHALL be sent in ascending sequence with the same key format, the body bytes of each SHALL equal `body_text` including the root member `kind`, and the relay SHALL contain no branch on `kind` (a test with a fake cloud that records the bodies)

#### Scenario: Order per terminal
- **WHEN** rows of terminals `T1` (sequences 5, 6, 7) and `T2` (3, 4) are pending
- **THEN** the items of `T1` SHALL be sent in ascending sequence and the items of `T2` in ascending sequence

### Requirement: Batch limits follow the smaller of the two sides
A relay request SHALL hold at most `min(100, X-Sync-Max-Batch-Items of the cloud)` items and at most `min(1,048,576, X-Sync-Max-Batch-Bytes of the cloud)` bytes of request body.

#### Scenario: 250 pending items
- **WHEN** 250 small items are pending and the cloud advertises no limits
- **THEN** the relay SHALL send requests of 100, 100 and 50 items

#### Scenario: Cloud advertises 40 items
- **WHEN** the cloud answers with `X-Sync-Max-Batch-Items: 40`
- **THEN** the next request SHALL hold 40 items

#### Scenario: Byte limit
- **WHEN** 30 items of 60,000 bytes each are pending
- **THEN** each request SHALL stay at or below 1,048,576 bytes (at most 17 items: 17 x 60,000 = 1,020,000 bytes plus envelope)

### Requirement: Outcomes of a request
The relay SHALL apply the table of design D8: per-key `ACCEPTED`, `ALREADY_KNOWN` and `ACCEPTED_WITH_GAP` mark the row DONE at level 2; per-key `REJECTED` marks it REJECTED with the code; transient failures return rows to `PENDING` with full-jitter backoff (base 1,000 ms, factor 2, cap 300,000 ms, reset after any 200, `Retry-After` honoured when larger); 401 renews the token once and retries at once; 426 sets `update_required` and continues on the normal schedule; 413 halves the batch; 400, 403 and 404 set `relay_defect` and retry at the cap. No item SHALL be dropped or quarantined by a whole-request failure.

#### Scenario: Partial success
- **WHEN** the cloud accepts 4 of 5 items and rejects 1 with `VALIDATION_FAILED`
- **THEN** 4 rows SHALL be DONE at level 2, 1 row REJECTED with code `VALIDATION_FAILED`, and the cloud SHALL have received the 5 items once

#### Scenario: Transient failure keeps order and items
- **WHEN** the cloud answers 503 twice, then 200
- **THEN** the same 5 keys SHALL be sent 3 times, the delays SHALL not exceed the ceilings 1,000 ms and 2,000 ms (fake random at its maximum) and the final state SHALL be 5 DONE

#### Scenario: Retry-After wins when larger
- **WHEN** the cloud answers 429 with `Retry-After: 30` after one failure (ceiling 1,000 ms)
- **THEN** the next attempt SHALL be at least 30 s later

#### Scenario: Token refused once
- **WHEN** the cloud answers 401 and the next call with a renewed token answers 200
- **THEN** the relay SHALL have called the token endpoint once and SHALL not wait for a backoff

#### Scenario: Version hold
- **WHEN** the cloud answers 426 with `supportedMajorVersions [2]`
- **THEN** rows SHALL stay `PENDING`, `update_required` SHALL be true, no row SHALL be rejected, and the LAN API SHALL keep accepting items

#### Scenario: Too large
- **WHEN** the cloud answers 413 for a batch of 100
- **THEN** the relay SHALL retry with 50 and 50

#### Scenario: Defect state
- **WHEN** the cloud answers 403 `STORE_MISMATCH`
- **THEN** `relay_defect` SHALL be true, the rows SHALL stay `PENDING`, and the next attempt SHALL be at the 300,000 ms cap

#### Scenario: Worker restart
- **WHEN** the process is killed while a request is in flight and restarted
- **THEN** `IN_FLIGHT` rows SHALL return to `PENDING` at start and the cloud SHALL end with each key once

### Requirement: Gap confirmations are relayed
A confirmation accepted at the branch (route 4) SHALL be inserted in `relay_confirmation` inside the transaction of the P12 receiver, through its `onConfirmed(tx, confirmation)` hook (finding F-10, decided 2026-12-23), so the confirmation and its relay row commit together or not at all (a failure of the insert answers 503 and rolls the confirmation back; once per `(terminal, sequence)`), and sent to the cloud route 4 in requests of at most 100 until each answers `RECORDED`, `NOT_A_GAP` or `ALREADY_RESOLVED`, with the retry rules above.

#### Scenario: Confirmation reaches the cloud
- **WHEN** a terminal confirms sequence 4 as `CANCELLED` and the cloud is reachable
- **THEN** the cloud gap of sequence 4 SHALL become `CLOSED` and `relay_confirmation` SHALL be done

#### Scenario: Cloud down at confirmation time
- **WHEN** the cloud is down, then returns
- **THEN** the confirmation SHALL be delivered once after it returns

### Requirement: Branch identity and token manager
The service SHALL read `BRANCH_IDENTITY_FILE` at start, refuse it when its mode allows group or world access, import the private key as non-extractable, and never log it. `TokenManager` SHALL exchange `{credential, proof}` at `K2_TOKEN_URL` with the exchange proof of E1 D3 (header exactly `{"alg":"ES256","typ":"k2-device-pop+jwt"}`, payload exactly `aud` `cc-suit-device-token`, `iat`, `jti`, `ath`), renew at 80 percent of `expires_in`, keep the token in memory only, correct the clock offset from the HTTP `Date` header after a 401 `DEVICE_PROOF_STALE` and retry once, and set the state `credential_invalid` after 401 `DEVICE_CREDENTIAL_REVOKED` or `DEVICE_CREDENTIAL_EXPIRED`.

#### Scenario: Proof shape
- **WHEN** the manager builds a proof for the example credential
- **THEN** it SHALL validate against `device-pop-proof.v1.schema.json` of E1, `ath` SHALL equal the base64url SHA-256 of the credential string, and the signature SHALL verify with the example public key (P1363, 64 bytes)

#### Scenario: Renewal time
- **WHEN** the exchange answers `expires_in` 600
- **THEN** the next exchange SHALL be at 480 s on the fake clock

#### Scenario: Stale proof corrects the clock
- **WHEN** the endpoint answers 401 `DEVICE_PROOF_STALE` with a `Date` header 90 s ahead of the local clock
- **THEN** the manager SHALL retry once with `iat` corrected by that offset and succeed

#### Scenario: Revoked credential
- **WHEN** the endpoint answers 401 `DEVICE_CREDENTIAL_REVOKED`
- **THEN** the state SHALL be `credential_invalid`, the relay and the pullers SHALL stop calling the cloud, `/healthz` SHALL still answer 200 and the LAN API SHALL keep working

#### Scenario: File permissions
- **WHEN** the identity file has mode 0640
- **THEN** the process SHALL exit with a message naming `BRANCH_IDENTITY_FILE` and not printing its content

#### Scenario: No secret in logs
- **WHEN** the log is scanned after 3 exchanges and 1 failure
- **THEN** it SHALL not contain the credential string, the token, or any JWK member `d`
