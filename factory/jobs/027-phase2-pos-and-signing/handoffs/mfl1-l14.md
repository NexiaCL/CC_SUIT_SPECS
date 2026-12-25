# Handoff mfl1-l14: M13 fiscal console web

Worktree `.factory-worktrees/mfl1/l14/CC_SUIT_MFL`, branch `mfl1/l14`, base `a0a1653`, 11 commits (`550f18e` to `3259d6b`), nothing pushed. Spec edits in `openspec/changes/pos-mfl-fiscal-console-web/` are uncommitted by rule; report in its `reports/`.
Tasks: 55 ticked, 2 open: 14.3 (`npm run verify` starts Docker, not run) and 14.7 (9 shell tests fail, F-2). All nine areas, the API layer, i18n (es-CL, en), fake API, 24 Playwright specs (listed, 42 tests, not run), READMEs, build and CSP.
Tests (real): Vitest 189 passed, 9 failed (only `app.routes.spec.ts` placeholder tests of the shell); script tests 42 passed; `node --test` fake API and contract checks 21 passed; lint clean; `web:build` and `check:web-build` ok (103.1 kB gzip); `check:i18n`, `check:secrets`, `check:no-key-deps` ok; `openspec validate --strict` valid; glossary `build.py` run (52 changes, 3 in progress).
Ownership: `check:ownership` clean (10 lanes); `check-lane-ownership L14 --base a0a1653`: 110 paths, 0 outside. Lockfiles unchanged, no Docker, no container.
Spec bugs (artifacts fixed first): 74 operations not 73 (24 non-console, not 23; `lookupRegistryKey` is excluded); no error examples in the outbox; 62 distinct error codes; added non-production banner requirement and task 1.10; OpenAPI-reading checks run as `node --test` in `web/e2e`.
Assumptions: banner source is `listLegalEntities` (M12 guard later); one `CONSOLE_ENDPOINTS` token; alert lead time 30 days when null; instance detail has no deliveries summary.
Requests to the orchestrator:
1. F-1 (blocks outbox against real services and P23 specs 15 to 20): `core/config` drops `fiscalConfigBaseUrl` and `outboxBaseUrl`, and `authInterceptor` sends the bearer only to the `apiBaseUrl` and issuer origins. Add both fields to `AppConfig` and both origins to the interceptor, then switch the token factory in `features/_api/endpoints.ts`.
2. F-2: update the 9 tests "/<area> activates its lazy placeholder page" in `web/src/app/app.routes.spec.ts` (assert `[data-title]`, or drop them).
3. F-3: add `cd web/e2e && npm run test:fake` to the `web:test` chain (`web/package.json`).
4. F-4: `check:core-drift` only warned (sibling CC_SUIT_TENANT_ADMIN not found); rerun where it exists.
5. P23: `cd web/e2e && npm install`, start the fake API and the built console, `npx playwright test`.
