# Design — Platform Administration Minimum (Increment 1.0)

## Context

Sources: Doc 3 sections 3 (three-unit contract, K1 to K8, identity I-2), 4.4 (gaps and defences),
8.1 to 8.3 (authentication, authorization, audit), 9.6 (admin unit deployment); roadmap 5.1
increment 1.0; `answers.md` (OQ-1, OQ-13, AWS, local Docker and Liquibase); Doc 1 section 4 (roles,
isolation requirements I4 and I7).

Roadmap tests to write first for 1.0, and where each is specified:

| # | Roadmap test | Capability and scenario |
|---|---|---|
| 1 | A tenant created by one staff member stays pending until a second approver activates it | `tenant-lifecycle` "Creator cannot approve", "Second approver activates" |
| 2 | Activation emits one tenant-activated event with the country profile version | `platform-events-k1` "One event per activation" |
| 3 | Replaying the event creates no second partition (idempotent on event id) | `platform-events-k1` "Republishing keeps the event id", "Consumer replay kit" (the consumer side is tested in the master, increment 1.1) |
| 4 | A suspended tenant's token is rejected at the issuer | `issuer-and-first-administrator` "Suspended tenant cannot refresh" and "cannot sign in" |
| 5 | Two tenants cannot read each other's records in the admin API | `platform-access-control` "Tenant A cannot read tenant B" and the harness registration task |
| 6 | A user without the sales role cannot create a tenant | `platform-access-control` "Only sales creates tenants" |

## Goals / Non-Goals

**Goals**: the six tests above pass on a local PostgreSQL; K1, K2 and K6 have versioned schemas that
consumers can test against; every state change is audited atomically.

**Non-Goals**: billing, metering, plans with prices (OQ Q10 is open); the admin web application;
multi-factor authentication; AWS deployment and the managed identity service; the content of country
profiles (currency, rounding, tax categories; it comes from the loaded profile file); the store registry (owned by `CC_SUIT_TENANT_ADMIN`, decision D-R1) and the terminal registry; legal entity.

## Decisions

### D1. The unit is a library of handlers over ports, with a local dev server

Handlers are plain functions `(request) => response` over ports (`Clock`, `IdGenerator`,
`InvitationSender`, `EventPublisher`, `KeyStore`, `ServiceCallerAuthenticator`). A small
`node:http` dev server (`npm run dev`) maps routes to handlers so that the mandatory curl tests can
run locally. Serverless packaging is the change `pos-serverless-v3-alignment` and AWS adapters are a later change (OQ-A6); the admin console is `pos-admin-console-web`. Error body
`{ "error": { "code": "...", "message": "..." } }`; a correlation id travels in `X-Correlation-Id`
and into the audit record.

### D2. Data model (all created by Liquibase, one changeset per table)

| Table | Scope | Notes |
|---|---|---|
| `platform_user`, `platform_user_role` | platform (allowlisted, no tenant column) | Vendor staff. Roles: `sales`, `support`, `security`, `vendor_auditor`. Password hash, status. |
| `country_profile` | platform (reference data) | `country_code`, `version`, `status` (`draft`, `published`, `retired`), `content_hash` (nullable). Seed: CL version 1 published. |
| `entitlement_definition`, `plan`, `plan_entitlement` | platform (reference data) | Valid keys with value type; plan templates. |
| `tenant` | tenant key is `id` | `alias` (unique, case-insensitive), `display_name`, `status`, `country_code`, `country_profile_version` (null until activation), `plan_code`, `entitlements_version`, `event_seq`, `first_admin_email`, timestamps, `created_by`. |
| `tenant_entitlement` | tenant | `(tenant_id, key)`, `value_int`, `value_bool`. |
| `change_request` | tenant column, platform use only | `action` (`activate`, `suspend`, `reinstate`), `status` (`open`, `approved`, `rejected`), requester, decider, reasons. One open request per tenant and action. |
| `invitation` | tenant | `token_hash`, `email`, `role`, `expires_at`, `status`. Raw token never stored. |
| `identity_user` | tenant | Tenant users. `email`, `password_hash`, `status`, `roles`. Unique `(tenant_id, lower(email))`. |
| `refresh_token` | tenant | `token_hash`, `user_id`, `expires_at`, `revoked_at`. |
| `signing_key` | platform | `kid`, `algorithm`, `public_jwk`, `private_key_ref` (a reference, never key material), `status` (`active`, `retiring`, `retired`), dates. |
| `platform_audit` | tenant column nullable, platform use only | Append-only (D8). |
| `outbox_event` | tenant column, platform use only | K1 outbox (D7). |
| `support_access_grant` | tenant column, platform use only | K6 stub. |

