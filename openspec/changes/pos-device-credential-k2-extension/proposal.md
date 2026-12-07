# Device Credential and Device Access Token (K2 extension)

Change E1 of job 027 (`factory/jobs/027-phase2-pos-and-signing/architecture.md`, decision D-4, OQ-21, risk R-6).
Roadmap increment 2.1 (terminal enrolment and identity). Wave 0, lane 0C. Size L. Depends on E0
(`pos-phase1-closeout`, green `verify` in the three repos). Blocks E2 (`pos-phase1-security-hardening`, same verifiers),
wave 6 integration, and is the frozen input of P04, P16 and M03 (they use the fixtures this change publishes).

## Why

Three different device credential shapes exist on `main` today, and none of them can be used by the POS or by the
Signing Module (MFL):

| Where | Shape today | Source |
|---|---|---|
| `CC_SUIT_MAESTRA` | A K2 tenant token with a `store_id` claim and role `terminal` or `branch-relay`. Nobody issues it: the issuer never writes `store_id`, and the claims schema (`CC_SUIT_ADMIN/contracts/k2/access-token-claims.v1.schema.json`) is closed (`additionalProperties: false`) and does not list it | `src/auth/token-verifier.ts` (reads `store_id`, lines 109 to 114), `src/auth/permissions.ts` (`feed.pull` granted to `terminal`, `branch-relay`), `src/http/feed/routes.ts` (store of the token must equal the path store) |
| `CC_SUIT_TENANT_ADMIN` | An HMAC-SHA-256 development credential `<base64url payload>.<signature>` with `tenantId`, `storeId`, `nodeId`, `nodeType`, `generation`, `cnf` (a SHA-256 of the key text) and `expiresAtMs`, valid 30 days, verified with a shared secret | `src/adapters/dev-device-credential.ts`, `src/adapters/dev-credential-issuer.ts`, `src/fleet/ingest.ts` (`identityProblem`, lines 63 to 85), `src/terminals/enrolment/exchange.ts` (issuer call, lines 324 to 358), `docs/security-pin.md` (residual risk: "Proof of possession of the key on the K9 channel is Phase 2") |
| `CC_SUIT_ADMIN` | Nothing. `TokenService` (`src/tokens/token-service.ts`) issues staff and tenant-user tokens only; `docs/contracts.md` says "1.0 issues the tenant scope only"; `CLAUDE.md` says terminals never call this unit | `src/tokens/token-service.ts`, `src/issuer/key-service.ts`, `src/issuer/jwks-handler.ts` |

The HMAC credential cannot be verified by a service that does not hold the shared key (POS cloud services, MFL cloud
instance, the master), it has no proof of possession, and a reissue only works because TENANT_ADMIN compares
`generation` against its own registry. This change replaces the three with one model (decision D-4):

1. After PIN enrolment, ADMIN issues a **long-lived device credential** bound to the device public key.
2. The device exchanges it, with a proof of possession, for a **short-lived device access token** (K2, RS256).
3. Every cloud consumer verifies the access token against the K2 JWKS. Only ADMIN ever sees the long-lived credential.
4. Revocation (reissue, retire, new generation) stops new access tokens at once. An access token already issued
   lives at most its lifetime. **That lifetime is the stated revocation bound: 600 seconds by default, 900 at most.**

## What Changes

**CC_SUIT_ADMIN** (agent `cc-admin-agent`)
- Contract files in `contracts/k2/`: the claims schema extended (device claims, closed, conditional rules), six new
  schemas, golden tokens (valid and invalid), a real JWKS example, request and response examples, `MANIFEST.json`
  and a generator script. Consumers copy them as fixtures.
- A `device_credential` table (tenant-scoped, forced RLS) and a `device_proof_seen` table (replay guard).
- `src/issuer/device-credentials.ts` and routes: `POST /k2/v1/device-credentials` (issue, service caller),
  `POST /k2/v1/device-credentials/revoke` (service caller), `POST /device/v1/tokens` (device exchange, no other
  authentication than the credential and its proof).
- `TokenService.issueDeviceToken` and a refusal of device tokens on tenant-user and staff routes (token confusion).
- `serverless.yml` events and parity with the router table, configuration, docs, `CLAUDE.md` boundary statement.

**CC_SUIT_TENANT_ADMIN** (agent `cc-tenant-admin-agent`)
- A real `DeviceCredentialIssuer` adapter that calls the two ADMIN service routes (port unchanged except that ADMIN
  assigns the generation and returns it).
- A K2 `DeviceCredentialVerifier` for K9 ingestion (`src/fleet/ingest.ts`, `wire.ts`) that accepts device access
  tokens only; the port becomes asynchronous because JWKS may need a fetch.
- The tenant-user verifier refuses device tokens. The HMAC dev signer, verifier and issuer are deleted; local runs use
  a test-support K2 stand-in that signs the same claims.
- Consumer copy of the K2 fixtures with a manifest and drift test; `docs/security-pin.md`, `docs/contracts.md`.

