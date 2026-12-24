## Why

An audit of the repo (docs, `CLAUDE_base.md`, `CLAUDE_review.md`, `api-spec.yml`, and the `saas-platform-foundation` change artifacts) found 51 references to "Comercial Castro" / "comercial-castro" that conflate two different things: the **platform product** (the SaaS itself) and **Comercial Castro** (one tenant of that platform, the first and currently-only one). This conflation is baked into technical identifiers — npm scope `@comercial-castro/*`, file names like `comercial-castro-root-config.ts`, the API title in `api-spec.yml`, and a hardcoded `TENANT_ID: 'comercial-castro'` global set at build time in the frontend shell (`tasks.md:83` of `saas-platform-foundation`, flagged there as an unresolved assumption: "single-tenant-per-deploy... `TENANT_ID` is a static value, not derived from subdomain/request at runtime").

This also contradicts the already-accepted `multi-tenant-theming` spec, which requires the tenant identifier to be resolved dynamically per request (subdomain or `tenant` query param), not hardcoded. As long as the platform's own code and package names carry one tenant's name, onboarding a second real tenant means every reference to "Comercial Castro" in build artifacts, package scopes, and API branding has to be individually judgment-called as "platform" or "this specific tenant" — a maintenance and correctness risk that grows with every new tenant.

## What Changes

- Rename the platform/product identity (not tenant data) from "Comercial Castro" to **"CC Suite"** across documentation, package scope, and platform-level technical identifiers:
  - npm/module scope `@comercial-castro/*` → `@cc-suite/*` (root-config, all MF package names, shared library).
  - Platform file/module names (`comercial-castro-root-config.ts` and its compiled bundle name) → `cc-suite-root-config`.
  - `api-spec.yml` title, description, contact name → "CC Suite" branding; API domains (`api.{stage}.comercialcastro.cl`) flagged for a follow-up decision (see Impact) since changing a live domain is an infra/DNS action outside spec scope.
  - Doc titles/descriptions in `CLAUDE_base.md`, `CLAUDE_review.md`, `docs/frontend-standards.md`, `docs/backend-standards.md`, `docs/data-model.md`, `docs/development_guide.md`.
- **BREAKING**: Enforce that no platform code path may hardcode a tenant identifier as a build-time default or fallback. `TENANT_ID` (and any equivalent) must be resolved at runtime from the request (subdomain or explicit tenant param), matching the `multi-tenant-theming` spec's existing "Theming API endpoint" requirement — closing the gap between that spec and the actual `comercial-castro-root-config.ts` implementation, which currently sets `window.TENANT_ID` as a static per-environment global.
- Leave narrative/historical mentions of "Comercial Castro" as a tenant name (e.g., example scenarios, seed data, the tenant's row in `tenant_config`) unchanged — those are correct as-is; only platform-level identifiers are in scope.
- Local monorepo folder naming (`06-ComercialCastro/` on disk) and any already-provisioned cloud resource names are out of scope for this change (infra rename is a separate, higher-risk action requiring its own review).

## Capabilities

### New Capabilities
- `platform-branding-identity`: defines the platform's own product name ("CC Suite") as distinct from any tenant name, and where that identity may/may not appear (docs, package scope, API metadata, UI chrome not driven by tenant theming).

### Modified Capabilities
- `multi-tenant-theming`: tighten the "Theming API endpoint" and "Dynamic theming application in frontend shell" requirements to explicitly forbid a hardcoded/static tenant identifier in platform build artifacts, closing the gap with the current `TENANT_ID` implementation.

## Impact

- **Affected repos**: `cc-front-general` (root-config rename + TENANT_ID runtime resolution), all 9 MF repos and the shared library (npm scope rename `@comercial-castro/*` → `@cc-suite/*`), `docs/api-spec.yml`.
- **Affected specs**: `saas-platform-foundation/specs/multi-tenant-theming/spec.md` (delta spec required here).
- **Breaking**: package scope rename requires updating every MF's `package.json` dependency references and the root-config's import map (local and per-environment) in the same coordinated change — cannot be done MF-by-MF without breaking the shell's module resolution mid-rollout.
- **Not in scope**: DNS/domain rename (`comercialcastro.cl`), local disk folder rename (`06-ComercialCastro/`), cloud resource renames (S3 buckets, CloudFront distributions, Lambda function names already deployed).
