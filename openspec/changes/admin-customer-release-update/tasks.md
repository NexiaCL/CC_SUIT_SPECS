# Tasks — Update the release units of an existing customer from the ADMIN console

Requirements: `specs/customer-release-update/spec.md`, `specs/customer-release-update-console/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_ADMIN` (agent `cc-admin-agent`), `backend/` and `frontend/`. Node 22: `export PATH=$HOME/.nvm/versions/node/v22.22.3/bin:$PATH` (the shell default is Node 18). Backend unit suite `npm run test:unit` (one file: `npx jest --selectProjects unit --testPathPattern <path>`); database suite `npm run db:up` (if compose hangs pulling images: `bash scripts/compose.sh --profile pooler up -d --pull never --wait`), `npm run db:migrate`, then `npm run test:db` (one file: `npx jest --selectProjects db --runInBand --testPathPattern <path>`). Console: `npm --prefix ../frontend run verify`. Every group starts with a failing test; one task at a time. Reports go to `reports/` of this change (not under `specs/`, whose `**/*.md` are read as specs by `openspec`). Nothing touches AWS before group 17, and every AWS write there needs the user's explicit authorization.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `CC_SUIT_ADMIN`, create `feature/admin-customer-release-update` from `qa` (the pipeline of ADMIN deploys from `qa`) and verify the current branch and a clean tree
- [x] 0.2 With Node 22, run `npm ci` in `backend/` and `frontend/`, start the local database and apply the changelog
- [x] 0.3 Baseline before any change: backend unit and database suites and the console tests; record the counts for the report of group 14

## 1. Database: tables of a release update (red first, database project)

- [x] 1.1 Failing test `src/provisioning/release-update/release-update-tables.db.test.ts`: both tables exist with RLS forced; the platform role inserts, selects and updates; the tenant role reads nothing; a second `pending` or `running` update of one tenant is refused by `release_update_one_open`, a new one after a `failed` or `succeeded` one is accepted; a step key `activate`, `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database` or `unknown` is refused by the check
- [x] 1.2 Write `db/changelog/changes/0023-release-update.sql` (design D2, with `--rollback`), add it to the root changelog, run `npm run check:changelog` and `npm run db:migrate`
- [x] 1.3 Add `releaseUpdateModel` and `releaseUpdateStepModel` to the database layer next to `provisioning-run.model.ts`, rebuild the layer as the repository does, and make 1.1 green

## 2. The plan and the target (red first, unit project)

- [x] 2.1 Failing tests `src/provisioning/release-update/plan.test.ts`: `planUpdate` for all 15 non-empty combinations of changed units (order of design D3, `pin-release` first, `smoke-checks` last, `migrations` at most once); `UPDATE_STEP_KEYS` holds no forbidden key and a `// @ts-expect-error` proves `activate` is not assignable to the update step type
- [x] 2.2 Implement `src/provisioning/release-update/plan.ts`
- [x] 2.3 Failing tests for `composeTarget` in `src/provisioning/release-catalogue.test.ts` with an in-memory store: absent `units` means every unit `latest`; unnamed units are kept; an explicit version; `release_invalid` for `../x`, empty and a slash; `release_incomplete` naming the missing object; an optional unit never published is kept with `unit_not_published`; the id equals `manifestIdOf`; the store is never written
- [x] 2.4 Export `assertComplete` unchanged and implement `composeTarget`; the existing tests of `resolveRelease` stay green

## 3. Read-only release ports of the `api` function (red first)

- [x] 3.1 Failing tests: a `ReleaseReader` (`exists`, `readText`) that `S3ReleaseStore` satisfies; a `PinReader` over SSM that reads only `/ccsuite/<env>/tenants/<alias>/release/version` and refuses any other name
- [x] 3.2 Failing tests for the local adapters `FileReleaseReader` (a directory) and `FileParameterReader` (a JSON file): a missing key gives `undefined`, a key with `..` or an absolute path is refused
- [x] 3.3 Implement the ports and adapters; add `releaseReader` and `pinReader` to `AppDeps`, `compose.ts` (local) and `compose-aws.ts` (bucket from `PROVISIONING_RELEASE_BUCKET`); compose tests green
- [x] 3.4 Failing then passing in `src/handlers/serverless-config.test.ts`: `api` has `PROVISIONING_RELEASE_BUCKET`; `ApiRole` has the read statements of design D5 (prefix-limited `s3:GetObject`, `s3:ListBucket` with `s3:prefix`, `ssm:GetParameter` on the release parameter of tenants) and no `s3:PutObject`, `s3:DeleteObject` or `ssm:PutParameter`; edit `serverless.yml` and the params files of each stage

