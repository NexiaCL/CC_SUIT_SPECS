## Context

The platform is a multi-tenant SaaS (per `saas-platform-foundation`) but its own codebase still carries the name of its first tenant, Comercial Castro, in places that are platform-level rather than tenant-level:

- npm scope: `@comercial-castro/mf-cc-header`, `@comercial-castro/mf-cc-footer`, etc., and the root-config package `@comercial-castro/root-config`.
- File/bundle names: `comercial-castro-root-config.ts` (source) compiles to `comercial-castro-root-config.js` (the bundle referenced by name in the local import map, `src/index.ejs`).
- A build-time global `window.TENANT_ID = 'comercial-castro'`, set per-environment in `index.ejs`/`index-qa.ejs`/`index-prod.ejs`, consumed by `theming.ts`'s `fetchTheming`/`loadAndApplyTheming` to call `GET /config/theming?tenant=...`.
- `docs/api-spec.yml` title/description/contact/domains.
- Doc titles across `CLAUDE_base.md`, `CLAUDE_review.md`, `docs/*.md`.

The `multi-tenant-theming` spec (`saas-platform-foundation/specs/multi-tenant-theming/spec.md`) already requires `GET /config/theming` to resolve the tenant "by tenant identifier in the request (subdomain or query param `tenant`)" — i.e., dynamically. The actual implementation instead bakes a static `TENANT_ID` into the build per environment (dev/qa/prod), which happens to equal `comercial-castro` in every environment today because there is only one tenant. This was called out as an explicit, unresolved assumption in `saas-platform-foundation/tasks.md:83`. Onboarding a second tenant under the current implementation would require a separate build/deploy of the root-config per tenant — defeating the purpose of `GET /config/theming` accepting a dynamic identifier at all.

## Goals / Non-Goals

**Goals:**
- Establish "CC Suite" as the platform's own product identity, used in all platform-level artifacts (docs, npm scope, API metadata, compiled bundle/package names).
- Make tenant identity (`TENANT_ID`) a value resolved at runtime from the request (subdomain, or fallback query param for local/dev), never a build-time constant — closing the gap with the already-accepted `multi-tenant-theming` spec.
- Provide a clear, mechanical rule contributors can apply going forward: "does this string identify the platform, or a specific tenant?" — platform → CC Suite; tenant → comes from `tenant_config`, never hardcoded.

**Non-Goals:**
- Renaming already-provisioned cloud infrastructure (S3 buckets, CloudFront distributions, Lambda function ARNs, RDS instance names) — these carry migration/downtime risk far beyond a naming/identity fix and are out of scope here.
- DNS/domain rename (`comercialcastro.cl` → some `cc-suite` domain) — a business/infra decision, not a spec-level change; the current domains keep working for the existing tenant regardless of package/doc renames.
- Renaming the local monorepo folder `06-ComercialCastro/` on disk — purely a developer-machine convention, not part of the shipped product.
- Changing how tenants are onboarded, billed, or how many tenants exist today — this change only removes the platform's dependency on one tenant's name in its own identifiers.

## Decisions

### D1: Package/module scope rename `@comercial-castro/*` → `@cc-suite/*`

**Decision**: Rename the npm scope used by all MF `package.json` files, the root-config, and the shared library. This is a coordinated, single-commit-per-repo change across all 9 MF repos + root-config + shared library, done together (not incrementally), because the root-config's import map references the scoped package name directly — a partial rename would break module resolution for any MF not yet renamed.

**Alternatives considered**:
- Keep the scope as-is, treat it as an internal-only detail with no user-facing impact → rejected: it's exactly the kind of hardcoded platform-as-tenant identifier the proposal is meant to eliminate, and it will only get more expensive to change as more tenants and repos are added.
- Rename gradually, one MF per sprint → rejected: SystemJS import maps resolve by exact package name; a root-config pointing at `@cc-suite/mf-cc-header` cannot simultaneously load an un-renamed `@comercial-castro/mf-cc-footer` without maintaining two parallel scope entries per MF during the transition, adding transient complexity for no real benefit given the rename itself is mechanical (find/replace + publish).

### D2: `TENANT_ID` resolved at runtime, not baked at build time