Tables with a tenant column, or `id` as tenant key, get `ENABLE` and `FORCE` RLS from the tenant-table
template of `pos-platform-dev-environment`. The harness registration lists all of them.

### D3. Two application roles and what each may touch

Provisioned by `pos-platform-dev-environment` (design D5):

- `admin_app_platform`: vendor-staff handlers, the issuer's alias lookup, the outbox relay, K1 pull.
  Policies on tenant tables use `USING (true)` **for this role only**. It is registered
  `platform-scoped` in the harness. It never receives a tenant value.
- `admin_app_tenant`: tenant-facing reads and the tenant-user parts of the issuer. Policies are
  `tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid` (for `tenant`, on `id`).
  Grants: `SELECT` on `tenant` and `tenant_entitlement`; `SELECT, UPDATE` on `invitation`;
  `SELECT, INSERT, UPDATE` on `identity_user` and `refresh_token`; `INSERT` only on `platform_audit`
  (D8, changeset `0017`). Nothing else. No grant on `change_request`, `outbox_event`,
  `support_access_grant`, `signing_key`, and no `SELECT`, `UPDATE` or `DELETE` on `platform_audit`.

Why not one role with a "platform" flag set per request: a missed or forged flag would open every
tenant, which is exactly gap 2 of Doc 3 section 4.4. Two roles keep the wall in the database.
This reading of roadmap test 5 ("two tenants cannot read each other's records in the admin API") is
an assumption: vendor staff see all tenants by design (it is the catalogue); the isolation applies to
tenant-facing reads (`GET /tenant/self`, `GET /tenant/self/entitlements`) and to tenant-user data.
Open question OQ-A7.

The issuer needs one cross-tenant step: resolving `tenant_alias` to a tenant id and status at sign-in.
It does that through `admin_app_platform` with a narrow query (`id`, `status` by alias), then opens a
tenant transaction with the id for credential checks. An invitation token has the form
`<tenant_id>.<random>`; the tenant id part is used only to open the tenant transaction and the hash of
the random part is then compared inside it, so a forged tenant id finds no row.

### D4. State machine and two-person rule

```mermaid
stateDiagram-v2
    [*] --> pending: create (sales)
    pending --> active: activate (second person approves)
    active --> suspended: suspend (second person approves)
    suspended --> active: reinstate (second person approves)
```

- Creation opens an `activate` change request in the same transaction.
- A decision needs a staff member with `tenant.approve` who is **not** the requester.
- Only one open request per tenant and action; a second decision on a decided request gets 409.
- A rejected request leaves the tenant in its state; a new request can be opened.
- No deletion, no return to `pending`, no tenant rename in 1.0.

Permission matrix (a proposal, OQ-A2):

| Permission | sales | support | security | vendor_auditor |
|---|---|---|---|---|
| `tenant.create` | yes | no | no | no |
| `tenant.read` | yes | yes | yes | yes |
| `tenant.approve` (decide a change request) | no | yes | yes | no |
| `tenant.suspend.request`, `tenant.reinstate.request` | no | yes | yes | no |
| `entitlement.edit` | yes | yes | no | no |
| `invitation.reissue` | yes | yes | no | no |
| `audit.read` | no | no | yes | yes |
| `platform_user.manage` | no | no | yes | no |
| `grant.request` | no | yes | no | no |
| `grant.approve` | no | yes | yes | no |