## 4. Permission (red first)

- [x] 4.1 Failing tests: `tenant.release.update` is in `PERMISSIONS`, granted to `support` and `security` only, and the list in `frontend/src/app/auth/permissions.ts` equals the backend one (the existing comparison test)
- [x] 4.2 Add the permission to `src/auth/permissions.ts` and the frontend copy

## 5. Current release and preview (red first)

- [x] 5.1 Failing tests `src/provisioning/release-update/preview.test.ts`: current versions from the pin (a manifest id and a concrete version), target, per-unit rows, steps, warnings `pin_changed_outside_admin`, `unit_not_published`, `rollback_keeps_schema`; nothing to update gives no steps; errors map to `422 UNKNOWN_UNIT`, `RELEASE_INVALID`, `RELEASE_NOT_FOUND`, `RELEASE_INCOMPLETE` and `503 RELEASE_UNAVAILABLE` with no bucket name in the message
- [x] 5.2 Implement `src/provisioning/release-update/preview.ts`
- [x] 5.3 Failing tests in `src/provisioning/release-update/handlers.db.test.ts`: `GET .../release` (200 for sales, `open_update_id`), `POST .../release-updates/preview` (200 for support, 403 for sales, 409 `TENANT_NOT_ACTIVE`, 404 for a malformed id); after a preview no row, audit entry, object or parameter changed
- [x] 5.4 Implement both handlers and add them to the route table

## 6. Request an update (red first, database project)

- [x] 6.1 Failing tests `src/provisioning/release-update/request-update.db.test.ts`: one `pending` update with its planned steps and one `release_update.requested` audit entry (actor, tenant, from and to release and versions, units) in one transaction; the queue is called after the commit; `TENANT_NOT_ACTIVE`, `RUN_NOT_SUCCEEDED`, `UPDATE_IN_PROGRESS` (with the open id), `PREVIEW_STALE`, `NOTHING_TO_UPDATE` and `404` change nothing
- [x] 6.2 Failing tests: two concurrent requests for one tenant create one update and the other answers `409 UPDATE_IN_PROGRESS`; a unique violation of `release_update_one_open` is mapped to the same answer; a refused queue gives `202` with `provisioning_queue: failed` and the update stays `pending`
- [x] 6.3 Implement `src/provisioning/release-update/request-update.ts` (design D6: S3 and SSM outside the transaction, row locks inside)
- [x] 6.4 Failing then passing handler tests for `POST /platform/tenants/:id/release-updates`: 202 body, 403 for sales, a tenant token refused; implement the route

## 7. One step engine for runs and updates (refactor, behaviour unchanged)

- [x] 7.1 Run `engine.db.test.ts`, `engine-audit.db.test.ts`, `full-run.db.test.ts`, `complete-activation.db.test.ts` and `requeue-pending.db.test.ts` and record them green
- [x] 7.2 Failing unit tests for `src/provisioning/step-engine.ts`: the lease rule, the timeout and the sanitized failure (the cases the engine covers today)
- [x] 7.3 Extract the claim, lease, timeout, failure description and result writing from `engine.ts` into `step-engine.ts`, parameterized by the step tables (design D7); the tests of 7.1 stay green with no edit

## 8. The step `pin-release` and the update step table (red first, unit project)

- [x] 8.1 Failing tests `src/provisioning/steps/pin-release-step.test.ts`: a pin that is neither `from` nor `to` fails `release_pin_moved` and writes nothing; an id that is not `manifestIdOf` of the versions fails `release_invalid`; an incomplete target fails `release_incomplete` and the pin is untouched; the manifest is written before the pin; a second run leaves the same manifest and pin
- [x] 8.2 Implement `src/provisioning/steps/pin-release-step.ts`
- [x] 8.3 Failing tests: the update step table has exactly `UPDATE_STEP_KEYS`; its `migrations` writes no `<unit>/tenant/bootstrap` parameter; `activate` and every key outside the table give `step_not_wired`
- [x] 8.4 Build the update step table from the existing factories in `step-provisioner.ts` and wire it in `compose-worker.ts`

## 9. The update engine and the worker (red first, database project)

