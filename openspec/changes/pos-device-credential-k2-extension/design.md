# Design: Device credential and device access token (K2 extension)

Sources: `factory/jobs/027-phase2-pos-and-signing/architecture.md` (D-4, R-6, OQ-21, change table row E1) and
`parallel-plan.md` (sections 3.3 row 4, 5 wave 0 lane 0C, 6 row E1); `docs/pos-platform/02-technical-architecture.md`
(K2, ADR-003, ADR-007); the three repos on `main`, read-only, on 2026-12-04:
`CC_SUIT_ADMIN` (`src/issuer/`, `src/tokens/`, `contracts/k2/`, `src/app/routes.ts`, `db/changelog/changes/0015-refresh-token.sql`,
`docs/contracts.md`), `CC_SUIT_TENANT_ADMIN` (`src/terminals/enrolment/`, `src/adapters/dev-*.ts`, `src/fleet/ingest.ts`,
`src/fleet/wire.ts`, `src/auth/verify-tenant-token.ts`, `docs/security-pin.md`), `CC_SUIT_MAESTRA` (`src/auth/`,
`src/http/feed/routes.ts`, `contracts/consumed/`, `test-support/k2/test-issuer.ts`).

## Context

The device identity of Phase 2 has to work in three places that today cannot share it: the master (K4 pull), the
fleet ingestion of TENANT_ADMIN (K9), and the new POS and MFL cloud services. The only component that every other
unit already trusts for tokens is the K2 issuer in ADMIN (RS256, `GET /.well-known/jwks.json`, consumers cache and
refetch on an unknown `kid`). So the credential issuer goes there (OQ-21, answered in D-4), and the other units only
verify.

What exists and is reused: `TokenService` (`signDocument`, `verify`, clock skew 60 s), `KeyService` (active and
retiring keys, `retireKeys` after token lifetime plus JWKS max-age), `newTenantToken` and `parseTenantToken`
(`src/issuer/secrets.ts`, opaque `<tenant_id>.<random>` with only a SHA-256 stored), the `refresh_token` table
pattern (`0015-refresh-token.sql`), `withTenant` and forced RLS, `recordAudit`, the `Route` table and the
`serverless.yml` parity test (`src/handlers/serverless-config.test.ts`), `StaticServiceCallerAuthenticator` and
the `x-service-key` header (`src/adapters/static-service-caller.ts`), and in TENANT_ADMIN the `DeviceCredentialIssuer`
port (`src/ports/terminal-ports.ts`), `callIssuer` (time-limited call, 503 `ISSUER_UNAVAILABLE`),
`KeySetTokenVerifier` and the `bounded-http` adapter.

## Goals / Non-Goals

**Goals**
- One device identity model for terminals and branch servers, verifiable by any unit with the JWKS and no shared secret.
- Proof of possession of the device key at the only place where the long-lived credential is used.
- Revocation that stops new tokens at once and has a stated, tested bound for tokens in flight (R-6).
- Frozen contract files (schemas, golden tokens, JWKS example, request and response examples) that POS (P04, P16)
  and MFL (M03) copy as fixtures before the issuer exists.
- No change to K1, K3, K4, K9 message shapes.

**Non-Goals**: see the last bullet of "Impact" in `proposal.md` (LAN verifier code (the LAN model itself is D13), MFL as a caller,
credential renewal, attestation, ADMIN console screens, AWS adapters, E2 items).

## Decisions

### D1. Vocabulary and the three artefacts

| Artefact | What it is | Lifetime | Who sees it |
|---|---|---|---|
| **Device key** | An ECDSA P-256 key pair made on the device (non-extractable where the platform allows). The public half is sent once, at enrolment. | Life of the enrolment | Private half: the device only |
| **Device credential** | Opaque secret `<tenant_id>.<43 base64url characters>`. ADMIN stores its SHA-256 and the public key. | 365 days default (`DEVICE_CREDENTIAL_TTL_SECONDS`) | The device, and ADMIN. TENANT_ADMIN passes it through once and never stores it (as today) |
| **Device access token** | A K2 JWT, RS256, `aud` `cc-suite`, claims in D5. | 600 s default (`DEVICE_ACCESS_TOKEN_TTL_SECONDS`, 300 to 900) | Every cloud consumer |
| **Proof** | A JWS signed with the device key, one per exchange (D3). | 60 s window, single use | ADMIN |

`node_type` is `terminal` or `branch_server` (the K9 `NodeType`, `CC_SUIT_TENANT_ADMIN/src/fleet-contract/types.ts`).
The role claim is `terminal` for a terminal and `branch-relay` for a branch server, the two values the master already
maps to `feed.pull` (`CC_SUIT_MAESTRA/src/auth/permissions.ts`).

### D2. The credential record

Table `device_credential` (changeset `device-credential.sql`, number `0019` on the line the first build used and `0024` on the deployed one, tenant-table template with forced RLS, roles
`admin_app_tenant` and `admin_migrator`; no platform policy, nothing reads it across tenants):

| Column | Type | Rule |
|---|---|---|
| `id` | uuid PK default `gen_random_uuid()` | the credential id |
| `tenant_id` | uuid NOT NULL, FK `tenant(id)` | RLS column |
| `store_id` | uuid NOT NULL | from the issue request; ADMIN holds no store registry |
| `node_id` | uuid NOT NULL | terminal id, or the provisioning id of a branch server |
| `node_type` | text NOT NULL, CHECK in (`terminal`, `branch_server`) | |
| `generation` | integer NOT NULL, CHECK >= 1 | assigned by ADMIN (D4) |
| `device_public_jwk` | jsonb NOT NULL | `{kty, crv, x, y}` only |
| `cnf_jkt` | text NOT NULL, CHECK length 43 | RFC 7638 thumbprint of the key (D3) |
| `secret_hash` | text NOT NULL UNIQUE | SHA-256 hex of the random part (`hashToken`) |
| `status` | text NOT NULL, CHECK in (`active`, `revoked`) | |
| `issued_at`, `expires_at` | timestamptz NOT NULL | |
| `revoked_at` | timestamptz NULL | |
| `revoke_reason` | text NULL, CHECK in (`superseded`, `revoked`) | |
| `issued_by` | text NOT NULL | caller id (`tenant-admin`, `mfl-fiscal-config`) |