**CC_SUIT_MAESTRA** (agent `cc-maestra-agent`)
- `src/auth/token-verifier.ts` accepts the device claims, requires `node_type` to agree with the role, ignores `cnf`
  and `generation`, and keeps the store check of the feed. A contract test runs the golden tokens through the real
  verifier and the real JWKS cache.
- Consumer copy of the K2 fixtures and manifest; the test issuer produces the new shape.

## Capabilities

### New Capabilities

- `device-credential-issuance`: the credential record, the issue and revoke routes for service callers, generation
  rules, per-caller node-type limits, audit, tables and isolation tests.
- `device-access-token-exchange`: `POST /device/v1/tokens`, proof of possession, claims of the device access token,
  lifetimes, error codes, the revocation bound, key rotation, token confusion.
- `k2-device-contract-fixtures`: schema changes, golden tokens and JWKS example, request and response examples,
  manifest, consumer copies, drift and provenance rules, how POS and MFL copy them later.
- `device-token-consumers`: TENANT_ADMIN issuer adapter, K9 ingestion verifier, enrolment flow, removal of the dev
  credential; MAESTRA verifier behaviour.

### Modified Capabilities

None as main specs (no spec of the earlier changes is archived). Behaviour changed relative to earlier, unarchived
changes is listed in `design.md` "Relation to other changes": `pos-admin-tenant-lifecycle` (K2 "tenant scope only"),
`pos-tenant-admin-terminal-registry` (D12, `DeviceCredentialIssuer` port, OQ-T2), `pos-fleet-status-contract` (OQ-K2,
`DeviceCredentialVerifier`), `pos-master-terminal-feed` (OQ-F6).

## Impact

- **Target repos and agents**: `../CC_SUIT_ADMIN` (`cc-admin-agent`), `../CC_SUIT_TENANT_ADMIN`
  (`cc-tenant-admin-agent`), `../CC_SUIT_MAESTRA` (`cc-maestra-agent`). Feature branch (factory branch
  `factory/027-0C` per `parallel-plan.md` section 1): one per repo, never a second one.
- **Order**: A (ADMIN) with group A1 first (the contract files); T and M start their code groups after A1 is committed on the
  integration branch of ADMIN (the fixtures exist). T and M may write tests against the examples of `design.md`
  before that. Groups A, T and M share no file and can run on three builders.
- **Frozen inputs**: none from other S-1 changes. E1 is itself a frozen contract. E4 (`pos-terminal-store-contract`,
  device ports of POS) and E7 (`pos-mfl-fiscal-port`) are written in parallel; neither changes the K2 files. If E4
  needs a field that is not in `design.md` D3 to D6, it files an update against this change (parallel-plan rule 5).
- **Owned paths** (parallel-plan section 6 row E1, plus the additions listed in `design.md` "Owned paths" that the
  row does not name and that the orchestrator must add to the table):
  ADMIN `contracts/k2/**`, `src/issuer/device-credentials.ts` and `src/issuer/device-*.ts`, `src/handlers/**`,
  `serverless.yml`, `db/changelog/**` (`0019`, `0020`); TENANT_ADMIN `src/adapters/dev-credential-issuer.ts`,
  `src/adapters/dev-device-credential.ts`, `src/fleet/ingest.ts`, `src/terminals/enrolment/exchange.ts` and tests;
  MAESTRA `src/auth/token-verifier.ts` and tests.
- **Data**: ADMIN only: two Liquibase changesets (`0019-device-credential.sql`, `0020-device-proof-seen.sql`),
  both tenant tables with forced RLS. TENANT_ADMIN and MAESTRA: none.
- **Contracts**: K2 changes (additive, `ver` stays 1). K1, K3, K4, K9 unchanged. The K9 heartbeat shape and the K4
  feed are unchanged; their authentication changes from a development credential to a K2 access token.
- **LAN authentication model (S-1 review decision, D13)**: no LAN device certificate and no branch-server CA. A terminal
  authenticates to the branch server and to the local MFL instance with its K2 device access token plus a device-key
  proof (`X-Device-Proof`), over TLS that is server-only with the server certificate pinned at enrolment. This replaces
  the certificate wording of `architecture.md` D-4 item 4 and of doc 3 section 8.1 for Phase 2.
- **Not in this change**: the LAN verifier code (built by P15 and M06 against D13 and the fixtures), MFL
  `fiscal-config` as an issue caller (M-series, only the allowed caller and node type exist here), credential
  renewal without a new PIN, hardware-backed key attestation, ADMIN web console screens for credentials, AWS
  adapters (KMS, SSM) behind the existing `KeyStore` port, the Phase 1 security review items M-1 to M-6 (E2).
- **Revocation bound (R-6)**: after a revoke is committed, no new access token is issued for that credential, and an
  access token that exists stops being accepted by every consumer at its `exp`, at most `DEVICE_ACCESS_TOKEN_TTL_SECONDS`
  (default 600, maximum 900) after the revoke committed. TENANT_ADMIN K9 ingestion is stricter for terminals
  (keeps its generation check, so a revoked terminal is refused at once there).
