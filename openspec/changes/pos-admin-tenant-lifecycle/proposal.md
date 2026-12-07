# Platform Administration Minimum — Tenant Lifecycle (Roadmap Increment 1.0)

## Why

Every later increment needs a tenant and an administrator. The product master cannot create a tenant
partition (increment 1.1), and no unit can validate a token, until the platform administration unit
exists. Doc 3 section 3.1 and `answers.md` (OQ-1, OQ-13) fix the shape: tenants are created by vendor
sales and support staff, never by self-service; human identity and the token issuer live in this
unit; the unit is never in the sale path.

This change delivers the minimum of that unit in `CC_SUIT_ADMIN` (roadmap 5.1, increment 1.0, size M):
a tenant record with three states, activation by two different staff members, a selected country
profile, entitlements stored as data, an issuer with a first-administrator invitation, an append-only
platform audit, lifecycle events (contract K1), token claims and key publication (contract K2) and a
stub of support-access grants (contract K6). There is no billing.

## What Changes

- **Tenant record** in states `pending`, `active`, `suspended`. Created by staff with the `sales`
  permission. Activation, suspension and reinstatement need a second staff member (two-person rule).
- **Country profile selection**: a minimal catalogue of published profile versions (Chile version 1);
  the tenant selects a country at creation and the published version is pinned at activation.
- **Entitlements as data**: a catalogue of entitlement keys, plan templates that seed a tenant's
  values, editable per tenant with a version counter. Keys include `max_stores` and `max_terminals`.
- **Issuer with first administrator invitation**: activation creates a single-use invitation; the
  invited person sets credentials and signs in; tenant sign-in and refresh are refused for a
  suspended tenant. Vendor staff sign in through a separate user pool and audience.
- **K2**: access-token claims (tenant, scopes, roles), a published key set, key rotation basics.
- **K1**: events `tenant-activated`, `tenant-suspended`, `tenant-reinstated`,
  `tenant-entitlements-changed` through a transactional outbox (at-least-once, idempotent on event
  id), versioned JSON schemas, example fixtures for consumers, and a pull endpoint for the full
  current state.
- **Platform audit**: append-only record of every staff action and lifecycle change, written in the
  same transaction as the change.
- **K6 stub**: request, second-person approval and expiry of a signed support-access grant, and a
  verification function. No user interface.
- **Isolation tests** for every tenant-scoped table, using the harness of `pos-platform-dev-environment`.
- **Liquibase changesets** for every table, with the tenant-table pattern.

Out of scope (must not do, from the roadmap and Doc 3): billing and metering, self-service tenant
creation, legal entity, terminals, device identity (POS unit); stores (the store registry lives in `CC_SUIT_TENANT_ADMIN`, change `pos-tenant-admin-store-registry`, decision D-R1); catalogue, prices, costs
(master unit); the admin web app; deployment to AWS; multi-factor authentication enforcement (open
question OQ-A4); a managed identity service adapter (OQ-A1); email delivery of invitations (a port
with a local adapter only); support-grant user interface.

## Capabilities

### New Capabilities

- `tenant-lifecycle`: tenant record, states, two-person approvals, change requests.
- `country-profile-selection`: catalogue of published profile versions, selection and pinning.
- `tenant-entitlements`: entitlement keys, plans, per-tenant values, versioning.
- `issuer-and-first-administrator`: invitation, credentials, sign-in, refresh, suspension effects,
  staff sign-in.
- `token-contract-k2`: token claims, key set publication, rotation.
- `platform-events-k1`: event envelope, outbox, idempotency, schemas, pull endpoint.
- `platform-audit`: append-only audit store and queries.
- `platform-access-control`: staff roles and permissions, staff bootstrap, tenant isolation of
  tenant-facing reads.
- `support-access-grant-stub`: K6 grant request, approval, verification.

### Modified Capabilities

None.

## Impact

- **Target repository**: `../CC_SUIT_ADMIN`, domain agent `cc-admin-agent`. Branch `main`.
- **Depends on**: `pos-platform-dev-environment` task groups 1 to 8 (scaffold, roles, harness) in
  `CC_SUIT_ADMIN`; roadmap Phase 0 gate items ADR-005 (platform admin unit and identity placement) and
  OQ-13 (answered: identity lives in the platform administration unit); ADR-001, ADR-006 accepted.
- **Depended on by**: roadmap increment 1.1 (tenant and store registry in the master consumes K1),
  every unit that validates tokens (K2), later K6 enforcement in the master and POS units.
- **Contracts published**: K1, K2, K6 (stub). Schemas live in `CC_SUIT_ADMIN/contracts/`.
- **No effect** on `CC_SUIT_MAESTRA`, `CC_SUIT_POS`, `CC_SUIT_TENANT_ADMIN` code, nor on the old
  repositories. The legacy changes are archived and the platform is built from zero.