Constraints: `UNIQUE (tenant_id, node_id, generation)`; partial `UNIQUE (tenant_id, node_id) WHERE status = 'active'`
(one live credential per node); index on `(tenant_id)`. Grants to `admin_app_tenant`: `SELECT`, `INSERT`,
`UPDATE (status, revoked_at, revoke_reason)`. No `DELETE`. Rationale for opaque over a signed credential: revocation
is a row update, nothing about the credential needs to be public, and a stolen verifier key never forges one.

Table `device_proof_seen` (changeset `device-proof-seen.sql`, number `0020` and `0025`, same template): `tenant_id`, `credential_id`
(FK, `ON DELETE CASCADE`), `jti` uuid, `seen_at`, `PRIMARY KEY (credential_id, jti)`. Grants `SELECT, INSERT, DELETE`.
Rows older than 300 s are deleted by the exchange that writes a new row for the same credential (no scheduled job).

Both tables are registered in `tests/isolation/admin-registry.ts` (isolation harness audit) and in the role-grant
tests of `tests/db/roles.db.test.ts`.

### D3. Device key and proof of possession

- Key: ECDSA P-256 (`ES256`), sent as a JWK object with exactly `kty` `EC`, `crv` `P-256`, `x`, `y` (each 43 base64url
  characters). Any other member, in particular `d`, is refused with 422 `DEVICE_KEY_REJECTED` and the value is never
  logged. Assumption: WebCrypto ECDSA P-256 exists in the terminal runtime (Angular 21 + Capacitor) and in Node 22 on
  the branch server (OQ-E1-3).
- Thumbprint `jkt`: RFC 7638, base64url (no padding) of SHA-256 over the UTF-8 text
  `{"crv":"P-256","kty":"EC","x":"<x>","y":"<y>"}` (members in that order, no spaces). It replaces the dev
  `keyThumbprintOf` (SHA-256 of the key text, `dev-device-credential.ts` line 24). Claim form: `"cnf": { "jkt": "<jkt>" }`
  (RFC 7800).
- Wire form of the key between units: the TENANT_ADMIN enrolment body keeps its field `device_public_key` as a string
  (`src/terminals/enrolment/enrolment-body.ts`, mapped to `devicePublicKey`; unchanged route `POST /device/v1/enrolments`); the string is the JSON
  text of the JWK. TENANT_ADMIN parses it, and the issue request carries the object.
- Proof of possession: a compact JWS, **header exactly** `{"alg":"ES256","typ":"k2-device-pop+jwt"}` (any other
  member, including `jwk`, `kid`, `crit`, is invalid), **payload exactly** `{"aud":"cc-suit-device-token","iat":<int>,
  "jti":"<uuid>","ath":"<base64url SHA-256 of the credential string>"}`, signature in IEEE P1363 form (64 bytes),
  verified against the stored `device_public_jwk`, never against a key sent in the request. `ath` ties the proof to
  the credential presented. The proof is bound to no URL (the endpoint is the only place it is accepted, `aud` is a
  constant). Replay: `jti` is unique per credential for 300 s (D2), `iat` is accepted within 60 s either way, so a
  captured proof is useless after 60 s and unusable twice before.

### D4. Service routes (issue and revoke)

Callers are services, authenticated with `x-service-key` against a key per caller (a new
`DeviceIssuerAuthenticator` in `src/issuer/device-credentials.ts`, constant-time compare of SHA-256 digests as in
`static-service-caller.ts`). Configuration (`K2_ISSUE_KEY_TENANT_ADMIN` required in cloud stages, `K2_ISSUE_KEY_MFL`
optional; each at least 32 characters). Allowed node types per caller: `tenant-admin` may issue and revoke
`terminal`; `mfl-fiscal-config` may issue and revoke `branch_server`. Without a configured MFL key no branch-server
credential can be issued.

`POST /k2/v1/device-credentials` (`databaseRole: 'tenant'`, tenant opened from the body after the key check):

```json
{
  "tenant_id": "5b1f3c2e-8a44-4d7b-b2d1-000000000001",
  "store_id": "5b1f3c2e-8a44-4d7b-b2d1-0000000000a1",
  "node_id": "5b1f3c2e-8a44-4d7b-b2d1-0000000000b1",
  "node_type": "terminal",
  "device_public_key": { "kty": "EC", "crv": "P-256", "x": "<43 chars>", "y": "<43 chars>" }
}
```

Response `201`, `Cache-Control: no-store`:

```json
{
  "credential_id": "<uuid>",
  "credential": "<tenant_id>.<43 chars>",
  "generation": 3,
  "cnf": { "jkt": "<43 chars>" },
  "issued_at": "2030-01-01T00:00:00.000Z",
  "expires_at": "2031-01-01T00:00:00.000Z"
}
```

Rules, in the order checked: caller key (401 `UNAUTHENTICATED`, as K1 pull); body is closed and valid (422
`VALIDATION_FAILED`); node type allowed for the caller (403 `NODE_TYPE_NOT_ALLOWED`); key acceptable (422
`DEVICE_KEY_REJECTED`); tenant exists and is `active` (403 `TENANT_SUSPENDED`, 403 `TENANT_NOT_ACTIVE`, 404
`TENANT_NOT_FOUND`); node identity consistent: if the node already has any credential row, `store_id` and `node_type`
must equal it (409 `NODE_IDENTITY_CONFLICT`). Then, in one tenant transaction under
`pg_advisory_xact_lock(hashtextextended(node_id::text, 0))`: mark every `active` row of the node `revoked` with reason
`superseded`, insert the new row with `generation = max(generation) + 1` (1 for a node without rows), record audit.
**ADMIN assigns the generation** (decision, OQ-E1-4): it makes a retry after a rolled-back TENANT_ADMIN transaction
safe, because a generation is never reused. TENANT_ADMIN stores the returned value as `terminal.credential_generation`.

