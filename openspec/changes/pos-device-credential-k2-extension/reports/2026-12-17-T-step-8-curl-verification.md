# Step T8 Report - Manual Endpoint Verification with curl (CC_SUIT_TENANT_ADMIN)

Date: 2026-12-17. The harness `dist-dev/scripts/dev-server.js` of the unit (the Lambda handler behind a `node:http` server) on
127.0.0.1:3290 and 3291, its local database (55434), and, in the second run, the ADMIN dev server of group A on 3190 (its
database on 55432). A tenant was inserted as the bootstrap superuser in both databases (`tenant_ref` with 4 stores and 10
terminals; the `tenant` row of ADMIN). The tenant user token is the one of `npm run dev:token`. The device key and the
proofs come from a one-off Node script that is not committed. Credentials, tokens and PINs are replaced by `<redacted-...>`.
The transcript was produced by one script and is shown here without edits except line length.

```
tenant_ref active
=========== RUN 1: ADAPTERS=local, the stand-in issuer ===========

### 1. create a store and three terminals (C01 for run 1, C02 and C03 for run 2)
store created
terminals: C01 C02 C03 (PINs kept, not printed)

### 2. enrol C01 with its PIN and a compact JWK: 201, a credential, no-store (generation 1)
HTTP/1.1 201 Created
cache-control: no-store
{"data":{"terminal_id":"5740f378-65d3-4b4a-8f81-cbd068031ce9","tenant_id":"00000000-0000-4000-8000-0000000009a1","store_id":"db617ef0-a25c-4473-ba2d-8062667be7ea","device_credential":"<redacted-jwt>","device_credential_expires_at":"2027-01-17T00:06:58.737Z"},"message":"Terminal enrolled"}decoded cla
{"node_type":"terminal","generation":1,"roles":["terminal"],"scopes":2,"cnf":["jkt"]}

### 3. the same PIN again: 401 ENROLMENT_REJECTED
HTTP/1.1 401 Unauthorized
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

### 4. a K9 heartbeat with the credential of C01: 202
HTTP/1.1 202 Accepted

### 5. reissue the PIN of C01 (revokes generation 1) and enrol again (generation 2)
PIN reissued
HTTP/1.1 201 Created
generation 2

### 6. the old credential (generation 1) is refused at once: 401; the new one is accepted: 202
HTTP/1.1 401 Unauthorized
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"f81c237f-8f12-4537-a31c-c2cc9bf02905","code":"UNAUTHENTICATED"}
HTTP/1.1 202 Accepted

### 7. a user token on the K9 channel: 401. A device credential on a console route GET /v1/stores: 401
HTTP/1.1 401 Unauthorized
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"UNAUTHENTICATED"}
HTTP/1.1 401 Unauthorized
{"message":"A valid credential is required","code":"UNAUTHENTICATED"}

### 8. the credential of C01 does not speak for another node: the heartbeat names C02: 403 CREDENTIAL_MISMATCH
HTTP/1.1 403 Forbidden
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"f0a95734-7663-45bf-8cf4-3cef9c74bfd3","code":"CREDENTIAL_MISMATCH"}
run 1 server stopped

=========== RUN 2: against the ADMIN dev server (real K2 issuer) ===========
duplicate key value violates unique constraint "tenant_pkey"

### 9. enrol C02: 201, the credential is the opaque one of ADMIN (<tenant>.<43 characters>), not a token
HTTP/1.1 201 Created
cache-control: no-store
shape of the credential: <tenant>.<43 chars>

### 10. the credential is not accepted on K9 as it is (401), only the access token ADMIN issues for it
HTTP/1.1 401 Unauthorized
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"UNAUTHENTICATED"}

### 11. exchange the credential and a proof of possession at ADMIN: 200, a K2 token
token_type=Bearer expires_in=600
{"alg":"RS256","kid":"k1","node_type":"terminal","generation":1,"roles":["terminal"],"ttl":600}

### 12. a K9 heartbeat with the token ADMIN issued: 202
HTTP/1.1 202 Accepted

### 13. the same credential and proof again: 401 DEVICE_CREDENTIAL_INVALID (replay)
HTTP/1.1 401 Unauthorized
{"error":{"code":"DEVICE_CREDENTIAL_INVALID","message":"The credential or the proof is not valid"}}

### 14. stop ADMIN and enrol C03: 503 ISSUER_UNAVAILABLE and the PIN stays valid
HTTP/1.1 503 Service Unavailable
{"message":"The credential issuer is not available: try again later","code":"ISSUER_UNAVAILABLE"}

### 15. ADMIN back: the same PIN enrols C03: 201
HTTP/1.1 201 Created
cache-control: no-store

### 16. no secret in the logs of the two servers
server1.log: 0 matches
server2.log: 0 matches
admin.log: 0 matches
admin2.log: 0 matches

### 17. rows written in the database of TENANT_ADMIN
[
  { code: 'C01', status: 'enrolled', credential_generation: 2 },
  { code: 'C02', status: 'enrolled', credential_generation: 1 },
  { code: 'C03', status: 'enrolled', credential_generation: 1 }
]
[
  'terminal.created 27494fad-e828-4fa1-b2f7-4dacfd2da570',
  'terminal.created 27494fad-e828-4fa1-b2f7-4dacfd2da570',
  'terminal.created 27494fad-e828-4fa1-b2f7-4dacfd2da570',
  'terminal.enrolled device',
  'terminal.enrolled device',
  'terminal.enrolled device',
  'terminal.enrolled device',
  'terminal.pin_reissued 27494fad-e828-4fa1-b2f7-4dacfd2da570'
]

servers stopped
```

