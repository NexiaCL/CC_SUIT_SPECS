# Unit tests, database state and E2E (tasks 7.1, 8.1, 8.2, 8.4)

Date: 2026-12-15. Node 22.22.3. Repository `CC_SUIT_MAESTRA`, branch `feature/pos-master-prices-web` (not merged yet).

## Results

| Scope | Command | Result |
|---|---|---|
| Master, permission | `jest src/auth/permissions` | 18 tests passed (`tenant_admin` has `price.read`, `price.write`, `price.publish`; still none of `cost.*`, `audit.read`, `feed.*`, `barcode.reassign`) |
| Master, API | `jest --selectProjects db --runInBand src/http/pricing` | 3 suites, 18 tests passed, among them: `tenant_admin` creates a list, adds an entry, reads, publishes and gets 403 on `/v1/suppliers` |
| Master, unit suite | `npm run test:unit` | 130 suites, 1716 passed, 10 skipped; `tsc` and `eslint src/auth src/http/pricing` clean |
| Console | `npm run verify` | lint, 86 script tests, 90 files with 915 unit tests, build and `check:build` all green |
| Console, E2E | `npm run e2e` (real handler, fake issuer, seeded local database) | 28 of 29 on the first run, the failure was an ambiguous label of my own spec ("Tienda" also matches "Categoría de impuesto de la tienda"); then `e2e/prices.spec.ts` 4 of 4 |

## Database state

The database tests and the E2E use the local container of this branch (`maestra-feature-pos-master-prices-web-db-1`). The E2E resets and seeds it (`teardown.mjs`, `seed.mjs`) and the API tests clean their own rows. No shared database was touched.

## Findings

- The API does not page entries, overrides or assignments: only lists and segments (OQ-PW2 closed). The table of entries resolves each presentation code with one read, capped at 60.
- The bare word "Tienda" matched two fields in the quote form: the E2E uses `exact: true`.
- The shared base of the barcode services moved to `catalogue/plain-api.ts` so the price services reuse it (pattern detected, one copy).
- The price client rule of `check-sources` and the placeholder page `later/` were removed; Prices is a link in the navigation and the product detail links to it.

## Not done here

Curl against `maestra.dealer.nexia.cl` (task 8.3) needs a token of a `dealer` user; the rollout to qa (tasks 7.2 to 7.4) needs the authorization of the user.

## Rollout to qa for `dealer` (tasks 7.2 and 7.3), authorized by the user on 2026-12-15 ("fusiona")

- `CC_SUIT_MAESTRA` `qa` fast-forwarded to `85225f7f` and pushed. Both pipelines succeeded: `maestra` `20261215T204639-85225f7` and `catalogue-web` `20261215T204654-85225f7`.
- Manifest `m-afd7e99a4f0a9ad3` (tenant-admin-api `20261215T160324-09744b7`, maestra `20261215T204639-85225f7`, web `20261214T235000-1f8f34d`, catalogue-web `20261215T204654-85225f7`) written to `s3://nexia-deploys/release-manifests/` and to `/ccsuite/qa/tenants/dealer/release/version` (it was `m-8ca55aacf866935e`).
- `cc_admin`: snapshot of the 12 steps in the scratchpad, then `maestra-services`, `catalogue-web` and `smoke-checks` and the run set to `pending`, one message to `ccsuite-qa-provisioning`. The three steps succeeded (attempts 7, 4 and 8); the run was left `running` by the engine and restored to `succeeded` with its original `finished_at`. The tenant stayed `active`; `activate` was not touched.
- Checks: `https://catalogue.dealer.nexia.cl/` answers 200 with the new bundle and the i18n of the prices section; the preflights of the four price routes from the console origin return 204 with the origin; `GET /v1/price-lists` without a token answers 401.
- Not done: the use of the section by a real `dealer` user (task 7.4) and curl with a token (8.3).

## The country profile in qa (group 9), authorized by the user on 2026-12-15

Found while the user created the first list in `dealer`: `COUNTRY_PROFILE_NOT_FOUND`. The database of `dealer` had no profile and the loader function read its file from a package that carried none.

- Fix in `CC_SUIT_MAESTRA` (`1fcc46b0`): `backend/profiles/CL-v1.json` (the values of the test fixture, user's choice "tal cual"), `dist/profiles/**` in the package patterns, `profiles/*.json` in the build, a test that validates every shipped profile with the loader schema, the two config tests that pin the patterns, and `docs/aws-runtime.md`. Unit suite: 131 suites, 1721 passed.
- Rollout: pipeline of `maestra` `20261215T210007-1fcc46b`; manifest `m-9025468e72561a24` (only `maestra` changed) in SSM; `maestra-services` and `smoke-checks` re-run (attempts 8 and 9); run restored to `succeeded` with its original `finished_at`.
- Load, with `dealer-qa-profileLoad` and `{"file":"dist/profiles/CL-v1.json"}`: dry run `WOULD_LOAD` (1 profile, 2 categories, 1 rate, no findings, checksum `49d2d7fe...d256`), then `LOADED` with the same counts, and a second call `UNCHANGED`. The tables are append-only.

Open point found here: the categories of the shipped profile are `STANDARD` and `EXEMPT`, while the console hints (`categories.hint.taxCode`, `quote.hint.taxCategory`) and the E2E seed speak of `IVA` and `EXENTO`. The E2E seed renames them on purpose. In `qa` the codes to use are `STANDARD` and `EXEMPT`; aligning the names needs a decision (a profile version 2 or the hints).