`POST /k2/v1/device-credentials/revoke`: body `{ "tenant_id", "node_id", "generation" }`, answer `204` with no body
whether or not a row changed. The update is limited to `node_type` values the caller may use; a row of another type is
left alone and the answer is the same. Idempotent. Audit only when a row changed.

Audit (`recordAudit`, `actorType` `system`, `actorId` null because `platform_audit.actor_id` is a uuid and a service
caller has none, the caller id in `reason`; the same convention as the sign-in limit): `device_credential.issued`
(changes: `node_id`, `node_type`, `generation`), `device_credential.superseded` (one entry per row changed by an
issue) and `device_credential.revoked`. No credential, key or proof appears in an audit record, a log line or an error
message. The exchange itself is not audited per call (volume); refusals are logged by code and credential id only.

### D5. The device access token

Signed by `TokenService.issueDeviceToken({ record })` with the active key (`typ` `JWT`, RS256), `iss` the configured
`ISSUER_NAME` (default `cc-suit-admin`), `ver` 1, `nbf` = `iat`, `jti` from `IdGenerator`.

| Claim | Terminal | Branch server |
|---|---|---|
| `sub` | terminal id (uuid) | provisioning id of the branch server (uuid) |
| `aud` | `cc-suite` | `cc-suite` |
| `roles` | `["terminal"]` | `["branch-relay"]` |
| `tenant_id` | tenant uuid | same |
| `store_id` | store uuid | same |
| `node_type` | `terminal` | `branch_server` |
| `scopes` | `[{"type":"store","id":<store>},{"type":"terminal","id":<terminal>}]` | `[{"type":"store","id":<store>}]` |
| `generation` | integer >= 1, the credential generation | same |
| `cnf` | `{"jkt": "<43 chars>"}` | same |

Golden payload (terminal, issued at 2030-01-01T00:00:00Z, 600 s):

```json
{
  "iss": "cc-suit-admin",
  "sub": "5b1f3c2e-8a44-4d7b-b2d1-0000000000b1",
  "aud": "cc-suite",
  "iat": 1893456000,
  "nbf": 1893456000,
  "exp": 1893456600,
  "jti": "5b1f3c2e-8a44-4d7b-b2d1-0000000000d1",
  "ver": 1,
  "roles": ["terminal"],
  "tenant_id": "5b1f3c2e-8a44-4d7b-b2d1-000000000001",
  "store_id": "5b1f3c2e-8a44-4d7b-b2d1-0000000000a1",
  "node_type": "terminal",
  "scopes": [
    { "type": "store", "id": "5b1f3c2e-8a44-4d7b-b2d1-0000000000a1" },
    { "type": "terminal", "id": "5b1f3c2e-8a44-4d7b-b2d1-0000000000b1" }
  ],
  "generation": 3,
  "cnf": { "jkt": "<jkt of the example device key>" }
}
```

(`1893456000` is 2030-01-01T00:00:00Z: 21,915 days times 86,400 s, recomputed.)

Schema change (additive, `ver` stays 1): `access-token-claims.v1.schema.json` gains optional `store_id` (uuid),
`node_type` (enum), `generation` (integer, minimum 1) and `cnf` (closed object with `jkt` matching `^[A-Za-z0-9_-]{43}$`),
and keeps `additionalProperties: false`. New `allOf` rules: with `node_type` present, `aud` is `cc-suite` and
`tenant_id`, `store_id`, `generation`, `cnf`, `scopes` are required; `node_type` `terminal` requires `roles` equal to
`["terminal"]` and `scopes` with exactly one `store` and one `terminal` item; `branch_server` requires `roles` equal to
`["branch-relay"]` and exactly one `store` scope. Without `node_type`, `store_id`, `generation` and `cnf` are forbidden.
Existing user and staff tokens stay valid against the new schema (tested). Equality of `store_id` and the store scope
id, and of `sub` and the terminal scope id, is not expressible in draft-07; the contract test and each consumer's
verifier check it.

### D6. The exchange: `POST /device/v1/tokens`

`databaseRole: 'tenant'`, no bearer token, no service key. Request body (closed, at most 4,096 bytes):

```json
{ "credential": "<tenant_id>.<43 chars>", "proof": "<compact JWS>" }
```

Response `200`, `Cache-Control: no-store`:

```json
{ "access_token": "<jwt>", "token_type": "Bearer", "expires_in": 600 }
```

Order of checks (the order is part of the contract, because it decides what an attacker can learn):

1. Body size and shape. 413 over the limit, 422 `VALIDATION_FAILED` for shape.
2. `parseTenantToken(credential)`; malformed gives 401 `DEVICE_CREDENTIAL_INVALID`.
3. In `withTenant(tenantId)`: find the row by `secret_hash`. None gives 401 `DEVICE_CREDENTIAL_INVALID`.
4. Verify the proof (header, payload, `ath`, `aud`, signature against the stored key). Any failure gives 401
   `DEVICE_CREDENTIAL_INVALID`, the same body and status as step 2 and 3.
5. `iat` within 60 s of the ADMIN clock; otherwise 401 `DEVICE_PROOF_STALE`. The device reads the HTTP `Date` header
   of the answer to correct its clock offset (no new field).
6. Row `revoked`: 401 `DEVICE_CREDENTIAL_REVOKED`. `expires_at` not after now: 401 `DEVICE_CREDENTIAL_EXPIRED`.
7. Tenant status from `tenant`: `suspended` gives 403 `TENANT_SUSPENDED`, anything but `active` gives 403
   `TENANT_NOT_ACTIVE` (same codes as `src/issuer/tenant-auth.ts`).