## What the run shows

- **Run 1 (stand-in, `ADAPTERS=local`).** Enrolment with a compact JWK answers 201 `no-store` with a K2 device token as the
  credential (generation 1, role `terminal`, two scopes, a `cnf.jkt`). The PIN is single-use (401 `ENROLMENT_REJECTED`). A K9
  heartbeat with it is 202. After a reissue and a new enrolment the generation is 2, the old credential is refused at once
  (401, before its expiry) and the new one is accepted. A user token on K9 and a device credential on `GET /v1/stores` are
  401, and a heartbeat that names another node is 403 `CREDENTIAL_MISMATCH`.
- **Run 2 (the real issuer).** Enrolment with the ADMIN dev server answers 201 with the opaque credential of ADMIN
  (`<tenant>.<43 characters>`); that string is not a K9 credential (401). Exchanged at ADMIN with a proof of possession it
  gives a 600 s RS256 token (generation 1, role `terminal`), which K9 accepts (202) against the key set of ADMIN. The same
  proof again is 401 `DEVICE_CREDENTIAL_INVALID`.
- **ADMIN down.** The enrolment of C03 answers 503 `ISSUER_UNAVAILABLE`, and after ADMIN is back the **same PIN** enrols it (201).
- **No secret in a log.** The four server logs hold no credential, token or PIN.
- **Rows.** C01 `enrolled` generation 2, C02 and C03 `enrolled` generation 1; the audit holds one `terminal.enrolled` (actor
  `device`) per enrolment, one `terminal.pin_reissued` and the three `terminal.created`.

## What the first runs showed and what was changed

- The first run had empty PINs: the script created the terminals without `max_terminals` in `tenant_ref`, and the unit answers
  `TENANT_NOT_PROVISIONED` until the entitlements are known. This is the documented behaviour; the seed of the script now sets it.
- The reissue route is `/v1/terminals/{id}/pin/reissue`, as in the docs.

## Restore (T8.4)

The harnesses were stopped, the data of both databases cleared and `.local/issuer-keys` of ADMIN deleted. Both databases were
compared with their baselines (the T7 report for the unit, the A8 report for ADMIN): identical.
