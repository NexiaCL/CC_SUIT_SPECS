## 0. Setup: create the feature branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/pos-master-prices-web` in `CC_SUIT_MAESTRA` from `qa` before any code change
- [x] 0.2 Run the console and master unit suites before any change and record the counts (Node 22: `~/.nvm/versions/node/v22.22.3/bin`; never run Prettier on all of `src/app`)

## 1. Permission of the first administrator (CC_SUIT_MAESTRA/backend, red first)

- [x] 1.1 Failing tests in `src/auth/permissions.test.ts`: `tenant_admin` has `price.read`, `price.write` and `price.publish` and still has no `cost.*`, `audit.read` or `feed.*`
- [x] 1.2 Map `tenant_admin` in `GRANTED_BY` and update its comment
- [x] 1.3 Failing database test in the price API test: a token with only `tenant_admin` creates a list, adds an entry, publishes it and gets 403 on a cost route

## 2. Models and API services (CC_SUIT_MAESTRA/frontend, red first)

- [x] 2.1 Types in `catalogue/models.ts` for `PriceList`, `PriceListCreate`, `PriceListPatch`, `PriceEntry`, `PriceEntryCreate`, `Assignment`, `AssignmentCreate`, `Segment`, `Override`, `OverrideCreate`, `QuoteRequest` and `Quote`, decimals as strings
- [x] 2.2 Failing specs, then `PriceListsApi` (paged list with country, get, create, `If-Match` patch, retire, publish) and `SegmentsApi`
- [x] 2.3 Failing specs, then `PriceEntriesApi` (list with `presentation_id` and `as_of`, add, versions), `AssignmentsApi` (filters, create, retire with reason), `OverridesApi` (list, add, versions) and `PriceQuoteApi`
- [x] 2.4 Failing spec, then `PriceAccess` (`canRead`, `canWrite`, `canPublish` from the token roles, D5)

## 3. Price lists and their page

- [x] 3.1 Failing form specs, then `price-list-form.ts` (code, name, country, currency, tax mode, validity order) and the create and edit dialogs with the version conflict and Reload
- [x] 3.2 Failing specs, then the Price lists tab (filters, Published or Draft, empty state, read-only note); read `openapi/price.v1.yaml` and the route to settle OQ-PW2
- [x] 3.3 Failing specs, then the publish confirmation (D7) and the retire confirmation
- [x] 3.4 Failing specs, then the page `/prices/lists/:id`: header, entries in force at an instant, filter by presentation

## 4. Entries, history and the picker

- [x] 4.1 Failing specs, then the presentation picker (debounced product search, the presentations of the chosen product, code and name shown, no match, failure)
- [x] 4.2 Failing table tests, then `price-entry-form.ts` (price shape, tier, validity) and the add-price dialog with the new-version explanation
- [x] 4.3 Failing specs, then the history dialog of an entry and of an override

## 5. Assignments, segments, overrides and the quote

- [x] 5.1 Failing specs, then the Segments tab (list, create, retire)
- [x] 5.2 Failing specs, then the Assignments tab (filters, create with scope by type, retire with reason, tenant scope hides the scope field)
- [x] 5.3 Failing table tests, then `override-form.ts` (type, value, percent up to 100, required end and reason) and the Overrides tab with its add dialog
- [x] 5.4 Failing specs, then the Test a price tab (request fields, result with list, entry, override, tax and rounded, no price message, nothing-saved note)

## 6. Navigation, placeholders and i18n

- [x] 6.1 Frame `/prices` with child routes `lists`, `assignments`, `segments`, `overrides`, `test` and `/prices/lists/:id`; Prices moves from `deferred` to `sections`; `DEFERRED_SECTIONS` is removed; update the route and shell specs
- [x] 6.2 Remove `later/` and its route; replace the placeholder block of the product detail with a link to `/prices`; update its spec; remove the price rule of `check-sources` and its test
- [x] 6.3 i18n `es-CL` and `en` for every new key; `npm run check:i18n` and `npm run check:core-drift` stay green

## 7. Verification, release and rollout to qa (each write to AWS needs the authorization of the user)

- [x] 7.1 `npm --prefix frontend run verify` and the master `lint`, `typecheck` and unit suite green
- [x] 7.2 Merge to `qa`, push, follow both pipelines (`maestra` and `catalogue-web`) to the end
- [x] 7.3 Repin `dealer` (D10) with snapshots, re-run the three steps, restore the run
- [ ] 7.4 In `https://catalogue.dealer.nexia.cl` with the user: create a list, add a price, publish, assign it to a store, add an override, test the price

## 8. Mandatory steps

- [x] 8.1 Review and update the existing unit tests of both projects (MANDATORY)
- [x] 8.2 Run the unit tests, verify the database state and write the report in `reports/` (MANDATORY, the agent executes it)
- [ ] 8.3 Manual endpoint testing with curl against `maestra.dealer.nexia.cl` for the price routes with a `tenant_admin` token (MANDATORY, the agent executes it; needs a token from the user)
- [x] 8.4 E2E with Playwright against the local console (`npm run e2e`) for the new flows (MANDATORY, the agent executes it)
- [x] 8.5 Update the technical documentation: `frontend/README.md`, `docs/` of the master and `CLAUDE.md` of the repo where it lists the sections

## 9. Country profile in the release (found while rolling out; artifacts updated first)

- [x] 9.1 Failing tests: every file under `backend/profiles/` passes the loader validation and has a source note; the package of the master holds `dist/profiles/CL-v1.json` (`handlers/package-content.test.ts`)
- [x] 9.2 Move the Chile profile to `backend/profiles/CL-v1.json`, add it to the package patterns and build it into `dist/profiles/`; keep the test fixtures as they are
- [x] 9.3 Merge to `qa`, push, follow the pipeline of `maestra`, repin `dealer` and re-run `maestra-services` (authorized by the user)
- [x] 9.4 Invoke `dealer-qa-profileLoad` with the packaged file and `dryRun` true, then false, and verify that a list can be created for `CL` (authorized by the user)
- [x] 9.5 Document in `docs/` of the master how a country profile is loaded in AWS, and that it is append-only
