# Unit tests, database state and E2E (tasks 6.1, 7.1, 7.2, 7.4)

Date: 2026-12-15. Node 22.22.3. Repository `CC_SUIT_MAESTRA`, branch `feature/pos-master-barcodes-web` (not merged yet).

## Results

| Scope | Command | Result |
|---|---|---|
| Master, permission | `jest src/auth/permissions` | 15 tests passed (`tenant_admin` has `barcode.read` and `barcode.write`, not `barcode.reassign`, price, cost, audit or feed) |
| Master, API | `jest --selectProjects db --runInBand src/http/barcodes/api.db` | 12 passed, among them: `tenant_admin` registers and lists, is refused a reassignment (403 `PERMISSION_DENIED`) and a price route (403) |
| Master, unit suite | `npm run test:unit` | 130 suites, 1716 passed, 10 skipped; `tsc` and `eslint` of the touched folders clean |
| Console | `npm run verify` | lint, 86 script tests, 73 files with 691 unit tests, build and `check:build` all green |
| Console, E2E | `npm run e2e` (real handler, fake issuer, seeded local database) | 23 passed of 25 on the first run; the 2 failures were the data of my own spec (the template units are `unit` and `kg`); then `e2e/barcodes.spec.ts` 4 of 4 passed |

## Database state

The database tests and the E2E run on the local container of this branch (`maestra-feature-pos-master-barcodes-web-db-1`); the E2E resets and seeds it (`teardown.mjs`, `seed.mjs`) and the API tests clean their own rows. No shared database was touched.

## Findings

- The E2E helper read the seed state from `../.local/e2e/` while the seed writes it to `backend/.local/e2e/` (the layout step of 2026-12-11 moved it). Every spec failed on it before this change; fixed in `e2e/support/session.ts`.
- `check-sources` forbade barcode clients ("before their changes are applied"); the rule now covers prices only, with its test.
- The first administrator of `dealer` could not use any barcode route (403); fixed in the master (D6).
- Playwright `getByRole('dialog').last()` points at the dialog underneath when a second dialog is open: the spec uses `app-reason-dialog` and `app-barcode-register-dialog`.

## Not done here

Curl against `maestra.dealer.nexia.cl` (task 7.3) needs a token of a `dealer` user; the rollout to qa (tasks 6.2 to 6.4) needs the authorization of the user.

## Rollout to qa for `dealer` (tasks 6.2 and 6.3), authorized by the user on 2026-12-15

- `CC_SUIT_MAESTRA` `qa` fast-forwarded to `e1e4092b` and pushed. Both pipelines succeeded: `maestra` `20261215T190322-e1e4092` and `catalogue-web` `20261215T190333-e1e4092`.
- Manifest `m-c9f96e6fea36e23d` (tenant-admin-api `20261215T160324-09744b7`, maestra `20261215T190322-e1e4092`, web `20261214T235000-1f8f34d`, catalogue-web `20261215T190333-e1e4092`) written to `s3://nexia-deploys/release-manifests/` and to `/ccsuite/qa/tenants/dealer/release/version` (it was `m-609ff86dc84bab39`).
- `cc_admin`: snapshots of the run and its 12 steps in the scratchpad, then `maestra-services`, `catalogue-web` and `smoke-checks` set to `pending` and the run to `pending`, one message to `ccsuite-qa-provisioning`. The three steps succeeded (attempts 6, 2 and 6); the run was left `running` by the engine and restored to `succeeded` with its original `finished_at`. The tenant stayed `active`; `activate` was not touched.
- Checks: `https://catalogue.dealer.nexia.cl/` answers 200 with the bundle of the new build; the preflight of `/v1/barcode-scale-patterns` from the console origin returns 204 with the origin; the route without a token answers 401.
- Not done: the use of the section by a real `dealer` user (task 6.4) and curl with a token (7.3).