`grant.approve` for `support` still requires a requester different from the approver.

### D5. Country profile selection

The admin unit owns the catalogue (Doc 3 section 3.2) but in 1.0 stores only identity and version of
each profile: `country_code`, `version`, `status`, `content_hash`. The administrator pins a profile
code (the country code) and a version. The content (currency, minor digits, rounding, tax categories
and rates) is not authored or stored here: it comes from the country profile file that is loaded by
the file loader of `pos-master-catalog-core` (decision OQ-C10, round 4; one file per profile version,
loaded idempotently keyed by profile code and version). Creation takes a `country_code`
that must have a published version. Activation pins the **latest published version at that moment**
and writes it on the tenant and into the K1 event. A tenant never changes country in 1.0. Mexico
has no row (Phase 4, not MVP). How consumers obtain the profile content from a pinned version number,
and whether `content_hash` equals the checksum of the loaded file, remain open (OQ-A3). No tax rate or tax statement appears in this change.

### D6. Entitlements as data

`entitlement_definition` lists valid keys and their type: `max_stores` (integer, 0 or more),
`max_terminals` (integer), `module.product_master` (boolean), `module.pos` (boolean). A `plan`
is a named set of default values; creating a tenant copies the plan values into `tenant_entitlement`
(a snapshot, not a live link). Seed plan `standard-example`: `max_stores` 4, `max_terminals` 24,
both modules true. These numbers come from the reference sizing example (4 stores x 6 terminals,
Q3, X9) and are labelled as an example, not a requirement. Editing needs `expected_version`, raises
`entitlements_version` by exactly 1 per accepted edit and is audited. The unit stores limits only; the
POS unit enforces them at store and terminal creation and never at the lane (Doc 3 section 3.3
rule 3). No price or billing field exists.

### D7. Events K1: transactional outbox

Events are written to `outbox_event` in the same transaction as the state change, with a generated
`event_id`. A relay reads unpublished rows in order and calls `EventPublisher.publish`; a row is marked
published only after the publisher returns. A crash between publish and mark causes a second publish
of the same row with the same `event_id` (at-least-once). The local publisher appends to a JSON-lines
file under `.local/` (gitignored). The AWS topic and queue adapter (ADR-006 X2) is a later change.

Envelope (schema version 1): `event_id` (uuid), `event_type`, `schema_version` (1), `tenant_id`,
`version` (per-tenant monotonic integer from 1, assigned from `tenant.event_seq` inside the writing
transaction), `occurred_at` (UTC ISO 8601), `payload`. Payloads carry no personal data (no email).

| Event | Payload |
|---|---|
| `tenant-activated` | `alias`, `country_code`, `country_profile_version`, `entitlements_version`, `entitlements` (all keys) |
| `tenant-suspended` | `reason_code` |
| `tenant-reinstated` | `entitlements_version`, `country_profile_version` |
| `tenant-entitlements-changed` | `entitlements_version`, `entitlements` (all keys); emitted only for `active` and `suspended` tenants |

A `pending` tenant is not announced. Pull: `GET /k1/tenants` (cursor by tenant id, page size at most
100) and `GET /k1/tenants/{id}` return the current state, with `last_event_version`, for consumers that
missed events. JSON Schemas and golden examples are kept in `contracts/k1/`. A consumer replay kit
(`test-support/k1/replay-kit.ts`) delivers an example event twice and gives consumers a ready assertion
for "idempotent on event id"; the master's own tests (increment 1.1) use it.

K1 service authentication: Doc 3 section 8.1 says services use cloud identity roles. Locally a
`ServiceCallerAuthenticator` port has a dev adapter that checks a static key from configuration
(`K1_SERVICE_KEY`, dev-only, never logged). The IAM adapter is a later change (OQ-A5).

### D8. Platform audit