8. Insert `(credential_id, jti)`; a unique violation gives 401 `DEVICE_CREDENTIAL_INVALID` (replay). Delete rows older
   than 300 s of this credential. Commit.
9. Sign with `TokenService.issueDeviceToken` after the commit. A signing failure is a 500 and leaves the `jti` used;
   the device retries with a new proof.

Principle: distinct reasons (stale, revoked, expired, tenant state) are revealed only after the caller proved it holds
both the secret and the private key. A holder of only the string, or only a captured proof, sees one answer. The
secret has 256 bits, so no uniform-delay padding is needed (unlike the 10-digit PIN of `security-pin.md` M9).

Error body is the existing `{ "error": { "code", "message" } }` of `src/http/router.ts` `errorResponse`.

Exchange sizing example (not a requirement): a device renews at 80 percent of the lifetime, so every 480 s, 7.5 times an
hour. 10,000 nodes make 75,000 exchanges an hour, about 21 a second on average. Each is two reads, one insert, one delete
and one signature. `device_proof_seen` holds about one row per node. Renewal timing is device behaviour (P04), not part
of the contract.

### D7. Lifetime and the revocation bound (R-6)

Let `TTL` be `DEVICE_ACCESS_TOKEN_TTL_SECONDS` (default 600, accepted 300 to 900, and never more than
`ACCESS_TOKEN_TTL_SECONDS` so that the existing key retirement window `TTL + JWKS max-age` = 900 + 300 = 1,200 s
still covers every token a retiring key signed; the config loader refuses a larger value).

- A revoke or a newer issue commits at time `t`. An exchange reads the credential row in a read-committed transaction.
  Any exchange that reads after `t` fails at step 6. Any exchange that read before `t` read at some `t0 <= t`, so its
  token has `exp = t1 + TTL` with `t1` the signing time. `t1` can be later than `t` only by the duration of steps 7 to 9
  (one request, bounded by the Lambda `timeout: 15` of `CC_SUIT_ADMIN/serverless.yml`). **Worst case an access token is accepted until
  `t + TTL + request duration`, stated as at most 600 s plus the request duration (under 15 s) after the revoke
  committed, with the defaults; 900 s plus that with the maximum.** The test (A5) asserts the bound with a fake clock
  and a barrier: exchange read, revoke commit, token signed, token valid until its `exp` and refused at `exp`.
- Consumers verify `exp` without skew and do not cache decisions per token, so they add nothing to the bound.
  JWKS caching is irrelevant to revocation (the credential is not signed by any key in the set).
- TENANT_ADMIN K9 for terminals is stricter: `identityProblem` keeps its check of `generation` against
  `terminal.credential_generation`, so a terminal whose credential was revoked or superseded is refused on K9 at once,
  not after `TTL`. This is retained on purpose (defence in depth, one indexed read already made) and is not a
  requirement on other consumers.
- Key rotation does not touch credentials. A retiring key keeps verifying tokens until `retireKeys` moves it on.
- A suspended tenant gets no new token (step 7). Existing tokens of the tenant run to their `exp`; the other units
  already stop on K1 `tenant-suspended` for their own routes.

### D8. Token confusion

A device token is a K2 token with `aud` `cc-suite` and a `tenant_id`, so a verifier that only checks those would take it
for a user token, and the other way round. The marker is `node_type`:
- ADMIN `TokenService.verify` (user and staff routes, `/tenant/self`) refuses any payload with `node_type`
  (`TOKEN_INVALID`).
- TENANT_ADMIN `KeySetTokenVerifier.verify` (console routes) refuses any payload with `node_type`.
- A device verifier (TENANT_ADMIN K9, MAESTRA feed) requires `node_type`, and requires `roles` to match it (D5).
- MAESTRA refuses a token whose roles contain `terminal` or `branch-relay` but whose `node_type` is absent or
  different. This ends the Phase 1 shape (`store_id` plus role, no `node_type`) that nobody issues. The golden set has
  both cases (D9).

### D9. Contract files in `contracts/k2/` of ADMIN

| File | Content |
|---|---|
| `access-token-claims.v1.schema.json` | Extended as in D5 |
| `jwks.v1.schema.json` | Unchanged |
| `device-pop-proof.v1.schema.json` | Payload and header of D3 (header as a nested closed object) |
| `device-token-request.v1.schema.json`, `device-token-response.v1.schema.json` | D6 |
| `device-lan-proof.v1.schema.json`, `examples/device-lan-proof.json` | D13 (header, payload and decoded example of the LAN proof) |
| `device-credential-issue-request.v1.schema.json`, `device-credential-issue-response.v1.schema.json`, `device-credential-revoke-request.v1.schema.json` | D4 |
| `examples/jwks.json` | Replaced by a valid set: two RSA 2048 public keys, `kid` `k2` active and `k1` retiring. The present example has `n` values that no private key backs (so nothing can verify against it) and its `k2` modulus is 252 bytes, 2,016 bits, below the 2,048-bit minimum that TENANT_ADMIN enforces in `acceptable()` |
| `examples/device-golden-tokens.json` | 12 entries (below) |
| `examples/device-public-key.json` | The example device public JWK |
| `examples/device-credential-issue-request.json`, `device-credential-issue-response.json`, `device-credential-revoke-request.json` | D4 |
| `examples/device-token-request.json`, `device-token-response.json`, `device-pop-proof.json` (decoded header and payload) | D6, D3 |
| `examples/device-token-error-invalid.json`, `-revoked.json`, `-expired.json`, `-stale.json`, `-tenant-suspended.json` | D6 codes |
| `MANIFEST.json` | `provider`, `providerPath`, `providerCommit`, `algorithm: sha256`, `files{path: sha256}`. Same shape as `CC_SUIT_MAESTRA/contracts/consumed/k3/provider/MANIFEST.json` |
| `scripts/generate-k2-golden.ts` (npm script `contracts:k2:golden`) | Writes every file above from fresh keys |