- [x] 9.1 Failing tests `src/provisioning/release-update/engine.db.test.ts`: steps run in order; the update is `succeeded` with `finished_at` when no step is left, `failed` with the sanitized error on a failure; the audit holds `step_started`, `step_succeeded` or `step_failed`, and `completed` or `failed`; a `running` step past its lease is reclaimed with the next attempt; no open update gives `skipped`
- [x] 9.2 Failing test: after a full update the provisioning run row and its twelve step rows are identical to a snapshot taken before (status, attempts, times), and `activate` was never claimed
- [x] 9.3 Implement `advanceUpdate` in `src/provisioning/release-update/engine.ts` on top of `step-engine.ts`
- [x] 9.4 Failing tests for the worker runtime: `advance` tries the run first and the update when the run is skipped; the message body is unchanged; `advanced` queues the next message; a db test drives one tenant from a succeeded run through an update
- [x] 9.5 Implement the routing in `compose-worker.ts` (and `provisioning-worker.ts` if its contract changes)

## 10. Retry, reads and the sweep (red first)

- [x] 10.1 Failing db tests: retry takes a `failed` update to `pending`, keeps succeeded steps, audits `release_update.retried` and queues; `UPDATE_NOT_FAILED`, `UPDATE_SUPERSEDED`, `UPDATE_IN_PROGRESS`, `403` for sales; a `failed` update does not block a rollback request
- [x] 10.2 Implement the retry and its route
- [x] 10.3 Failing handler tests: the list (newest first, `limit` 1..50, default 10, the requesting staff member) and one update with its steps (`label_key`), `404 UPDATE_NOT_FOUND` for an id of another tenant
- [x] 10.4 Implement both reads and their routes
- [x] 10.5 Failing db tests in `requeue-pending.db.test.ts`: an update `pending` older than the cutoff and an update whose step is `running` past the lease are woken; fresh ones are not; the behaviour for runs is unchanged
- [x] 10.6 Implement it in `src/provisioning/requeue-pending.ts`
- [x] 10.7 Write the six route events with `npm run print:http-api-events` into `serverless.yml`; `serverless-config.test.ts` green

## 11. The console (red first, `frontend/`)

- [x] 11.1 Failing specs: `release.api.ts` calls the six routes with typed models in `release.models.ts`
- [x] 11.2 Implement the api and the models
- [x] 11.3 Failing spec for a shared step list component extracted from `provisioning.panel.html`; the specs of the provisioning panel stay unchanged and green
- [x] 11.4 Extract the component and use it in the provisioning panel
- [x] 11.5 Failing specs `release.panel.spec.ts`: shown only for `active` tenants and `tenant.provisioning.read`; actions only with `tenant.release.update`; default "Última publicada" for every unit; explicit version; the preview rendering; confirmation sends `expected_target_release` and only once on a double click; `PREVIEW_STALE` shows a new preview; nothing to update; polling every 5 s, stops on a terminal status and on destroy; retry; rollback pre-fill; the last 10 updates
- [x] 11.6 Implement `release.panel.*`, add it to `tenant-detail.page.html` for `active` tenants, add the `es-CL` keys (including `provisioning.step.pin-release` and the error codes), run `npm run check-i18n`
- [x] 11.7 Run `npm --prefix frontend run verify` and record the counts

## 12. Local data for manual and E2E testing

- [x] 12.1 Extend the local seed (`frontend/e2e/support/seed.mjs` and its test) with a release directory (pointers, two versions per unit, manifests, the objects `requiredUnitKeys` checks) and a pin for the seeded active tenant, read by the local adapters of 3.2; document the variables in `docs/dev-environment.md` of ADMIN
- [x] 12.2 Extend `frontend/e2e/support/teardown.mjs` so the local release directory and pin are restored

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [x] 13.1 Review the suites touched by the refactor and the new routes (`engine*.db.test.ts`, `full-run.db.test.ts`, `handlers.db.test.ts`, `serverless-config.test.ts`, the compose tests, the permission tests, `provisioning.panel.spec.ts`, `tenant-detail.page.spec.ts`); change an expectation only where the behaviour changed on purpose (route count, permission list) and list each one in the report
- [x] 13.2 Rebuild the local package (`npm run build`, `npx serverless package --stage local`) and run `tests/scaffold/package-contents.test.ts`