Append-only: `admin_app_platform` has `INSERT` and `SELECT` only; a trigger that raises on `UPDATE`,
`DELETE` and `TRUNCATE` also stops the owner. A record holds `occurred_at`, `actor_id`, `actor_type`
(`staff`, `system`), `action`, `tenant_id` (nullable), `target_type`, `target_id`, `reason`,
`changes` (field names with old and new value only when not sensitive), `correlation_id`,
`tenant_visible` (true for support-grant events, A9 of Doc 1; no tenant-facing read in 1.0). No
password, token, email or key appears in `changes`. The audit insert and the change commit or fail
together. No hash chain in 1.0 (Doc 3 section 8.3 requires it for fiscal events only).

**Audit of tenant-side actions (OQ-A12, QA finding F1).** Invitation acceptance runs in a tenant
transaction (it creates the `identity_user` and spends the invitation), so its audit record has to be
written in that same transaction. Options considered: (a) acceptance in a platform-role transaction,
rejected because the platform role would need `INSERT` and `UPDATE` on `identity_user`, giving the
staff code path write access to tenant credentials; (b) a second transaction after the commit, which was
the first build and leaves a gap when the audit write fails (user created, invitation spent, no
record, retry answers 409); (c) chosen: `admin_app_tenant` gets `INSERT` only on `platform_audit`,
through a new changeset `0017-platform-audit-tenant-insert.sql`. A policy
`FOR INSERT TO admin_app_tenant WITH CHECK (tenant_id = current tenant)` limits it to rows of the
transaction's own tenant, and there is no `SELECT` policy or grant, so the tenant role cannot read,
update or delete the audit (the append-only trigger still stops every role). Rows with a null tenant
are refused for this role. The tenant role can add a row about its own tenant only, which is the
smallest grant that makes the write atomic. `recordAudit` is unchanged and runs on either role's
transaction.

### D9. Issuer and first administrator (ADR-005 option I-2, proposed and OQ-13 answered)

The issuer runs inside this unit and signs tokens with a key from `KeyStore`. Local `KeyStore` adapter:
an RSA key pair generated at bootstrap and kept in a file named by `ISSUER_KEY_PATH` (dev only,
gitignored); `signing_key.private_key_ref` stores only the reference. The signing algorithm is
RS256 (assumption OQ-A1, not stated in the documents). Whether the issuer later becomes an adapter
over a managed identity service is open; K2 consumers see only claims and the key set, so either
works.

- **Invitation**: created at activation for `first_admin_email` with role `tenant_admin`, expiry from
  `INVITATION_TTL_SECONDS` (default 604800, an illustrative value). Raw token is handed only to the
  `InvitationSender` port; the local adapter writes it to `.local/mailbox/` (gitignored). Only a
  SHA-256 hash is stored. Single use.
- **Credentials**: password minimum length from config (default 12, a proposal), stored as a salted
  hash (Node built-in scrypt assumed, parameters configurable).
- **Tenant sign-in**: `tenant_alias`, `email`, `password`. Unknown alias or wrong credentials give
  the same 401 `INVALID_CREDENTIALS`. Only after valid credentials is the tenant state checked
  (403 `TENANT_NOT_ACTIVE` or `TENANT_SUSPENDED`), so state is not revealed without credentials.
- **Suspension effects**: in the suspension transaction all `refresh_token` rows of the tenant get
  `revoked_at`; sign-in and refresh are refused while suspended. Access tokens already issued stay
  valid until `exp` (default 900 seconds, illustrative). That bound is the documented exposure
  (Doc 3 section 8.5 "Tenant suspension"); consumers also receive `tenant-suspended`.
- **Staff**: separate table, audience `platform-admin`, no tenant claim. First staff user is created
  by a one-time bootstrap command that refuses to run when a staff user exists; further users by
  `security`. Multi-factor authentication for staff is required by Doc 3 section 8.1 and is NOT in this
  change (OQ-A4). Each staff request re-reads `platform_user.status` after the token verifies, and a
  `disabled` user is refused with 401 (OQ-A14): one primary-key lookup per request through the platform
  role, so a disabled user does not keep a 900 s token. A user missing from the table is refused too.