Golden tokens: `device-golden-tokens.json` is `{ "issuer": "cc-suit-admin", "tokens": [ { "name", "token", "verifyAt",
"deviceVerifier": "accept" or a reason, "userVerifier": "reject" } ] }`. `verifyAt` is epoch seconds. Entries:

| # | name | `verifyAt` | deviceVerifier |
|---|---|---|---|
| 1 | `terminal-valid` (signed by `k2`) | 1893456300 | accept |
| 2 | `branch-server-valid` (signed by retiring `k1`) | 1893456300 | accept |
| 3 | `expired` (terminal, exp 1893456600) | 1893456600 | reject, expired |
| 4 | `not-yet-valid` (nbf 1893456200) | 1893456000 | reject |
| 5 | `bad-signature` (payload changed after signing) | 1893456300 | reject |
| 6 | `unknown-kid` | 1893456300 | reject |
| 7 | `wrong-audience` (`aud` `platform-admin` with device claims) | 1893456300 | reject |
| 8 | `wrong-issuer` | 1893456300 | reject |
| 9 | `role-node-mismatch` (role `terminal`, `node_type` `branch_server`, validly signed) | 1893456300 | reject |
| 10 | `missing-node-type` (the Phase 1 shape: role `terminal`, `store_id`, no `node_type`, validly signed) | 1893456300 | reject |
| 11 | `alg-none` (unsigned) | 1893456300 | reject |
| 12 | `wrong-typ` (header `typ` `support-grant+jwt`) | 1893456300 | reject |

The tokens `1` to `12` all fail a user verifier (`userVerifier: reject`): entries 1 and 2 because of `node_type`
(token confusion), the others for the reasons above. `verifyAt` of entry 4 is 100 s before `nbf`, beyond the 60 s skew.
The `cnf.jkt` of entries 1 and 2 equals the jkt of `examples/device-public-key.json`; the issue response and the
exchange response examples carry the same value, and a test asserts the four are equal.

Provenance and secrets: the generator creates the RSA and EC keys in memory, signs, writes public material and tokens,
and drops the private keys. No private key, no `.pem`, no `d` member is committed (`scripts/check-secrets.sh` stays green,
and a contract test greps the folder for `"d"`, `PRIVATE KEY` and `BEGIN`). Fixtures are static: no test regenerates
them, so a regeneration is a deliberate commit that changes `MANIFEST.json` and fails every consumer drift test until
the copies are refreshed. The example credential string is a readable placeholder of 36 + 1 + 43 characters, for
instance a fixed marker repeated, never a value that was ever valid.

Consumer copies (TENANT_ADMIN and MAESTRA now; POS and MFL later, by the orchestrator, never by hand and never
patched, parallel-plan rules 2 and 5): `contracts/consumed/k2/` with the files above except the generator, plus a
`MANIFEST.json` that records the ADMIN commit. Each consumer has a test `provider-k2-fixtures.test.ts` that checks
file hashes against the manifest with no sibling clone, validates every example against the schemas, and, when
`CC_SUIT_ADMIN_CONTRACTS` points at the sibling `contracts/k2/`, compares byte by byte (skips with a message when absent,
fails when `CONTRACTS_REQUIRED=1`), the pattern of `CC_SUIT_MAESTRA/contracts/consumed/README.md`.
Release: the orchestrator tags ADMIN `k2-device-v1.0.0` when group A1 is merged on the integration branch.

### D10. TENANT_ADMIN consumer changes

- Port (`src/ports/terminal-ports.ts`): `IssueCredentialRequest` loses `generation`; `IssuedCredential` gains
  `generation: number`; `RevokeCredentialRequest` keeps `{ tenantId, terminalId, generation }`. `exchange.ts` stores
  `issued.generation` (it calls `onIssued(generation)` today with the number it computed, lines 324 to 342 and 363 to 368)
  and revokes with it on every failure path (lines 350 to 356 and the outer catch, lines 281 to 296).
- New adapter `src/adapters/admin-device-credential-issuer.ts` implementing the port over `bounded-http`: `POST
  {ADMIN_ISSUER_URL}/k2/v1/device-credentials` and `.../revoke` with `x-service-key` from `ADMIN_DEVICE_ISSUE_KEY`.
  Mapping: 201 to `IssuedCredential` (`expiresAt` from `expires_at`); 422 `DEVICE_KEY_REJECTED` to
  `DeviceKeyRejectedError`; any other status, timeout or malformed body to a plain error, which `callIssuer` turns into
  503 `ISSUER_UNAVAILABLE`. The adapter never logs the request or the response body. The device key string is parsed
  as JSON and checked to be an object before the call; a non-JSON string is `DeviceKeyRejectedError` without a call.
- Verifier: `DeviceCredentialVerifier.verify` becomes `Promise<CredentialVerification>` in `src/fleet-contract/ports.ts`.
  A new method `verifyDeviceToken(token)` on `KeySetTokenVerifier` reuses the key set, the 2,048-bit modulus check and
  the refetch limits, requires D5/D8 claims and returns `{ tenantId, storeId, nodeId (sub), nodeType, generation,
  cnf (jkt) }`; an adapter `K2DeviceCredentialVerifier` wraps it for the port. `CredentialVerification` reasons stay
  `invalid` and `expired` (`revoked` is never produced). `wire.ts` awaits it in `processHeartbeat`, `processBatch` (relay
  and each entry) and `handleHeartbeatFrame`. `ingest.ts` keeps `identityProblem` and its generation check.
- Batch entries (K9 `heartbeats:batch`, unchanged): each entry's `credential` is now the terminal's access token. A
  token past its `exp` fails that entry with `UNAUTHENTICATED`. A heartbeat is state and the latest one wins, so a stale
  queued heartbeat that is refused loses nothing; the relay (P16, P17) must not hold a heartbeat longer than the token
  lifetime and should drop it instead of retrying (recorded for those changes, OQ-E1-5).
