# Unit Test & Database Verification Report

**Change:** `saas-platform-foundation`
**Date:** 2026-07-21 (session)
**Path note:** task 11.6 specified `specs/saas-platform-foundation/reports/` — no such directory exists anywhere in the workspace. Written here (`openspec/changes/saas-platform-foundation/reports/`), this change's own directory, consistent with the same "suitspects/docs" path-mismatch resolved for task 10.5.

## Summary

| Repo | Test framework | Suites | Tests | Result |
|---|---|---|---|---|
| `cc_maestra` (`services-api`) | Jest + ts-jest (introduced this change) | 4 | 33 | ✅ all pass |
| `cc_maestra` (`database` layer) | Jest + ts-jest (introduced in section 4) | 1 | 4 | ✅ all pass |
| `cc-auth-service` (`auth-api`) | Jest + ts-jest (introduced in section 5) | 7 | 41 | ✅ all pass |
| `cc-recepcion-mercancia-service` | Jest + ts-jest (introduced in section 4) | 1 | 3 | ✅ all pass |
| `cc-oc-services` | Jest + ts-jest (introduced in section 4) | 1 | 5 | ✅ all pass |
| `cc-mermas-services` | Jest + ts-jest (introduced in section 4) | 1 | 4 | ✅ all pass |
| `cc-front-general` | Jest (existing, `testEnvironment` was never configured) | 1 | 5 | ✅ all pass |

None of these repos had any real test coverage before this change (verified during investigation — every existing spec file across the workspace was `ng new`-generated boilerplate with no real assertions, or a bare `no test specified` stub). "No regressions" therefore means: no prior suite existed to regress against; all coverage listed above is new.

## cc_maestra — `services-api` (task 11.1)

33 tests across 4 files, covering every scenario in the section 2/3 specs:

- **Theming** (`config/theming/theming.test.ts`, 6 tests): missing-tenant 400, unknown-tenant falls back to platform defaults, valid tenant returns saved values, admin-role gate on `PUT`, missing-tenantId 400, persists via `guardarOActualizar`.
- **Auth config** (`config/auth/auth.test.ts`, 7 tests): Keycloak/Google/custom response shapes (never leaking secrets), incomplete-Keycloak-config 400, admin gate, invalid provider value 400.
- **SAP config** (`config/sap/sap.test.ts`, 8 tests): admin gate, non-sensitive-only `GET` response (asserted the encrypted password never appears in the response body), password encrypted via KMS before storage, connection test success/timeout/invalid-credentials, disable clears stored params.
- **Products** (`products/products.test.ts`, 12 tests): pagination, required-field validation, code-uniqueness 409, SAP-disabled create (no SAP call), SAP-enabled create (synced), SAP-enabled create where SAP fails (local save preserved, status `error`), 404 on update-to-missing-product, SAP guard on update, soft-delete (record preserved, marked inactive), batch re-sync admin gate + SAP-not-enabled 400 + per-product outcome reporting.

**Tooling note:** `services-api` had no Jest setup at all. The `database`/`utils` layer packages have an unbuilt `dist/` (their `package.json` `main` points there but it was never compiled), so neither real imports nor plain `moduleNameMapper` worked — resolved using Jest's manual-mock convention for node_modules packages (`__mocks__/database.ts`, `__mocks__/utils.ts`, adjacent to `node_modules/`), which Jest applies automatically with no `jest.mock()` call needed per test file.

## cc-auth-service — `auth-api` (task 11.2)

Login, Google auth, refresh, and the unified authorizer already had coverage from section 5 (24 tests). This session found and fixed a real gap: **password reset and user management had zero tests** despite being built in sections 5 and 9.

Added:
- `passwordReset.test.ts` (9 tests): forgot-password always returns the same generic success regardless of whether the email exists (no user enumeration), reset token has a 1h expiry, reset-password rejects expired/unknown tokens, successful reset clears lockout state (`failedAttempts`, `lockedUntil`) alongside the password hash.
- `users.test.ts` (9 tests): admin-only gate on all three endpoints (invite/list/deactivate), duplicate-email 409, 24h setup-link email on invite, 404 on deactivating a nonexistent user.

Full suite: 7 files, 41 tests, all pass.

## Database Verification (task 11.5)

Previously blocked (see task 1.5) — no local MySQL instance existed in this workspace. Unblocked this session: `docker` was available, so a temporary `mysql:8.0` container was used to apply and verify the change's 5 new Liquibase changesets (`tenant_config`, `users`, `products`, plus two later `ALTER TABLE users` additions for the lockout-window and reset-token columns discovered while building `cc-auth-service`).

Verified via `SHOW CREATE TABLE`: every column, type, primary key, composite unique index (`tenant_id`+`email` on `users`, `tenant_id`+`code` on `products`), and foreign key constraint matches the Sequelize model definitions exactly. A functional smoke test confirmed: JSON column storage/retrieval works, `ENUM` defaults apply correctly, the unique constraint rejects a duplicate `(tenant_id, email)` pair, and the FK constraint rejects an orphaned `tenant_id`. Container was torn down after verification (not committed to the repo).

**Separate finding, not fixed:** the full pre-existing changelog (changesets 1-26, predating this change) fails to apply as-is against MySQL 8.0 — a syntax error surfaces in the legacy `ma_productos` table definition. This is unrelated to this change's own migrations (which have no FK dependency on the legacy tables and were verified in isolation successfully) but means a from-scratch local MySQL 8.0 environment currently can't replay the repo's full migration history. Flagged for the team; out of scope to fix as part of this change.

## Known Gaps Carried Forward (not covered by unit tests, per earlier section notes)

- `cc_maestra`'s ~18 downstream single-tenant integration files (section 4 gap)
- `cc-oc-services`' folio-numbering dependency on SAP being enabled (section 4 gap)
- Mobile app JWT interceptor equivalents — 4 Ionic/Capacitor repos, unexplored (section 8 gap)
- `cc-inventario-front`'s Module Federation pilot config — written but not build-verified (section 10 gap)
