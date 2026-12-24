# Unit tests and database verification (tasks 6.1 and 6.2)

Date: 2026-12-15. Node 22.22.3 (`~/.nvm/versions/node/v22.22.3`; the default shell has Node 18, which fails `check-node-major` and the Angular CLI).

## What ran

| Repository | Command | Result |
|---|---|---|
| `CC_SUIT_ADMIN/backend` | `npx jest --selectProjects unit` | 107 suites, 1288 tests, all passed (before the change: 1267) |
| `CC_SUIT_ADMIN/backend` | `npx jest --selectProjects db --runInBand --testPathPattern src/provisioning` | 11 suites, 110 tests, all passed after updating the counts of steps (11 to 12) |
| `CC_SUIT_ADMIN/backend` | `tsc --noEmit`, `eslint src test-support` | clean |
| `CC_SUIT_ADMIN/frontend` | `ng test --no-watch`, `npm run check-i18n` | 39 files, 318 tests passed; 235 i18n keys |
| `CC_SUIT_MAESTRA/backend` | `npm run test:unit` | 130 suites, 1715 passed, 10 skipped |
| `CC_SUIT_MAESTRA/frontend` | `npm test` | 86 script tests, 61 files of unit tests, i18n and drift checks passed |

## Database state

The database tests of ADMIN use the local container `cc-suit-admin-db-1` and reset their own transactional data before and after each suite (`resetTransactionalData`); no table outside the test database was touched. The runs of the tests create 12 `provisioning_step` rows per run (was 11).

## Observations

- `engine.db.test.ts`, `start-run.db.test.ts` and `handlers.db.test.ts` pinned the number of steps and failed until updated; `full-run.db.test.ts` now publishes `catalogue-web` and expects the fourth stack and two site publications.
- `npm run check:build` of the Maestra console fails on a build made with `build:release`, because the page has no policy by design (the same as the tenant admin release); the release build was inspected by the dry run of `publish-catalogue-web-release` (template, site, `index.html` last, no `config.json`).
- The one occurrence of the word `localhost` in the published bundle is the validation rule of `config.json`, not a URL.