- **Reissue after acceptance (OQ-A16)**: reissue is refused with 409 `INVITATION_ALREADY_ACCEPTED`
  when the tenant already has an `identity_user`, because a new invitation could never be accepted
  (`USER_ALREADY_EXISTS`) and would mail a dead token. The check runs in the reissue transaction after
  the tenant lock, before the old invitation is revoked.

### D10. K2 token contract

Access token (JWS): header `alg`, `kid`, `typ=JWT`. Claims: `iss`, `sub`, `aud`, `iat`, `exp`, `jti`,
`ver` (1), and for tenant tokens `tenant_id`, `roles` (array of role codes) and `scopes` (array of
`{ "type": "tenant" | "store" | "terminal", "id": "<uuid>" }`; 1.0 issues only the tenant scope).
Staff tokens have `aud = platform-admin`, `roles` and no `tenant_id`. Tenant tokens have `aud =
cc-suite`. Key set: `GET /.well-known/jwks.json` lists keys with status `active` or `retiring`.
Rotation: a new key becomes `active`, the previous becomes `retiring` and stays published for at least
`token lifetime + jwks max-age` before `retired` (defaults 900 s + 300 s, illustrative). Consumers
cache keys and tolerate rotation by refetching on an unknown `kid`. Schemas in `contracts/k2/`.

### D11. K6 stub

A support grant has `tenant_id`, `scope` (list of opaque strings), `reason`, a duration up to
`SUPPORT_GRANT_MAX_SECONDS` (default 14400, illustrative), requester and a different approver. On
approval the unit signs a grant token (`typ=support-grant+jwt`, claims `grant_id`, `tenant_id`, `scope`,
`sub`, `approved_by`, `iat`, `exp`) with the issuer key. `verifySupportGrant(token, now)` checks
signature, expiry and revocation and never extends or caches validity beyond `exp`. Grant events are
audited with `tenant_visible = true`. No endpoint beyond request, decision and revoke. Enforcement in
other units comes later.

### D12. Endpoints (for the curl step)

| Method and path | Audience and permission |
|---|---|
| `POST /platform/auth/token` | staff sign-in |
| `POST /platform/users`, `GET /platform/users` | `platform_user.manage` |
| `GET /platform/country-profiles` | `tenant.read` |
| `POST /platform/tenants`, `GET /platform/tenants`, `GET /platform/tenants/{id}` | `tenant.create`, `tenant.read` |
| `POST /platform/tenants/{id}/change-requests` (suspend, reinstate) | `tenant.suspend.request`, `tenant.reinstate.request` |
| `POST /platform/change-requests/{id}/decision` | `tenant.approve` |
| `PUT /platform/tenants/{id}/entitlements` | `entitlement.edit` |
| `POST /platform/tenants/{id}/invitations` (reissue) | `invitation.reissue` |
| `GET /platform/audit` | `audit.read` |
| `POST /platform/support-grants`, `.../{id}/decision`, `.../{id}/revoke` | `grant.request`, `grant.approve` |
| `POST /auth/invitations/accept`, `POST /auth/token`, `POST /auth/refresh` | public, rate-limit later |
| `GET /.well-known/jwks.json` | public |
| `GET /tenant/self`, `GET /tenant/self/entitlements` | tenant token |
| `GET /k1/tenants`, `GET /k1/tenants/{id}` | service key |

### D13. Mandatory OpenSpec steps adapted

Step 0 branch: yes. Review existing tests: yes. Unit tests with database state and report: yes, report in
`openspec/changes/pos-admin-tenant-lifecycle/reports/`. curl endpoint tests: **applies** and the agent
executes them against the local dev server with the restoration steps. Playwright E2E: N/A, there is no
user interface in this change. Documentation: yes.

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Risks / Trade-offs