- Socket path: `handleHeartbeatFrame` verifies the token on every frame, so a connection that outlives the token starts
  getting `UNAUTHENTICATED` rejections and the node reconnects with a new token.
- Removed: `DevCredentialIssuer`, `DevDeviceCredentialSigner`, `DevDeviceCredentialVerifier`, `keyThumbprintOf`,
  `DEVICE_CREDENTIAL_DEV_KEY` (config, `serverless.yml`, params, `.env.example`, `docs/dev-environment.md`).
  Local stage (`ADAPTERS=local`) composes a test-support stand-in `LocalK2DeviceAuthority`
  (`test-support/k2/local-device-authority.ts`) that implements the issuer port and publishes a key set (it writes
  the `KEYSET_FILE` the verifier already supports) and signs tokens with the claims of D5 and the golden `iss` and `kid`
  rules. Playwright e2e that used the dev key (`web/playwright.config.ts`, `web/e2e/fleet.spec.ts`,
  `web/e2e/zz-resilience.spec.ts`, `test-support/k9-http/http-driver.ts`) switch to that stand-in with the smallest
  edit; P21 replaces the simulator later (OQ-E1-8).
- New config: `ADMIN_ISSUER_URL` (https, or loopback http only when `ADAPTERS=local`, same rule as `isTransportAllowed` in `src/config/index.ts`),
  `ADMIN_DEVICE_ISSUE_KEY`. The existing `TOKEN_ISSUER` and key set settings are reused.

**Differences found while building (2026-12-17), decided before the code:**

- Layout and branch. The unit now keeps its backend in `backend/` and the deployed line is `feature/tenantadmin-stitch-layout`
  (`origin/qa`), so every path above is under `backend/` and the work is on the branch `feature/tenantadmin-device-credential-k2`
  (worktree `.factory-worktrees/e1-k2-device`), not on `factory/027-0C`, which does not exist.
- The shared K9 port stays synchronous. `src/fleet-contract/ports.ts` and `test-support/k9/` are shared byte for byte with
  the consumer copy of POS (the drift check), so the asynchronous verifier is a port of this unit, `AsyncDeviceCredentialVerifier`
  in `src/fleet/fleet-types.ts`. A synchronous verifier is wrapped where the shared test support is used.
- The local stand-in is `src/dev/dev-device-authority.ts`, not `test-support/k2/`: `compose.ts` imports it and the Lambda
  package must not carry test support. It signs with the existing development key (`ensureDevKeys`, `DEV_KEY_FOLDER`) and the
  local verifier reads its public half. With `ADMIN_ISSUER_URL` set the local stage uses the HTTP adapter instead.
- Customer stacks read `ADMIN_ISSUER_URL` and `ADMIN_DEVICE_ISSUE_KEY` from SSM, `/ccsuite/<env>/platform/tenantadmin/admin-issuer-url`
  and `.../device-issue-key`, as the other platform values (`TENANT_ADMIN_ENVIRONMENT_SPEC`), and both are required. **The two
  parameters must exist before the new release starts**, or the API fails to start for every request.
- The consumed K2 files are in `backend/contracts/consumed/k2/` (as the tasks say), with the test
  `tests/contracts/provider-k2-fixtures.test.ts`.
- The ADMIN group A was built on `factory/027c-wave0-platform-identity` and has to be ported to the deployed line (`origin/qa`: backend in
  `backend/`, Sequelize models in `layers/database`) before ADMIN can be released: tasks A12.
- Found on the first real enrolment from the terminal (2026-12-18): the 201 answer of `POST /device/v1/enrolments` must also carry
  `credential_id`, `generation` and `expires_at` (S-1 amendment A-11 of the terminal enrolment; the terminal validates eight fields and
  refuses a five-field answer as `ENROLMENT_DEFECT`). `IssuedCredential` gains `credentialId`, the exchange outcome carries it and the
  generation, and `expires_at` equals `device_credential_expires_at`. Built and released in `73636b4`.
- `ClosedDeviceCredentialIssuer` and `ClosedDeviceCredentialVerifier` (the 501 adapters of the AWS set) are deleted: the AWS
  set now issues through ADMIN and verifies K2 tokens.

### D11. MAESTRA consumer changes

`src/auth/token-verifier.ts` (`TokenVerifier.verify`): keep every existing check; add: `node_type`, when present, must be
`terminal` or `branch_server`; roles containing `terminal` need `node_type` `terminal` and roles containing
`branch-relay` need `node_type` `branch_server` (a missing or different `node_type` gives `TokenError`); a token with
`node_type` must have a valid `store_id` (the optional parse at lines 109 to 114 becomes required for those tokens);
`generation` and `cnf` are neither required nor read. `TenantPrincipal` does not change. `permissions.ts` and
`src/http/feed/routes.ts` do not change: a feed route still needs `feed.pull` and a store token whose store equals the
path store. Test-side: `test-support/k2/test-issuer.ts` gains `node_type`, `generation`, `cnf`, `scopes` in `TestClaims`
and the helpers that build terminal and branch tokens now set them; `src/http/feed/snapshot.db.test.ts` and
`test-support/feed-api.ts`, the only two files that sign terminal roles, are updated. A contract test feeds the 12 golden
tokens through the real `TokenVerifier` with the golden JWKS served through `JwksKeySet` and a fixed clock.

### D12. Owned paths and additions

Parallel-plan section 6 row E1 names: ADMIN `contracts/k2/**`, `src/issuer/device-credentials.ts` (new),
`src/handlers/**` and `serverless.yml` for new routes, `db/changelog/**`; TENANT_ADMIN `src/adapters/dev-credential-issuer.ts`,
`dev-device-credential.ts`, `src/fleet/ingest.ts`, `src/terminals/enrolment/exchange.ts` and tests; MAESTRA
`src/auth/token-verifier.ts` and tests. The design above also needs the paths below. **They are requested as additions to
that row** (reported to the orchestrator; no other change owns them in wave 0):