**Decision**: Remove the static `window.TENANT_ID = 'comercial-castro'` assignment from `index.ejs`/`index-qa.ejs`/`index-prod.ejs`. Instead, `theming.ts` resolves the tenant identifier at runtime bootstrap, in this order: (1) subdomain of `window.location.hostname` if it matches a known tenant subdomain pattern, (2) explicit `?tenant=` query param (kept for local dev, matching the existing `settings.local.json` curl examples), (3) a platform-level default tenant only if neither resolves (needed so the existing Comercial Castro deployment keeps working without a subdomain migration on day one).

**Alternatives considered**:
- Keep per-environment static `TENANT_ID` but rename its value away from `comercial-castro` to something neutral → rejected: doesn't fix the actual problem (one deploy = one tenant), just renames the symptom; the `multi-tenant-theming` spec already calls for dynamic per-request resolution and the implementation should match it now that it's being touched anyway.
- Full subdomain-based multi-tenancy with no fallback → rejected as a non-goal for this change: the current Comercial Castro deployment has no tenant subdomain provisioned yet, so a hard cutover would break the one real tenant in production. The fallback-to-default keeps day-one behavior identical while making the mechanism correct for tenant #2 onward.

### D3: Compiled bundle/file naming `comercial-castro-root-config` → `cc-suite-root-config`

**Decision**: Rename the source file and the webpack/single-spa project name (`orgName`/`projectName` in `webpack.config.js`) so the compiled bundle is `cc-suite-root-config.js`, and update every import map (local `index.ejs`, `importmap.qa.json`, `importmap.prod.json`) and `System.import(...)` call accordingly.

**Alternatives considered**: Leave the bundle file name as-is since it's "just an internal file name" → rejected: it is the exact name every environment's import map and `System.import` call references; leaving it named after one tenant while everything else moves to "CC Suite" branding is the same inconsistency this change exists to remove, and it's a pure rename with no behavioral risk.

## Risks / Trade-offs

- **[Coordinated multi-repo rename must land atomically]** → Mitigation: sequence the tasks so the root-config's import map and all MF `package.json` scope changes are prepared as one reviewed batch and deployed together; keep the old `@comercial-castro/*` import map entries commented (not deleted) in `index.ejs` for one release as a documented rollback reference, not as a live fallback.
- **[Runtime tenant resolution could regress the one real tenant if the fallback default is wrong or missing]** → Mitigation: the fallback default explicitly resolves to the Comercial Castro tenant identifier (data, not platform code) when no subdomain/query param matches — this is exactly the kind of tenant-specific value that's fine to exist in `tenant_config`/environment config, just not in `window.TENANT_ID` platform source.
- **[API domain names still say `comercialcastro.cl` after this change]** → Mitigation: explicitly called out as a non-goal; tracked as an open question below rather than silently left inconsistent.
- **[Contributors may assume "CC Suite" rename implies infra/domain rename too]** → Mitigation: proposal.md and this design explicitly scope out infra; PR descriptions for the implementation tasks should restate the boundary.

## Migration Plan

1. Rename npm scope across all repos (root-config + 9 MFs + shared library) in a single coordinated PR set; update every `package.json` dependency reference and both import maps (local `index.ejs`, `importmap.qa.json`/`importmap.prod.json`).
2. Rename the root-config source/bundle (`comercial-castro-root-config` → `cc-suite-root-config`) and update every place it's referenced (`System.import(...)`, import maps, `webpack.config.js` `orgName`/`projectName`).
3. Implement runtime `TENANT_ID` resolution in `theming.ts` (subdomain → query param → default), removing the static per-environment global.
4. Update documentation (`CLAUDE_base.md`, `CLAUDE_review.md`, `docs/*.md`, `docs/api-spec.yml`) to use "CC Suite" as the platform name, leaving Comercial Castro mentions only where they refer to the tenant itself.
5. Rollback strategy: each step is an independent commit; if runtime tenant resolution (step 3) misbehaves in QA, revert to the static `TENANT_ID` global as a temporary measure while keeping the scope/naming renames (steps 1-2, 4), since those carry no runtime behavior risk.

## Open Questions

- Should `api.{stage}.comercialcastro.cl` be renamed to a `cc-suite`-branded domain, and if so, on what timeline relative to tenant subdomain provisioning? Not decided — flagged as out of scope but likely a near-future follow-up once a second tenant is onboarded.
- What is the actual subdomain convention for future tenants (e.g., `{tenant}.ccsuite.app`)? Needed to implement D2's subdomain-matching step precisely; not yet defined anywhere in the existing specs.
