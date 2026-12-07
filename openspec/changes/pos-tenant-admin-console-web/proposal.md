# Tenant Administration Console (Angular): Stores, Terminals and Fleet Dashboard

## Why

Decisions round 6 (`factory/jobs/003-pos-platform-discovery/answers.md`, 2026-12-03) make every front end of the
platform Angular (standalone components, signals, Angular 21, Tailwind v4, Vitest). `CC_SUIT_TENANT_ADMIN` has
a complete backend for the store registry (`pos-tenant-admin-store-registry`) and the terminal registry with
PIN enrolment (`pos-tenant-admin-terminal-registry`), and a fleet read model (`pos-tenant-admin-fleet-dashboard`),
but no screen: every one of those changes closed its UI task as N/A ("the Angular console is a later change",
OQ-S2, OQ-T1, OQ-E9 of `pos-platform-dev-environment`). A customer cannot create a store or a terminal, read a
PIN or see the fleet without curl. This change is that console.

The fleet dashboard UI was specified as capability `fleet-dashboard-ui` inside
`pos-tenant-admin-fleet-dashboard` and deliberately not built there. **This change takes that capability over**
(it moves here) and the fleet change is updated to point to it.

## What Changes

A new Angular 21 app in `CC_SUIT_TENANT_ADMIN/web/` (location justified in `design.md` W1), a static build for
S3 and CloudFront later, with the API base URLs read from a runtime `config.json`:

- **Sign-in** with the K2 tokens of the platform identity unit (tenant alias, email, password), session handling,
  refresh, sign-out, guarded routes, role-aware controls (`tenant_admin` writes).
- **Stores**: list with status filter and paging, create, rename (and code change), close with confirmation,
  limit and conflict handling, version-checked updates.
- **Terminals** per store: list, create, **show-once 10-digit PIN** dialog, rename, reissue PIN (show once),
  retire with confirmation, status and PIN-validity display, terminal limit handling.
- **Fleet dashboard** (moved from `pos-tenant-admin-fleet-dashboard`): one row per store with a green, amber, red
  or grey indicator and its terminals underneath, price sequence behind, signing level N0, N1 or N2, last seen,
  reasons in words, automatic refresh that pauses when the tab is hidden, settings form for thresholds.
- **Foundation**: runtime config, i18n catalogue with Spanish (es-CL) as the default and English keys, error
  mapping, loading and disabled-button rules from `factory/config.yaml` `uxRules`, accessibility basics.
- **Tests**: Vitest component and service tests first for every task, Playwright E2E for the main flow against
  the local backend, mandatory steps that the agent executes.

Out of scope: user and role administration screens (no backend yet, OQ-S2), branding or theming, the POS lane,
terminal enrolment from the POS side, alert routing and notifications, billing, a shared shell with other
consoles, any infrastructure for S3 and CloudFront, and changes to the backend (gaps found are reported, not
patched).

## Capabilities

### New Capabilities

- `console-foundation`: the `web/` app, runtime config, i18n, UX rules, accessibility, static build, isolation from the backend toolchain.
- `console-sign-in`: tenant sign-in with K2 tokens, session, refresh, guards, roles.
- `store-management-ui`: store list, create, rename, close.
- `terminal-management-ui`: terminal list, create, show-once PIN, reissue, retire.
- `fleet-dashboard-ui`: moved here from `pos-tenant-admin-fleet-dashboard`, expanded with the panel layout and refresh rules.

### Modified Capabilities

None (the moved capability is removed from `pos-tenant-admin-fleet-dashboard`, which is edited in the same
step; there are no main specs yet).

## Impact

- **Target repo**: `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`), folder `web/`, branch `main`,
  feature branch `feature/pos-tenant-admin-console-web`.
- **Depends on**: `pos-serverless-v3-alignment` (CORS headers and the `check-web-isolation` target in
  `serverless.yml`; until then the local harness must allow `http://localhost:4200`),
  `pos-tenant-admin-store-registry`, `pos-tenant-admin-terminal-registry` (merged on `main`),
  `pos-admin-tenant-lifecycle` (sign-in and refresh routes of `CC_SUIT_ADMIN`), and for the dashboard part
  `pos-tenant-admin-fleet-dashboard` (its `/v1/fleet/*` routes are on branch
  `factory/014-pos-tenant-admin-fleet-dashboard`, not on `main` on 2026-12-03) and `pos-fleet-status-contract`
  (simulator used for E2E). The dashboard tasks are a separate group that starts only when those routes are on
  `main`; all other groups can be applied now.
- **Depended on by**: roadmap Phase 2 (real nodes feed the same dashboard), a later user administration console.
- **Contracts consumed**: K2 (tokens), the tenant-admin HTTP API (`docs/api.md`) and the fleet API. None published.
- **Data**: none. E2E data is created and removed through the API and the database is restored after each run.
- **Shared files**: none of the byte-identical shared files of `scripts/check-shared-drift.sh` is edited.
