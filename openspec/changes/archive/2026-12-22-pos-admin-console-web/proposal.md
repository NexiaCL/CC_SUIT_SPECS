# Platform Administration Console (Angular): Tenants, Two-Person Activation, Entitlements, Audit

## Why

Decisions round 4 (OQ-1) place tenant creation in a back-office capability operated by the vendor's support and
sales staff, `CC_SUIT_ADMIN`. `pos-admin-tenant-lifecycle` built its API: staff sign-in, tenants, change requests
with two-person approval, entitlements, country profiles, the first-administrator invitation and the platform audit.
Its UI step was closed as N/A. Decisions round 6 (2026-12-03) make every front end Angular 21 with Tailwind v4 and
Vitest. Without a console, sales and support staff operate the platform with curl, and the two-person rule has no
usable surface. This change adds the console.

## What Changes

A new Angular 21 app in `CC_SUIT_ADMIN/web/` (location justified in `design.md` W1), a static build for S3 and
CloudFront later, API base URL from a runtime `config.json`:

- **Staff sign-in** with the K2 staff token (no refresh), expiry warning, role-aware controls.
- **Tenant list** with status filter and paging, and a **tenant detail** page (data, entitlements, open change requests, first administrator).
- **Create tenant**: alias, display name, country (chosen from the published country profiles), plan code, first administrator email. A new tenant is `pending` with an open `activate` request.
- **Two-person activation**: the pending list, approve or reject with a reason; **self-approval is blocked in the UI**
  (controls disabled with the reason, no request sent) **and in the API** (403 `SELF_APPROVAL_FORBIDDEN` is shown if it ever arrives).
- **Suspend and reinstate**: request with a mandatory reason code for suspension, then approval by a second person.
- **Entitlements**: edit with the version the user saw; type-aware inputs; version conflict handling.
- **Country profile selection**: list of published profiles with version when creating a tenant; the pinned version is shown after activation.
- **First administrator invitation**: delivery result after approval, and reissue of the invitation for an active tenant.
- **Audit view**: newest first with filters (tenant, action, date range) and paging.
- Foundation (runtime config, i18n with Spanish es-CL by default and English keys, error mapping, loading, errors and disabled buttons per `uxRules`, accessibility), Vitest first, Playwright E2E for the main flow against the local backend, mandatory steps executed by the agent.

Out of scope: staff user administration (`POST` and `GET /platform/users`), support access grants UI (K6 stub), tenant
self-service (that is `pos-tenant-admin-console-web`), billing, plan catalogue maintenance, any change to the backend
(gaps are reported), infrastructure for S3 and CloudFront.

## Capabilities

### New Capabilities

- `console-foundation`: the `web/` app, runtime config, i18n, UX rules, accessibility, static build, isolation from the backend toolchain (same requirements as the tenant console, restated for this app).
- `staff-sign-in`: staff sign-in, expiry, guards, role-aware controls.
- `tenant-management-ui`: list, detail, create, country profile selection.
- `two-person-approval-ui`: pending approvals, approve and reject, self-approval blocked, suspend and reinstate requests.
- `entitlements-and-invitation-ui`: entitlement editing, first administrator invitation and reissue.
- `platform-audit-ui`: audit view.

### Modified Capabilities

None.

## Impact

- **Target repo**: `../CC_SUIT_ADMIN` (agent `cc-admin-agent`), folder `web/`, branch `main`, feature branch `feature/pos-admin-console-web`.
- **Depends on**: `pos-admin-tenant-lifecycle` (all routes below exist on `main`), `pos-serverless-v3-alignment`
  (CORS headers; until then the local harness must allow `http://localhost:4201`),
  and `pos-tenant-admin-console-web` for the canonical `core/` and `shared/ui/` copied in group 2 (apply that
  change's groups 0 to 2 first, or copy from its branch).
- **Depended on by**: none. The platform console is the entry point for onboarding every other unit's tenants.
- **Contracts consumed**: K2 staff token and the `/platform/*` routes. None published.
- **Data**: none. E2E data is created through the API and removed with `db:reset` of the local database.
- **Shared files**: none of the byte-identical shared files of `scripts/check-shared-drift.sh` is edited.