| Repo | Additional paths |
|---|---|
| ADMIN | `src/issuer/device-*.ts` (routes, authenticator, proof verifier, tests), `src/tokens/token-service.ts` and test, `src/config/index.ts` and `load-config.test.ts`, `src/app/routes.ts`, `src/app/deps.ts`, `src/app/compose.ts`, `tests/isolation/admin-registry.ts`, `tests/db/roles.db.test.ts`, `tests/contracts/k2-contract.test.ts` and new `tests/contracts/k2-device-*.test.ts`, `serverless/params.*.yml`, `scripts/generate-k2-golden.ts`, `docs/contracts.md`, `docs/api.md`, `CLAUDE.md` |
| TENANT_ADMIN | `src/ports/terminal-ports.ts`, `src/adapters/admin-device-credential-issuer.ts` (new), `src/auth/verify-tenant-token.ts` and test, `src/fleet-contract/ports.ts`, `src/fleet/wire.ts`, `src/fleet/fleet-types.ts`, `src/app/compose.ts`, `src/config/index.ts`, `test-support/k9/credentials.ts`, `test-support/k9-http/http-driver.ts`, `test-support/k2/**` (new), `contracts/consumed/k2/**` (new), `serverless.yml`, `serverless/params.*.yml`, `.env.example`, `web/playwright.config.ts`, `web/e2e/fleet.spec.ts`, `web/e2e/zz-resilience.spec.ts` (smallest edit only), `docs/security-pin.md`, `docs/contracts.md`, `docs/dev-environment.md`, `CLAUDE.md` |
| MAESTRA | `test-support/k2/test-issuer.ts`, `src/http/feed/snapshot.db.test.ts`, `test-support/feed-api.ts`, `contracts/consumed/k2/**` (new), `contracts/consumed/README.md`, `tests/contracts/provider-k2-fixtures.test.ts` (new), `docs/dev-environment.md` |

None of these is a byte-identical shared file (`scripts/check-shared-drift.sh` lists `jest.config.base.cjs`,
`eslint.config.mjs`, `tsconfig.base.json`, `scripts/check-*`, `.githooks`, the tenant-isolation harness). The task
`X0.3` runs the drift check in each repo.

### D13. LAN authentication of terminals (S-1 review decision)

Decision (resolves the conflict between `architecture.md` D-4 item 4 "store-local device certificate (mTLS)" and E7b
"device registration pins the device key and issues no certificate"): **there is no LAN certificate and no store CA.**
One model serves the branch server (`services/branch-server`, E3, P15) and the local MFL instance (E7b
`services/local-instance`), and it is the same model as the cloud: token plus device key.

1. **Transport**: TLS with a server certificate only. The terminal pins the server certificate by the SHA-256 of its
   SubjectPublicKeyInfo (`pin-sha256`, base64url, 43 characters) and refuses any other. The pin is taken at enrolment
   time (the operator scans or types it together with the enrolment PIN; the branch server and the local instance show
   it in their setup output). The server certificate is made by the store installer, never committed, and its
   rotation is a re-pin (P04 and P15 own the screens). The terminal presents no client certificate.
2. **Request authentication** (every LAN call except health routes): `Authorization: Bearer <K2 device access token>`
   plus `X-Device-Proof: <compact JWS>`. The proof header is exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}`; the
   payload is exactly `{"aud":"cc-suit-device-lan","iat":<int>,"jti":"<uuid>","ath":"<base64url SHA-256 of the access
   token string>","htm":"<METHOD>","htu":"<path and query>","bh":"<base64url SHA-256 of the body bytes>"}` (empty body
   hashes the empty string); signature IEEE P1363. A different `typ` and `aud` from D3 keep an exchange proof from
   being replayed on the LAN and the reverse.