## 14. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 14.1 Capture the local database baseline: counts of `release_update`, `release_update_step`, `provisioning_run`, `provisioning_step` and the audit table, and the rows of the run of the seeded tenant
- [x] 14.2 Run the targeted tests of `src/provisioning/release-update/`, `step-engine`, `pin-release-step`, `release-catalogue` and `requeue-pending`
- [x] 14.3 Run the full backend `npm run verify` (typecheck, lint, secret scan, changelog check, drift check, unit and database suites) and the console `verify`; record totals, runtime and any flaky test
- [x] 14.4 Re-check the baseline of 14.1; restore with `npm run db:reset` and the seed if anything remained (audit rows are append-only and are never deleted through the application roles)
- [x] 14.5 Create `reports/YYYY-MM-DD-step-14-unit-test-and-db-verification.md` with the commands, results, database comparison and cleanup
- [x] 14.6 Mark this group complete only after the tests pass and the report exists

## 15. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 15.1 Start the local backend (`ADAPTERS=local`, the release directory of 12.1), sign in a `support` and a `sales` staff member and a tenant administrator, and record the database baseline
- [x] 15.2 `GET /platform/tenants/{id}/release` as sales (200) and with a malformed id (404)
- [x] 15.3 `POST .../release-updates/preview`: default body, one explicit version, `../x` (422), an unknown unit (422), as sales (403); verify no row or audit entry was added
- [x] 15.4 `POST .../release-updates`: success (202), the same request again (409 `UPDATE_IN_PROGRESS`), a stale `expected_target_release` (409 `PREVIEW_STALE`), nothing to update (422), as sales (403), with the tenant administrator token (refused), for a tenant in `provisioning` (409)
- [x] 15.5 `GET .../release-updates` and `GET .../release-updates/{updateId}`; `POST .../retry` on a `failed` update prepared in the local database (202) and on the `pending` one (409 `UPDATE_NOT_FAILED`)
- [x] 15.6 Restore the database to the baseline (`npm run db:reset` and the seed), verify it, and write every command and answer to `reports/YYYY-MM-DD-step-15-curl-verification.md`

## 16. E2E Testing with Playwright MCP (MANDATORY - AGENT MUST EXECUTE)

- [x] 16.1 Write `frontend/e2e/release-update.spec.ts` (real console, real sign-in, real preview and request against the local backend; the progress of the update scripted in the browser, as `provisioning.spec.ts` does, because the local stage has no worker), with an axe check
- [x] 16.2 Start the backend and the console, run `npm --prefix frontend run e2e` with the variables of `.env.example` exported, and record the result
- [ ] 16.3 With Playwright MCP: open the console, sign in as support, open the seeded active tenant, review and confirm a web update, follow the progress, retry a failed one, request the rollback, and check the history; snapshot each state
- [ ] 16.4 Error scenarios: stale preview, update in progress, a sales user sees no actions, a tenant in `provisioning` shows no panel
- [x] 16.5 Verify that the database matches the screen, restore the environment (teardown, `db:reset`, seed), close the browser, and write `reports/YYYY-MM-DD-step-16-e2e-verification.md`

## 17. QA release and first use (each AWS write needs the user's explicit authorization)

- [ ] 17.1 Merge to `qa`, push, and follow the pipelines of ADMIN (backend with the changeset, and console) to green
- [ ] 17.2 Read-only checks in `qa`: `GET .../release` and the default preview of `dealer` match `s3://nexia-deploys` and its SSM pin
- [ ] 17.3 Update `dealer` `web` to `latest` (the layout of `tenantadmin-stitch-layout`) from the console; verify the steps `pin-release`, `tenant-admin-web`, `smoke-checks`, the audit entries, the provisioning run still `succeeded` with its original `finished_at`, `activate` untouched, and the new layout at `https://admin.dealer.nexia.cl`
- [ ] 17.4 Record it in `reports/YYYY-MM-DD-step-17-qa-first-update.md`

## 18. Update Technical Documentation (MANDATORY)

- [x] 18.1 `CC_SUIT_ADMIN/docs/api.md`: the six routes, bodies, codes and the permission matrix
- [x] 18.2 `docs/aws-deployment-and-liquibase.md` section 8.5 of `CC_SUIT_SPECS`: replace "A fix for a unit whose step already succeeded" with the button and what it does; keep the manual procedure only as the emergency path when ADMIN is down; add that updates left `running` are woken by the sweep
- [x] 18.3 Record the answers to OQ-1 to OQ-6 in `design.md`; act on OQ-1 in `admin-rerun-provisioning-step` only as the user decides
- [x] 18.4 Run `openspec status --change admin-customer-release-update` and `openspec validate admin-customer-release-update`, and keep the artifacts equal to what was built