| Risk | Consequence | Mitigation |
|---|---|---|
| Platform role with `USING (true)` is a broad grant | A bug in a platform handler reads all tenants | Role is not used by tenant-facing handlers; harness registers it platform-scoped; handler-level permission checks; audit on writes |
| Access tokens survive suspension up to `exp` | A suspended tenant keeps access briefly | Short lifetime, K1 event, documented bound (Doc 3 section 8.5) |
| Own issuer carries security weight (hashing, rotation) | Subtle flaws | Small surface, schema-tested claims, rotation tests, OQ-A1 allows moving to a managed service behind K2 |
| Reading K1 pull with a static dev key | Weak locally | Dev only; IAM adapter before any shared environment |
| Staff MFA absent | Weaker than Doc 3 section 8.1 | Explicitly out of this change, tracked as OQ-A4, must close before staging |
| Audit and change in one transaction slow writes | Minor at this volume | Accept; low traffic unit (Doc 3 section 9.6) |

## Open questions

- **OQ-A1** Issuer implementation: in-process with RS256 (assumed) or an adapter over a managed
  identity service; algorithm choice. Blocks nothing in 1.0.
- **OQ-A2** Staff roles and the permission matrix of D4. Confirm which roles may create, approve,
  suspend.
- **OQ-A3** How a consumer obtains country profile content from a pinned profile code and version, now
  that the content is loaded from a file (OQ-C10 of `pos-master-catalog-core`): by the loader alone, by
  a pull from this unit, or by K1 events. Needed by increment 1.4 (rounding, currency) of the master.
- **OQ-A4** Multi-factor authentication for staff and tenant administrators (Doc 3 section 8.1).
  Scope and which increment.
- **OQ-A5** Authentication of K1 pull and K6 calls between units (IAM roles in AWS).
- **OQ-A6** Deployment shape of the admin API (one Lambda per route or a router) and the pool lifecycle
  per container (links to OQ-E7 of the environment change).
- **OQ-A7** Reading of roadmap test 5 (see D3): confirm that vendor staff see all tenants and isolation
  applies to tenant-facing reads.
- **OQ-A9** Does reinstatement need two people as assumed, and may a pending tenant be abandoned
  (cancelled) in 1.0? Not specified in the documents.
- **OQ-A10** Invitation delivery channel (email service) and the retry policy; only a port and a local
  adapter exist here.
- **OQ-A12 to OQ-A16** (QA round 1) resolved in this change: A12 by D8 (tenant `INSERT`-only audit
  grant, atomic acceptance), A14 by D9 (staff status check per request), A16 by D9 (reissue refused
  after acceptance). A13 (signing key read from the database on every verification) and A15 (the relay
  assumes one instance, add a lock before running two) stay accepted for 1.0.
- **OQ-A11** Plan templates and entitlement keys depend on the commercial model (Q10, open). The
  `standard-example` plan is an example.

## D14. Sign-in protection and hardening (security review round 1, job 024)

- Throttle state lives in table `signin_throttle` (scope, key_hash, window_start, attempts, lock_level, locked_until), platform role only. One `INSERT ... ON CONFLICT DO UPDATE` per key increments the counter and takes the row lock, the lock decision is made in the same transaction, and the transaction commits before the scrypt comparison. Concurrent requests for one key serialise on that row.
- Keys are HMAC-SHA-256 of the identity with `SIGNIN_THROTTLE_KEY` (min 32 characters, secret). Unknown accounts get a row too, so the answer does not reveal existence. Source keys use `requestContext.http.sourceIp`, IPv6 reduced to /64.
- Defaults (assumption, no open question blocked): 5 per account, 20 per source, window 900 s, lock 60 s doubling to 86400 s. Locked keys answer 429 before any hashing.
- Not done here: API Gateway throttling and WAF rules (outside the repo, no `provider.httpApi.throttle` in Serverless 3), MFA for staff, throttling of `/auth/refresh` and `/auth/invitations/accept`, cleanup of old throttle rows, refresh-token reuse detection, separate key for support grants.
- Console CSP: `style-src` keeps `'unsafe-inline'` because Angular injects component styles; scripts are `'self'` only. `frame-ancestors` cannot be set by meta, so `web/security-headers.json` carries the header set for the static host.
