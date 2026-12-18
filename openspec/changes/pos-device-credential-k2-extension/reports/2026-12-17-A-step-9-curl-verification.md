# Step A9 Report - Manual Endpoint Verification with curl (CC_SUIT_ADMIN)

Date: 2026-12-17. The harness `dist/scripts/dev-server.js` (the Lambda handler behind a `node:http` server) on 127.0.0.1:3190,
the local database, a tenant inserted as the bootstrap superuser, a P-256 key and the proofs made by a one-off Node script
that is not committed. The issue keys are the dev-only placeholders of `.env.example`. Credentials and tokens are replaced
by `<redacted-...>`. The raw transcript was produced by one script and is reproduced here without edits except line length.

```
tenant a9 active
server pid up on 3190

### 1. issue without a service key: 401
$ curl -si -X POST http://127.0.0.1:3190/k2/v1/device-credentials -d '<body>'
HTTP/1.1 401 Unauthorized
cache-control: no-store
{"error":{"code":"UNAUTHENTICATED","message":"A valid service key is required"}}

### 2. issue (201, no-store)
HTTP/1.1 201 Created
cache-control: no-store
Cache-Control: no-store
body: {"credential_id":"886a9fe6-0b4c-4a24-9241-21aff71ebe3c","credential":"<redacted-credential>","generation":1,"cnf":{"jkt":"_7W1pn2XXKWv91jQBcIDLe9r82W1-erRfJHbzhUh3R8"},"issued_at":"2026-12-17T22:48:28.651Z","expires_at":"2027-12-17T22:48:28.651Z"}

### 3. issue again: generation 2, first is superseded
{"credential_id":"b58e848d-e4cf-4963-8669-907df8538680","credential":"<redacted-credential>","generation":2,"cnf":{"jkt":"_7W1pn2XXKWv91jQBcIDLe9r82W1-erRfJHbzhUh3R8"},"issued_at":"2026-12-17T22:48:28.801Z","expires_at":"2027-12-17T22:48:28.801Z"}

### 4. exchange the old credential: 401 DEVICE_CREDENTIAL_REVOKED
$ curl -si -X POST http://127.0.0.1:3190/device/v1/tokens -d '{credential:<redacted>,proof:<redacted>}'
HTTP/1.1 401 Unauthorized
{"error":{"code":"DEVICE_CREDENTIAL_REVOKED","message":"The credential was revoked"}}

### 5. exchange the new credential: 200, decode the token (design D5)
HTTP/1.1 200 OK
cache-control: no-store
Cache-Control: no-store
body: token_type=Bearer expires_in=600
{"header":{"alg":"RS256","kid":"k1","typ":"JWT"},"payload":{"iss":"cc-suit-admin","sub":"00000000-0000-4000-8000-0000000009d1","aud":"cc-suite","roles":["terminal"],"tenant_id":"00000000-0000-4000-8000-0000000009a1","store_id":"00000000-0000-4000-8000-0000000009c1","node_type":"terminal","scopes":[{"type":"store","id":"00000000-

### 6. GET /.well-known/jwks.json and verify the token signature with the published key
HTTP/1.1 200 OK
cache-control: public, max-age=300
signature VALID kid=k1

### 7. replay the same proof: 401 DEVICE_CREDENTIAL_INVALID
$ curl -si -X POST http://127.0.0.1:3190/device/v1/tokens -d '{credential:<redacted>,proof:<same proof as step 5>}'
HTTP/1.1 401 Unauthorized
{"error":{"code":"DEVICE_CREDENTIAL_INVALID","message":"The credential or the proof is not valid"}}

### 8. stale proof (iat 120 s ahead): 401 DEVICE_PROOF_STALE with a Date header
HTTP/1.1 401 Unauthorized
Date: Thu, 17 Dec 2026 22:48:29 GMT
{"error":{"code":"DEVICE_PROOF_STALE","message":"The proof is too old or too new: correct the clock with the Date header"}}

### 9. revoke generation 2: 204, then exchange: 401 DEVICE_CREDENTIAL_REVOKED
$ curl -si -X POST http://127.0.0.1:3190/k2/v1/device-credentials/revoke -H 'x-service-key: <issue-key>' -d '{tenant_id,node_id,generation:2}'
HTTP/1.1 204 No Content
HTTP/1.1 401 Unauthorized
{"error":{"code":"DEVICE_CREDENTIAL_REVOKED","message":"The credential was revoked"}}

### 10. revoke again: still 204 and no second audit record
HTTP/1.1 204 No Content

### 11. tenant-admin issues a branch_server: 403 NODE_TYPE_NOT_ALLOWED
HTTP/1.1 403 Forbidden
{"error":{"code":"NODE_TYPE_NOT_ALLOWED","message":"This caller cannot issue this node type"}}

### 12. the mfl key issues a branch_server credential: 201 (key configured in the dev environment)
HTTP/1.1 201 Created

### 13. a private key member is refused: 422 DEVICE_KEY_REJECTED
HTTP/1.1 422 Unprocessable Entity
{"error":{"code":"DEVICE_KEY_REJECTED","message":"The device public key is not an acceptable P-256 key"}}

### 14. databases rows and audit actions written
[
  {
    node_type: 'branch_server',
    generation: 1,
    status: 'active',
    revoke_reason: null,
    issued_by: 'mfl-fiscal-config'
  },
  {
    node_type: 'terminal',
    generation: 1,
    status: 'revoked',
    revoke_reason: 'superseded',
    issued_by: 'tenant-admin'
  },
  {
    node_type: 'terminal',
    generation: 2,
    status: 'revoked',
    revoke_reason: 'revoked',
    issued_by: 'tenant-admin'
  }
]
[
  'device_credential.issued system tenant-admin',
  'device_credential.superseded system tenant-admin',
  'device_credential.issued system tenant-admin',
  'device_credential.revoked system tenant-admin',
  'device_credential.issued system mfl-fiscal-config'
]

### 15. no secret in the server log
0
0 matches

server stopped
```

## invoke local against the same bodies (A9.3)

Two sample events were added under `events/` (`post-device-credential.json`, `post-device-token.json`), built from the contract
examples. `npx serverless invoke local -f api --stage local --path <event>` and curl answered the same:

| Request (contract example body) | curl | invoke local |
|---|---|---|
| `POST /k2/v1/device-credentials` (example tenant does not exist) | 404 `TENANT_NOT_FOUND` | 404 `TENANT_NOT_FOUND` |
| `POST /device/v1/tokens` (golden request) | 401 `DEVICE_CREDENTIAL_INVALID` | 401 `DEVICE_CREDENTIAL_INVALID` |

## What the run showed and what was changed because of it

- The run showed two `cache-control` headers on the 201 and 200 answers (the adapter's and the unit's, spelled differently).
  The unit now uses the lower-case spelling of the rest of the code and the answer has one.
- A first run without the issue keys on the server answered 401 to every call, as specified (no key configured, nobody can
  authenticate). The keys were then given to the server.

## Restore (A9.4)

The harness was stopped, the rows were removed, `.local/issuer-keys` created by the run was deleted and the database was compared
with the baseline of the A8 report: identical.

## A10 (A10.1)

N/A: this change builds no user interface in this repository.
