# Tasks — Run a step of an active customer again from the ADMIN console

Requirements: `specs/provisioning-step-rerun/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_ADMIN` (agent `cc-admin-agent`), `backend/` and `frontend/`, Node 22 (`~/.nvm/versions/node/v22*/bin`). Every group starts with a failing test. Backend unit suite: `npm run test:unit`; database suite: `npm run db:up` then `npm run test:db`. `tests/scaffold/package-contents.test.ts` needs a fresh local package (`npm run build` and `npx serverless package --stage local`).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Create `feature/admin-rerun-provisioning-step` in `CC_SUIT_ADMIN` from `qa`; the pipeline of ADMIN deploys from `qa`, so the work is merged to `qa` when green
- [ ] 0.2 Run the backend unit suite and the database suite before any change and record the counts (last known 2026-12-15: unit 107 suites, 1267 tests with a fresh local package)

## 1. The engine closes the run (red first, database project)

- [ ] 1.1 Failing tests in `src/provisioning/engine.db.test.ts`: after a rerun whose last step is not `activate`, the run is `succeeded` with a finish time and the audit holds one `provisioning.run_completed`; a first run still closes once at `activate` with no `provisioning.run_completed`; a retry of a failed run is unchanged
- [ ] 1.2 Implement the check in `recordResult` (design D5): when a step succeeds and no step is left that is not `succeeded`, close the run in the same transaction

## 2. The operation (red first, database project)

- [ ] 2.1 Failing tests in `src/provisioning/rerun-step.db.test.ts`: reopening `tenant-admin-api` sets it, `smoke-checks` and the run to `pending` (finish time cleared) and writes one `provisioning.step_rerun` with the actor, the step, the attempt and the release; `smoke-checks` alone reopens only itself; `activate` and every step that creates state are refused with `STEP_NOT_RERUNNABLE` and no row changes; no path sets `activate` to `pending`; a run `pending` or `running` gives `RUN_BUSY`, a `failed` run `RUN_NOT_SUCCEEDED`, a tenant that is not `active` `TENANT_NOT_ACTIVE`; two concurrent calls reopen once; an unknown tenant or run gives `404`
- [ ] 2.2 Failing test: the refusal constant covers every key of `PROVISIONING_STEP_KEYS` exactly once as repeatable or refused, so a new step has to be decided
- [ ] 2.3 Implement `rerunStep` next to `retryRun` in `src/provisioning/engine.ts` with the lock and the checks in one platform transaction (design D2, D4)

## 3. The release (red first)

- [ ] 3.1 Failing tests: with `release` the run's `release_version` is stored and `reserve-names` is reopened together with the chosen step and `smoke-checks`; without it `reserve-names` stays `succeeded` and the run's version is unchanged; `../x`, an empty string and a version with a slash are refused with `422` and change nothing; the `api` function wiring has no port that writes S3 or SSM
- [ ] 3.2 Implement it in `rerunStep`; reuse `isValidReleaseVersion` of `release-layout.ts`
- [ ] 3.3 Failing then passing in `src/provisioning/steps/reserve-names-step.test.ts`: a second run of the step with a new requested version overwrites the pinned release and the manifest and keeps the three names

## 4. Permission and route (red first)

- [ ] 4.1 Failing tests: `tenant.provisioning.rerun` is in `PERMISSIONS`, granted to `support` and `security` only, and the frontend list in `src/app/auth/permissions.ts` equals it (the existing test that compares the two)
- [ ] 4.2 Failing tests in `src/provisioning/handlers.test.ts`: `POST /platform/tenants/:id/provisioning/steps/:stepKey/rerun` answers `202` with the run `pending` and queues one message, `403` without the permission, and the codes of the spec for the refusals; the response holds no secret
- [ ] 4.3 Implement the handler and the route in `src/provisioning/handlers.ts`; add the route event to `serverless.yml` with `npm run print:http-api-events`; run `serverless-config.test.ts`

## 5. The console (red first, `frontend/`)

- [ ] 5.1 Failing tests: `provisioning.api.ts` calls the new route with the step and the optional release; the tenant detail shows "Volver a ejecutar" only for the four repeatable steps, only when the tenant is `active`, the run is `succeeded` and the user has the permission, and never for `activate`
- [ ] 5.2 Failing tests: the dialog names the step and the pinned release, offers "Usar la última versión publicada" with the warning that the pin moves for the three units, sends no `release` unless it is checked, and after a `202` shows the run as pending and keeps polling
- [ ] 5.3 Implement the api call, the button and the dialog; run `npm --prefix frontend run verify` and record the counts

## 6. Verify and release

- [ ] 6.1 Run the backend unit and database suites, `tsc`, `eslint` and `prettier --check` on the files touched; record the counts
- [ ] 6.2 Merge to `qa`, push and follow the pipelines of ADMIN (back and front) to the end (each write to AWS needs the authorization of the user)
- [ ] 6.3 Use it once on `dealer`, `smoke-checks` only and no release change: check that the run ends `succeeded`, that the audit holds `provisioning.step_rerun` and `provisioning.run_completed`, and that `activate` was not touched; record it in `reports/`
- [ ] 6.4 Answer OQ-3 with one rerun of `maestra-services` on `dealer` (its bootstrap answers `present`), and record it

## 7. Documentation and the parent change

- [ ] 7.1 Replace the section "A fix for a unit whose step already succeeded" of section 8.5 of `docs/aws-deployment-and-liquibase.md` with how to use the button and what it does; keep the manual procedure only as the emergency path when ADMIN itself is down
- [ ] 7.2 In `tenant-provisioning-automation`: annotate the retry requirement with the rerun, and note in the report of `tenantadmin-aws-runtime-adapters` that its follow-up about the missing action is done
- [ ] 7.3 Run `openspec status --change admin-rerun-provisioning-step` and `openspec validate`, and keep the artifacts equal to what was built
