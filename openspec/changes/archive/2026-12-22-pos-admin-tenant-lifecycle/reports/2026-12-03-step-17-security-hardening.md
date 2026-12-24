# Step 17: sign-in protection and platform hardening (factory job 024-security-fixes-admin)

Repo `CC_SUIT_ADMIN`, worktree `.factory-worktrees/024-security-fixes-admin/CC_SUIT_ADMIN`, branch `factory/024-security-fixes-admin`.
Source: `factory/jobs/round-1-security-review.md` findings M-4, L-1, L-2, L-3, L-4, L-5, L-7, L-8 (ADMIN parts).
Environment: Node 22.22.3, PostgreSQL 16 (project `job024-admin`, ports 127.0.0.1:55432 and 127.0.0.1:56432), Liquibase 4.29.2, jest `--maxWorkers=2` (unit), `--runInBand` (db).

## Test runs

| Command | Result |
| --- | --- |
| `npx tsc --noEmit`, `npm run lint`, `check:secrets`, `check:changelog`, `check:web-isolation` | clean / ok |
| `npx jest --selectProjects unit --maxWorkers=2` | 53 suites passed, 1 skipped; 609 tests passed, 4 skipped (baseline before the job: 556 passed) |
| `npx jest --selectProjects db --runInBand` (includes isolation harness, migrations, pooler) | 40 suites, 457 tests passed, 702 s |
| `npm --prefix web run verify` | lint, 55 node script tests, Angular unit tests, `check-i18n` (207 keys), `check-core-drift`, build with `apply-csp`, `check-build` (97.3 kB gzip, budget 500 kB): exit 0 |
| `npx playwright test` against the live backend and dev server | 18 passed |
| Chromium loads the production build under the policy (static server) | sign-in page rendered, 0 CSP console messages |

`check-shared-drift.sh` skipped: sibling repositories are not next to the worktree (warning only).

## Manual checks (live dev server, curl)

- Staff: 5 wrong passwords answer `401`, the 6th `429`; the right password during the lock answers `429` with `retry-after: 60` and body `{"error":{"code":"TOO_MANY_ATTEMPTS","message":"Too many attempts, try again later"}}`. After 62 s the right password answers `200`.
- Unknown staff email: `401` x5 then `429`, same body and `retry-after`; `access-control-expose-headers: etag,retry-after,x-correlation-id`.
- Tenant `POST /auth/token` with an unknown alias: `401` x5 then `429`, same body.
- `GET /platform/tenants/%zz`: `400` `INVALID_PATH` with `x-correlation-id`.
- `signin_throttle` rows hold only hashes (checked in the DB test and by `SELECT`).
- Compose: `docker ps` shows `127.0.0.1:55432->5432` and `127.0.0.1:56432->6432`.

## Scenario to test mapping (spec `sign-in-protection`)

| Scenario | Test |
| --- | --- |
| Account locks after the limit | `src/auth/signin-protection.db.test.ts` (staff and tenant), `signin-throttle.db.test.ts` |
| Unknown account behaves like a known one | `signin-protection.db.test.ts` "answers an unknown account exactly like a known one" |
| Concurrent attempts cannot exceed the limit | `signin-throttle.db.test.ts` (50 parallel), `signin-protection.db.test.ts` (30 parallel, hash called 5 times) |
| Source limit, /64 key, no x-forwarded-for | `signin-throttle.db.test.ts`, `source-key.test.ts`, `signin-protection.db.test.ts`, `http-api-adapter.test.ts` |
| Lock expires and grows | `signin-throttle.db.test.ts` (60 s then 120 s, cap) |
| Success resets the account | `signin-throttle.db.test.ts`, `signin-protection.db.test.ts` |
| Tenant alias is part of the key | `signin-throttle.db.test.ts`, `signin-protection.db.test.ts` |
| Lock is audited | `signin-protection.db.test.ts` |
| Wrong issuer, nbf, skew, typ, exp strict | `src/tokens/token-service.test.ts`, `tests/contracts/k2-contract.test.ts` |
| Relay has no unrelated secret, provider env has no secret | `src/handlers/serverless-config.test.ts` |
| Relay runtime needs only its variables | `src/app/local-adapters-guard.test.ts` (`loadRelayConfig`) |
| Factory refuses outside local | `src/app/local-adapters-guard.test.ts`, `src/handlers/runtime.test.ts` |
| Compose ports on loopback | `src/handlers/serverless-config.test.ts` |
| Bad escape gives 400 | `src/http/router.test.ts` |
| Policy generated, unsafe apiBaseUrl, weak policy, no traces | `web/scripts/csp.test.mjs`, `check-build.test.mjs`, `playwright-config.test.mjs` |

## Spec and design changes recorded (AGENTS.md section 7)

New spec `specs/sign-in-protection/spec.md`, design section D14, task group 17. The CSP requirement was narrowed while building: Angular's dev server injects inline scripts, so the policy is added to the production build (meta element and `security-headers.json`) and not to `web/src/index.html`. Screenshots on failure were kept (the password field renders masked); traces are off.

## Order of work notes

The router fix for malformed paths and the compose/serverless configuration tests were written in the same step as the change, not strictly test first. The tests were checked to pass and cover the behaviour.

## Cleanup

Dev server and `ng serve` stopped, `npm run e2e:teardown` run, `.env`, `.local`, `web/dist`, Playwright output removed, `docker compose down -v` run.
