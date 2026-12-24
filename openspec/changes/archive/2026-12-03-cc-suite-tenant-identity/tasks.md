## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Create feature branch `feature/cc-suite-tenant-identity` in `cc-front-general` (root-config repo)
- [ ] 0.2 Create feature branch `feature/cc-suite-tenant-identity` in each of the 9 MF repos and the shared library repo
- [ ] 0.3 Verify branch creation and current branch status in each repo

## 1. Package Scope Rename (`@comercial-castro/*` → `@cc-suite/*`)

- [ ] 1.1 Rename package name in `cc-front-general/package.json` (`@comercial-castro/root-config` → `@cc-suite/root-config`)
- [ ] 1.2 Rename package name in each of the 9 MF repos' `package.json` (`@comercial-castro/mf-cc-*` → `@cc-suite/mf-cc-*`)
- [ ] 1.3 Rename package name in the shared library repo's `package.json`, if it publishes under the old scope
- [ ] 1.4 Update `webpack.config.js` `orgName` in `cc-front-general` from `comercial-castro` to `cc-suite`
- [ ] 1.5 Update `orgName`/project references in each MF's single-spa webpack config, if present

## 2. Root-Config / Bundle Rename

- [ ] 2.1 Rename `cc-front-general/src/comercial-castro-root-config.ts` → `cc-suite-root-config.ts`, updating internal references (preload/theming calls) to match
- [ ] 2.2 Update `System.import('@comercial-castro/root-config')` in `src/index.ejs` to `System.import('@cc-suite/root-config')`
- [ ] 2.3 Update the local systemjs import map in `src/index.ejs`: `@comercial-castro/root-config` entry → `@cc-suite/root-config` pointing at `//localhost:9000/cc-suite-root-config.js`
- [ ] 2.4 Update the 9 MF import map entries in `src/index.ejs` from `@comercial-castro/mf-cc-*` to `@cc-suite/mf-cc-*` (keep the same ports)
- [ ] 2.5 Update `importmap.qa.json` and `importmap.prod.json` with the same scope/bundle renames
- [ ] 2.6 Keep the old `@comercial-castro/*` entries as commented-out reference in `index.ejs` for one release (rollback reference, not a live fallback), per design.md risk mitigation

## 3. Runtime Tenant Identity Resolution (replaces build-time `TENANT_ID`)

- [ ] 3.1 Remove the hardcoded `window.TENANT_ID = 'comercial-castro'` assignment from `index.ejs`, `index-qa.ejs`, `index-prod.ejs`
- [ ] 3.2 Implement tenant resolution in `theming.ts`: resolve from subdomain of `window.location.hostname` first, then `?tenant=` query param, then a platform-configured default tenant (`comercial-castro`, kept as tenant data/config, not platform source)
- [ ] 3.3 Update `fetchTheming`/`loadAndApplyTheming` to use the resolved tenant identifier instead of reading the static `window.TENANT_ID` global
- [ ] 3.4 Add unit tests for the resolution order: subdomain match, query param fallback, default fallback, and the "unknown tenant returns platform default theme" scenario from the `multi-tenant-theming` delta spec

## 4. Documentation and API Metadata Rename