3. **Verifier rules** (each LAN server, from the cached JWKS, no call to ADMIN): the token passes the device rules of D5
   (`aud` `cc-suite`, signature, `iss`, `node_type`, role and node type agree, `tenant_id` and `store_id` equal the
   server's store) with `exp` accepted up to `LAN_TOKEN_GRACE_SECONDS` late (default 86,400, range 0 to 604,800), because
   a store that lost its cloud link cannot renew; the proof key's RFC 7638 thumbprint equals `cnf.jkt`; `iat` within
   60 s of the server clock; `jti` unused in the last 300 s (in-memory set); `ath`, `htm`, `htu`, `bh` match the request.
   Any failure is `401` with one uniform body. The caller is `CallerContext { tenantId, storeId, nodeType, nodeId = sub }`.
4. **Revocation on the LAN**: the local MFL instance additionally requires an `active` device registration whose
   `keyThumbprint` equals the proof key (E7b `registerDevice`); revoking the registration is immediate on the LAN. The
   branch server's own revocation list is P15's (open question OQ-E1-11).
5. **No new key**: the LAN key is the device key of D3, the same one the credential is bound to.

Fixtures: `device-lan-proof.v1.schema.json` and `examples/device-lan-proof.json` (decoded header and payload, plus the
compact proof for the golden terminal token, key and a fixed request), released in `k2-device-v1.0.0`, so P04, P15 and
M06 can build both sides before the issuer exists.

## Relation to other changes

- `pos-admin-tenant-lifecycle` (ADMIN, merged): its K2 text "1.0 issues the tenant scope only" and the closed claims
  schema are extended; `docs/contracts.md` is updated. Its user and staff token behaviour is unchanged (D8 adds one
  refusal).
- `pos-tenant-admin-terminal-registry` (TENANT_ADMIN, merged): D12 and OQ-T2 ("the real issuer is a K2 extension"):
  answered here. The enrolment route, PIN rules M1 to M10 and the registry are unchanged. The generation is now assigned
  by the issuer (D4).
- `pos-fleet-status-contract` (K9): OQ-K2 (claims of a branch server) is answered: `sub` is the provisioning id and the
  claims are D5. K9 message shapes are unchanged.
- `pos-master-terminal-feed` (MAESTRA): OQ-F6 (store token) is answered by D5 and D11. The feed routes are unchanged.
- `pos-phase1-closeout` (E0) before this change, `pos-phase1-security-hardening` (E2) after: both touch the same verifier
  files, so E2 is built on this change's result (parallel-plan section 5, lane 0C order).
- E4 (`pos-terminal-store-contract`) defines the POS ports for key pair, credential store and token store. They must
  accept the formats of D1 to D6 and nothing else of K2.

## Risks / Trade-offs

| # | Risk | Mitigation or decision |
|---|---|---|
| R-E1-1 | The issuer enters the path of every cloud call of a device (R-6 side effect). The ADMIN `CLAUDE.md` says terminals never call it. | Sales keep working offline on the LAN. Cloud calls need a token no older than `TTL`, so an ADMIN outage shorter than `TTL` is invisible and a longer one stops cloud sync and K9 only. Consumers keep their cached JWKS. `CLAUDE.md` is rewritten to say terminals call only `POST /device/v1/tokens` and `GET /.well-known/jwks.json`. |
| R-E1-2 | A leaked service key mints credentials for any store of any active tenant: ADMIN holds no store registry and cannot check `store_id` and `node_id`. | One key per caller, node type limited per caller, audit of every issue and supersede, keys at least 32 characters from the secret store. Cross-checking the registry (a K3 pull from ADMIN) is not built (OQ-E1-6). |
| R-E1-3 | Device clock more than 60 s off makes every exchange fail with `DEVICE_PROOF_STALE`. | The answer is distinct, the HTTP `Date` header gives the correction, and P04 must apply it. A terminal with no usable clock cannot reach the cloud (it still sells offline). |
| R-E1-4 | A thief who has the credential string and the device key can mint tokens until revoked. | The key is non-extractable where the platform allows. Revocation by PIN reissue or retire (existing TENANT_ADMIN flows) calls the revoke route. The bound is D7. |
| R-E1-5 | The Phase 1 shape (role `terminal`, `store_id`, no `node_type`) stops working in MAESTRA. | Nobody issues it. Two test files and the test issuer are updated (D11). The e2e of MAESTRA with the fake issuer keeps working because the fake issuer is updated in the same group. |
| R-E1-6 | Removing the dev credential breaks local Playwright runs of TENANT_ADMIN. | The stand-in of D10 and the smallest edit of three e2e files; verified by task T9. |
| R-E1-7 | A credential issued by ADMIN for a TENANT_ADMIN transaction that then rolls back stays active until revoked. | Same as today: best-effort revoke on every failure path (`exchange.ts`), and the next issue for the node supersedes it (D4), so at most one active credential per node exists and the orphan dies at the next enrolment. |

## Open questions (defaults used)

| # | Question | Default taken |
|---|---|---|
| OQ-E1-1 | Device credential lifetime and renewal | 365 days (`DEVICE_CREDENTIAL_TTL_SECONDS`). No renewal route: after expiry the device is re-enrolled with a new PIN (reissue). The dev credential was 30 days |
| OQ-E1-2 | Device access token lifetime | 600 s (architecture says 10 to 15 minutes), configurable 300 to 900 |
| OQ-E1-3 | Device key algorithm | ES256 / P-256 only. If a target runtime lacks WebCrypto ECDSA, the schema `alg` enum and D3 are extended by a spec update before P04, not by a workaround |
| OQ-E1-4 | Who assigns `generation` | ADMIN (max + 1). TENANT_ADMIN stores what it is given |
| OQ-E1-5 | Terminal heartbeats queued longer than the token lifetime in a batch | Refused per entry (`UNAUTHENTICATED`); the relay drops stale heartbeats. K9 shapes stay unchanged |
| OQ-E1-6 | Should ADMIN verify `store_id` and `node_id` against the TENANT_ADMIN registry (K3 pull) | No. Trust the authenticated service caller, per-caller keys and node-type limits |
| OQ-E1-7 | Caller id and secret store entry of MFL `fiscal-config` for branch-server credentials | Caller id `mfl-fiscal-config`, env `K2_ISSUE_KEY_MFL`; the caller itself is built by M-series (provisioning, M11 and M12) |
| OQ-E1-8 | Who adapts `web/e2e/**` of TENANT_ADMIN | E1 makes the smallest edit so the suite stays green; P21 owns the later replacement by real nodes |
| OQ-E1-9 | Sender-constrained access tokens (consumers checking `cnf`) | Cloud consumers: not in Phase 2. LAN servers: yes, `cnf.jkt` must equal the key of the `X-Device-Proof` (D13). No LAN certificate |
| OQ-E1-11 | LAN grace after token expiry and the branch server revocation list | `LAN_TOKEN_GRACE_SECONDS` 86,400 (UNCONFIRMED against the store offline duration target); the local MFL instance revokes through its registration, the branch server list is built by P15 |
| OQ-E1-12 | How the terminal receives the server certificate pin | Entered with the enrolment PIN at the terminal (scan or type); P04 and P15 own the screens |
| OQ-E1-10 | Throttling of `POST /device/v1/tokens` at the API gateway | Infrastructure, outside this change. The endpoint does at most two reads before the proof check and no write for an unknown credential |
| OQ-E1-13 | A K9 batch of 100 entries with K2 tokens | A token is about 1.1 KB, so 100 entries exceed the 100 KiB of the shared K9 batch limit and are refused with 413. About 50 entries fit. The shared K9 limit is not changed here; the relay (P16, P17) sends at most 50 entries per batch, or the K9 limit is raised by a K9 change |
