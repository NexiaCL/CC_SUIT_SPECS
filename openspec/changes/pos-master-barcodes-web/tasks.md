## 0. Setup: create the feature branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/pos-master-barcodes-web` in `CC_SUIT_MAESTRA` from `qa` before any code change
- [x] 0.2 Run the console and master unit suites before any change and record the counts (Node 22: `~/.nvm/versions/node/v22.22.3/bin`)

## 1. Permission of the first administrator (CC_SUIT_MAESTRA/backend, red first)

- [x] 1.1 Failing tests in `src/auth/permissions.test.ts`: `tenant_admin` has `barcode.read` and `barcode.write`, does not have `barcode.reassign`, `price.*`, `cost.*`, `audit.read` or `feed.*`
- [x] 1.2 Map `tenant_admin` in `GRANTED_BY` and update the comment that says it has catalogue permissions only
- [x] 1.3 Failing test in the barcode API test (database project): a token with only `tenant_admin` registers a barcode and gets 403 on a reassignment

## 2. Models and API services (CC_SUIT_MAESTRA/frontend, red first)

- [x] 2.1 Types in `catalogue/models.ts` for `Barcode`, `BarcodeRegister`, `ScalePattern`, `ScalePatternInput`, `PatternOverlap`, `BarcodeSettings`, `ResolutionRequest` and `ResolutionResult`, decimals as strings
- [x] 2.2 Failing specs, then `BarcodesApi` (register with 201 and 200, retire, list by presentation and status), `ScalePatternsApi` (create, list, get, put, retire, overlaps), `BarcodeSettingsApi` and `BarcodeResolutionApi`, with the envelope and the warnings
- [x] 2.3 Failing spec, then a store lookup service over `GET /v1/stores` for the scope select (D7)

## 3. Barcodes of a presentation

- [x] 3.1 Failing specs, then the dialog opened from the presentation row of the product detail: list with the status filter, empty state, read-only note
- [x] 3.2 Failing specs, then the register dialog: fields, store scope, primary, reason when reassigning, 201 and 200, warnings, 409 on the code field, 422 message, 403 message
- [x] 3.3 Failing specs, then the retire dialog with a required reason

## 4. Scale patterns

- [x] 4.1 Failing table tests, then `pattern-layout.ts` (positions inside the length, no overlap, prefix counted) and the digit ruler
- [x] 4.2 Failing specs, then the list tab with filter, empty state and priority order
- [x] 4.3 Failing specs, then the create and edit dialogs, the overlap warnings of a creation and the 422 message
- [x] 4.4 Failing specs, then the retire dialog and the overlaps view with a link to each presentation

## 5. Settings, scan test and navigation

- [x] 5.1 Failing specs, then the settings tab: defaults, sending only changed fields, validation of the days
- [x] 5.2 Failing specs, then the scan test tab: request fields, result per status, quantities as returned, the no-side-effects note
- [x] 5.3 Child routes `patterns`, `settings` and `test` under `/barcodes`, replace the placeholder route, move Barcodes from `deferred` to `sections` in the shell, keep Prices deferred; update the route and shell specs
- [x] 5.4 i18n `es-CL` and `en` for every new key; `npm run check:i18n` and `npm run check:core-drift` stay green

## 6. Verification, release and rollout to qa (each write to AWS needs the authorization of the user)

- [x] 6.1 `npm --prefix frontend run verify` and the master `lint`, `typecheck` and unit suite green
- [x] 6.2 Merge to `qa`, push, follow both pipelines (`maestra` and `catalogue-web`) to the end
- [x] 6.3 Repin `dealer` (D9) with snapshots, run the two steps, restore the run
- [ ] 6.4 In `https://catalogue.dealer.nexia.cl` with the user: register and retire a barcode on a presentation, create a scale pattern, change a setting, test a scan

## 7. Mandatory steps

- [x] 7.1 Review and update the existing unit tests of both projects (MANDATORY)
- [x] 7.2 Run the unit tests, verify the database state and write the report in `reports/` (MANDATORY, the agent executes it)
- [ ] 7.3 Manual endpoint testing with curl against `maestra.dealer.nexia.cl` for the barcode routes with a `tenant_admin` token (MANDATORY, the agent executes it; needs a token from the user)
- [x] 7.4 E2E with Playwright against the local console (`npm run e2e`) for the new flows (MANDATORY, the agent executes it)
- [x] 7.5 Update the technical documentation: `frontend/README.md`, `CLAUDE.md` of the repo where it lists the sections, and `docs/` of the master