- [x] 4.1 Update `CLAUDE_base.md` title/description to "CC Suite", keeping architecture description generic (not tenant-specific)
- [x] 4.2 Update `CLAUDE_review.md` title/description to "CC Suite" platform naming, leaving tenant-specific analysis entries referencing Comercial Castro as-is where they describe that tenant's actual state. Also renamed the roadmap item `@comercial-castro/ui` → `@cc-suite/ui` (not-yet-built shared library, platform-level package name).
- [x] 4.3 Update `docs/frontend-standards.md`, `docs/backend-standards.md`, `docs/data-model.md`, `docs/development_guide.md` titles/descriptions from "Comercial Castro" to "CC Suite" platform naming. Also fixed `frontend-standards.md`'s theming example (compile-time default brand description + code comment `comercial-castro-root-config.ts` → `cc-suite-root-config.ts`) and `data-model.md`'s "Comercial Castro services" → "CC Suite services" reference.
- [x] 4.4 Update `docs/api-spec.yml` title, description, and contact name to "CC Suite"; leave `servers[].url` domains unchanged (flagged as an open question in design.md, not part of this change)
- [~] 4.5 PARTIAL: added a new `.claude/settings.local.json` permission entry for `curl -s http://localhost:9000/cc-suite-root-config.js`, but kept the existing `comercial-castro-root-config.js` entry rather than replacing it — the actual root-config repo rename (tasks 2.1-2.6, in `cc-front-general`, outside this repo's `allowedEditRoots`) has not landed yet, so removing the old entry now would break the still-current local dev workflow. Revisit once section 2 tasks are done in `cc-front-general`. The `?tenant=comercial-castro` entry is intentionally unchanged (tenant data, not platform naming).

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 5.1 Review existing `theming.ts` unit tests (from `saas-platform-foundation`) for assumptions on a static `TENANT_ID` global; update them to reflect runtime resolution
- [ ] 5.2 Add/update tests confirming no platform source file contains the literal string `comercial-castro` as a hardcoded default (a simple grep-based test or lint rule over `src/` excluding `tenant_config`-driven runtime data)

## 6. Run Unit Tests and Verify Database State (MANDATORY)

- [ ] 6.1 Capture pre-test database baseline for `tenant_config` (row count, Comercial Castro tenant row content) — this change does not modify `tenant_config` data, so baseline must remain identical post-test
- [ ] 6.2 Run targeted unit tests for `theming.ts` and any renamed modules in `cc-front-general`
- [ ] 6.3 Run each renamed MF repo's test suite to confirm the package rename didn't break internal imports
- [ ] 6.4 Verify post-test `tenant_config` state matches the pre-test baseline exactly (no mutation expected); restore if any drift is found
- [ ] 6.5 Create report `openspec/changes/cc-suite-tenant-identity/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` with executed commands, results, and DB comparison
- [ ] 6.6 Mark this step complete only after tests pass and the report file exists

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Start the local backend serving `GET /config/theming` and the `cc-front-general` dev server
- [ ] 7.2 `curl -s "http://localhost:3000/local/config/theming?tenant=comercial-castro"` — verify existing tenant still resolves correctly (regression check, not a new endpoint)
- [ ] 7.3 `curl -s "http://localhost:3000/local/config/theming?tenant=unknown-tenant"` — verify HTTP 200 with platform default theme per the `multi-tenant-theming` spec's "Unknown tenant identifier" scenario
- [ ] 7.4 `curl -s http://localhost:9000/cc-suite-root-config.js` — verify the renamed bundle is served under its new name at the expected path
- [ ] 7.5 Document all curl commands and responses in the Step 6 report or a dedicated report file

## 8. E2E Testing with Playwright MCP (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Start `cc-front-general` and at least the layout MFs (header, footer, aside-navbar) plus one content MF, using the renamed `@cc-suite/*` scope end to end
- [ ] 8.2 Navigate to `http://localhost:9000` with no `tenant` query param and no matching subdomain; verify the platform default tenant theme loads (fallback path)
- [ ] 8.3 Navigate to `http://localhost:9000?tenant=comercial-castro`; verify the Comercial Castro tenant's theming (colors/logo) is applied correctly, confirming no regression from the rename
- [ ] 8.4 Verify browser console shows no errors resolving `@cc-suite/*` modules or the renamed `cc-suite-root-config.js` bundle
- [ ] 8.5 Document test scenarios and outcomes in a report under `openspec/changes/cc-suite-tenant-identity/reports/`

## 9. Update Technical Documentation (MANDATORY)

- [x] 9.1 Confirmed all doc renames from section 4 are consistent: re-grepped `CC_SUIT_SPECS` for "comercial.castro"/"comercial-castro" — all remaining hits are legitimate tenant-scoped or historical references (tenant mentions in `CLAUDE_base.md`/`backend-standards.md`/`development_guide.md`, and historical verification notes in `CLAUDE_review.md`/`settings.local.json` describing what was actually run/verified at the time), none are platform-identity claims
- [ ] 9.2 BLOCKED: README files live in `cc-front-general` and the 9 MF repos, outside this OpenSpec workspace's `allowedEditRoots` (`CC_SUIT_SPECS` only) — requires a separate implementation pass in each repo
- [x] 9.3 Cross-linked in `saas-platform-foundation/tasks.md:83`: added a "Follow-up" note pointing to this change's design.md D2 as the resolution of the previously-flagged static `TENANT_ID` assumption
