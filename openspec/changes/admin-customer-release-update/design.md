## Context

What exists in `CC_SUIT_ADMIN/backend` (read on 2026-12-17, branch `qa` at `2f2bf55`):

- **The run.** `provisioning_run` has `tenant_id` as primary key (one run per tenant, changeset `0019`) and twelve ordered rows in `provisioning_step` (`PROVISIONING_STEP_KEYS` of `src/provisioning/steps.ts`: `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database`, `migrations`, `tenant-admin-api`, `tenant-admin-web`, `maestra-services`, `catalogue-web`, `smoke-checks`, `activate`).
- **The engine** (`src/provisioning/engine.ts`). `claimNextStep` locks the run row and returns nothing when the run is `succeeded` or `failed`; otherwise it claims the first step that is not `succeeded` (reclaiming a `running` one after `stepTimeoutMs + leaseGraceMs`). `recordResult` closes the run as `succeeded` only when the claimed step is the last one (`isLast`, which is `activate`). `activate` runs `completeActivation` (tenant `provisioning` to `active`, `tenant-activated` in the outbox, the first invitation). `retryRun` takes a `failed` run back to `pending`.
- **The worker** (`src/handlers/provisioning-worker.ts`) reads `{"tenant_id"}` from `ccsuite-<env>-provisioning`, calls `advanceRun` once per message and enqueues the next message when the outcome is `advanced`. After three receives a message goes to the DLQ. `provisioningRequeue` (every 5 minutes) re-sends a message for runs `pending` older than a cutoff; it does not look at `running` steps.
- **The release.** `src/provisioning/release-layout.ts`: units `tenant-admin-api`, `maestra`, `web` (required) and `catalogue-web` (optional); pointer `<unit>/latest.json` = `{ "version" }`; manifest `release-manifests/<id>.json` = `{ "versions" }`; `manifestIdOf` = `m-` + 16 hex of sha256 of `unit=version` lines (an optional unit only when named); `isValidReleaseVersion`. `src/provisioning/release-catalogue.ts`: `resolveRelease` (`latest` or a manifest id or one concrete version, with `assertComplete`) and `releaseVersionsOf`. The step `reserve-names` resolves the run's requested version and writes `/ccsuite/<env>/tenants/<alias>/release/version`; every later step reads that pin when it runs (`pinnedRelease` in `stack-steps.ts`, the `migrations` step).
- **The steps.** `tenant-admin-api` and `maestra-services` deploy the service stack of the pinned version and call the idempotent bootstrap function (`seeded` or `present`); `tenant-admin-web` and `catalogue-web` deploy the site stack and publish the site; `migrations` runs Liquibase `update` for both service units against the changelog of the pinned release (only changesets not applied yet; a changed checksum fails with `migration_checksum_mismatch`) and rewrites the bootstrap envelope (same event id); `smoke-checks` probes every endpoint and database.
- **The API.** `GET /platform/tenants/:id/provisioning` (`tenant.provisioning.read`) and `POST .../provisioning/retry` (`tenant.provisioning.retry`, support and security). The `api` function role (`ApiRole` in `serverless.yml`) has no S3 access and reads only `/ccsuite/<env>/db-instances/*/host` in SSM; its responses are bare JSON bodies (no `data` envelope) and errors are `ApiError(status, CODE, message)`.
- **The console.** `frontend/src/app/tenants/provisioning.panel.*` shows the run only while the tenant is `provisioning`, polls every 5 s, and offers "Reintentar desde el paso fallido". An `active` tenant shows no release information at all.

The manual procedure this change replaces is in section 8.5 of `docs/aws-deployment-and-liquibase.md`. The unbuilt change `admin-rerun-provisioning-step` proposes to reopen steps of the succeeded run (with an optional `release` that moves all three units); this change takes a different state model (D1) and overlaps with it (OQ-1).

## Goals / Non-Goals

**Goals:**
- Vendor staff update an existing active customer to newer (or older) versions of its release units from the ADMIN console, with no SQL, S3 or SSM access and no knowledge of the engine.
- Only what changed is redeployed; `activate` is unreachable by construction.
- What the preview shows is what is deployed, or the request is refused.
- One update at a time per customer, safe against double clicks and concurrent staff.
- A failure leaves a recorded, restorable state: the previous pin is known, the update can be retried or rolled back from the screen.
- Every action is audited with actor, tenant, before and after.

**Non-Goals:**
- Pinning a customer so that it is not updated (decision 6; OQ-2).
- Updating many customers at once (fleet rollout), scheduling, or auto-updating on publish.
- Redeploying a unit at the same version (configuration-only changes); that is the purpose of `admin-rerun-provisioning-step` (OQ-1).
- Updating a tenant that is `pending`, `provisioning` or `suspended`.
- Changing the provisioning run, its retry, the release layout, the unit pipelines, or K1 events (a version change is not a lifecycle event).
- An alarm on the provisioning DLQ (separate follow-up, already listed by `tenantadmin-aws-runtime-adapters`).

## Decisions

Decisions taken by the user before this proposal (recorded, not reopened):

- **U1 Scope per unit, default "update all to latest".** Only the steps of units whose version changes run.
- **U2 Only ADMIN staff** trigger it; tenant administrators cannot.
- **U3 Target per unit** is the unit's `latest` pointer by default; an explicit version per unit may be chosen, which also gives rollback.
- **U4 `activate` is never reset or re-run** (it requires `provisioning` and issues a second invitation).
- **U5 Every update is audited** (who, customer, from-manifest, to-manifest, units) and the UI shows status and allows retry like "Reintentar".
- **U6 Customer pinning** ("do not update") is out of scope for v1 (OQ-2).

### D1. A new kind of work, `release_update`, not a re-armed provisioning run

A release update has its own record and its own steps; the provisioning run of the customer stays `succeeded` and untouched.

Why not re-arm the succeeded run (what the manual procedure does, and what `admin-rerun-provisioning-step` proposes):
- The engine's "ignore a `succeeded` run" rule is today the only thing that keeps `activate` from ever being claimed again. Re-arming means the run is claimable, and the safety of `activate` then rests on every code path never setting it to `pending`.
- `recordResult` closes the run only at `isLast` (`activate`), so a re-armed run whose last reopened step is `smoke-checks` stays `running` forever; the engine would need a new closing rule (D5 of the sibling change), which also changes first runs.
- `provisioning_run` is one row per tenant: re-arming overwrites `attempt`, `started_at`, `finished_at` and error fields of the original provisioning, and the original `finished_at` has to be restored by hand today.
- The console shows the provisioning panel only while the tenant is `provisioning`; a re-armed run that fails on an `active` tenant would be invisible, and its "Reintentar" would mean "retry the provisioning".
- There is nowhere to record the from and to manifests and the units, which U5 requires.

A separate record keeps the invariant ("a `succeeded` provisioning run is never claimed again") and makes `activate` unreachable by type and by database constraint (D3). Cost: a second, small engine path (D7) and two tables (D2).

### D2. Data model (changeset `0023-release-update.sql`)

```
release_update (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL,                      -- no FK, like provisioning_run (history outlives the tenant row)
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','running','succeeded','failed')),
  from_release text NOT NULL,                   -- the pin read when the update was requested
  from_versions jsonb NOT NULL,                 -- unit -> version of from_release
  to_release text NOT NULL,                     -- always a manifest id (manifestIdOf(to_versions))
  to_versions jsonb NOT NULL,
  units text[] NOT NULL,                        -- the units whose version changes, non empty
  requested_by uuid NOT NULL,
  requested_at timestamptz NOT NULL,
  started_at timestamptz,
  finished_at timestamptz
);
CREATE UNIQUE INDEX release_update_one_open ON release_update (tenant_id) WHERE status IN ('pending','running');
CREATE INDEX release_update_tenant_requested ON release_update (tenant_id, requested_at DESC);

release_update_step (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  update_id uuid NOT NULL REFERENCES release_update (id),
  step_key text NOT NULL CHECK (step_key IN ('pin-release','migrations','tenant-admin-api','tenant-admin-web',
                                             'maestra-services','catalogue-web','smoke-checks')),
  position integer NOT NULL CHECK (position > 0),
  status, attempt, started_at, finished_at, error_code, error_message   -- as provisioning_step
  UNIQUE (update_id, step_key), UNIQUE (update_id, position)
);
```

RLS enabled and forced, one `FOR ALL` policy for `admin_app_platform`, `GRANT SELECT, INSERT, UPDATE` to it, rollback drops both tables; the same shape as `0019`. Nothing stored is a secret (versions, manifest ids, sanitized errors). Sequelize models `releaseUpdateModel` and `releaseUpdateStepModel` in the database layer next to `provisioning-run.model.ts`. Statements are built by Sequelize with bound parameters; no SQL text is concatenated.

### D3. The plan: which steps run, derived from the changed units

`UPDATE_STEP_KEYS = ['pin-release', 'migrations', 'tenant-admin-api', 'tenant-admin-web', 'maestra-services', 'catalogue-web', 'smoke-checks']`, typed so `activate`, `reserve-names`, `dns-zone`, `certificates`, `kms-key` and `database` cannot be members (`Exclude`), and the `CHECK` of D2 refuses them in the database.

| Changed unit         | Steps added                          |
| -------------------- | ------------------------------------ |
| `tenant-admin-api`   | `migrations`, `tenant-admin-api`     |
| `maestra`            | `migrations`, `maestra-services`     |
| `web`                | `tenant-admin-web`                   |
| `catalogue-web`      | `catalogue-web`                      |
| always               | `pin-release` first, `smoke-checks` last |

Steps are de-duplicated and ordered as in `PROVISIONING_STEP_KEYS` (database before the code that needs it, services before consoles), `pin-release` first. `planUpdate(from, to)` is a pure function; a test enumerates all 15 non-empty unit combinations.

`migrations` is included for a service unit because a new service version may carry changesets; the manual procedure skipped it, which is only safe when the version adds none. Liquibase `update` applies only what is not applied, so it is a no-op for the unit that did not change. For an update the step is wired **without** the bootstrap writer, exactly like the fleet migration (`createUnitMigrator` with no `bootstrap`): the services were seeded at provisioning. Changesets must be backward compatible with the running code of the other unit and of the previous version (expand then contract), as the fleet migration already requires.

### D4. Current, target and preview

- **Current**: the pin `/ccsuite/<env>/tenants/<alias>/release/version` (the value every step reads), expanded with `releaseVersionsOf`. If the latest `succeeded` update's `to_release` differs from it, the preview adds the warning `pin_changed_outside_admin` (someone used the manual procedure).
- **Target**: per unit, `keep` (current version), `latest` (the unit pointer) or an explicit version (`isValidReleaseVersion`). Request body `{ "units"?: { "<unit>": "latest" | "<version>" } }`: absent means every unit `latest` (U1, U3); units not named are kept. An unknown unit is `422 UNKNOWN_UNIT`. An optional unit (`catalogue-web`) whose pointer was never published is kept, with the warning `unit_not_published`.
- `composeTarget(store, current, choices)` (new, in `release-catalogue.ts`) returns the versions, runs the existing `assertComplete` on the units that change, and returns `manifestIdOf(versions)`. It never writes. `assertComplete` is exported unchanged.
- **Preview** `POST /platform/tenants/{id}/release-updates/preview` returns `{ current: { release, versions }, target: { release, versions }, units: [{ unit, current, target, choice, changed }], steps: [...], warnings: [...] }` and changes nothing. POST because the choice is a body; it is documented as side-effect free and audited nowhere.
- **Confirm**: the create request carries `expected_target_release` (the `target.release` the staff member saw). The server recomputes the target in the same request; when it differs (a pipeline moved `latest`, or the pin changed) it answers `409 PREVIEW_STALE` and the console asks for a new preview. What is deployed is what was confirmed.
- **Nothing to do**: when no unit changes, preview returns `steps: []` and create answers `422 NOTHING_TO_UPDATE`.
- Target resolution happens in the API at request time and is stored (`to_versions`, `to_release`); the worker does not re-read `latest`. A publish during the update does not change it.

### D5. The `api` function reads releases, never writes them

The preview and the request need the pin and the release bucket. Choices:
- (chosen) Give `ApiRole` read-only statements: `s3:GetObject` on `<bucket>/release-manifests/*` and on `<bucket>/<unit>/*` for the four units, `s3:ListBucket` on the bucket with an `s3:prefix` condition limited to those prefixes (so a missing key answers `NoSuchKey`, not `AccessDenied`, and `exists` keeps working), and `ssm:GetParameter` on `/ccsuite/<env>/tenants/*/release/version`. No `PutObject`, no `PutParameter`: a config test asserts the absence. Environment `PROVISIONING_RELEASE_BUCKET` is added to `api`. New narrow ports in `AppDeps`: `releaseReader` (`exists`, `readText`) and `pinReader` (`get` of the release parameter only).
- (rejected) Let the worker compute the preview asynchronously: the confirmation would need a round trip through the queue and a second state.
- (rejected) Mirror the pins in the database only: `latest` still lives in S3, and the pin written by the manual procedure would be missed.
The release objects are build output (packages, templates, `layers.json` with layer ARNs); no secret lives in the bucket. Locally, `ADAPTERS=local` gets file adapters (`FileReleaseReader` over a directory, `FileParameterReader` over a JSON file) so the console E2E can run without AWS.

### D6. The request: one transaction, then the queue

`POST /platform/tenants/{id}/release-updates` body `{ units?, expected_target_release }`, permission `tenant.release.update`:
1. Outside the transaction (S3 and SSM are slow and must not run under a row lock): read the pin and compose the target (D4); map `ProvisioningStepError` codes to `422 RELEASE_INVALID`, `422 RELEASE_NOT_FOUND`, `422 RELEASE_INCOMPLETE`, `503 RELEASE_UNAVAILABLE`. When the composed `target.release` differs from `expected_target_release`, answer `409 PREVIEW_STALE`.
2. In one `withPlatform` transaction: lock the tenant row (`findTenant(..., { lock: true })`) and the provisioning run row (`FOR UPDATE`); refuse `404 TENANT_NOT_FOUND` (same answer for a malformed id), `409 TENANT_NOT_ACTIVE`, `409 RUN_NOT_SUCCEEDED` (the provisioning run is missing or not `succeeded`), `409 UPDATE_IN_PROGRESS` with the id of the open update. The pin read in step 1 becomes `from_release`; if it moves before the worker pins, `pin-release` refuses (D8).
3. Insert `release_update` (`pending`) and its planned `release_update_step` rows; record the audit `release_update.requested` with `changes = { release: { old: from_release, new: to_release }, versions: { old: from_versions, new: to_versions }, units: { old: null, new: units } }`.
4. After commit, `queueRun(deps, tenantId)` (unchanged). Answer `202 { update: { id, status, from_release, to_release, units, steps }, provisioning_queue }`. A queue failure does not undo the commit; the sweep (D9) wakes it.

Two clicks or two staff: the tenant row lock serializes them, the second sees the open update and gets `409 UPDATE_IN_PROGRESS`; the partial unique index `release_update_one_open` is the last line, and its violation is mapped to the same `409`. The console disables the button while the request is in flight.

### D7. The engine path for an update

`advanceUpdate(deps, provisioner, tenantId, options)` in `src/provisioning/release-update/engine.ts`, same contract as `advanceRun` (one step per call, returns `advanced | succeeded | failed | skipped`):
- Claim: lock the open update of the tenant (`pending` or `running`, at most one); none means `skipped`. Claim the first step not `succeeded`, with the same lease rule. Audit `release_update.step_started` (system actor).
- Perform: `provisioner.runStep(key, request)` with a step table built from the same factories as the run (`createServiceStackStep`, `createWebStackStep`, `createCatalogueWebStep`, `createSmokeChecksStep`, `createUnitMigrator` without bootstrap) plus `pin-release`. The `StepRequest` gets `releaseVersion = to_release`. `activate` is not in the table and not in the type.
- Record: step `succeeded` or `failed` (sanitized, like the run). The update is `succeeded` when no step is left that is not `succeeded` (the last step is `smoke-checks`, but the rule does not depend on which step is last), `failed` on any failure. Audit `release_update.completed` or `release_update.failed` with `release: { old: from_release, new: to_release }`.
The claim, the lease, `withTimeout`, `describeFailure` and the result writing are the same as the run's; they are extracted into a shared helper parameterized by the two step tables before `advanceUpdate` is written (pattern detection: two copies would drift), with the run's existing tests green before and after the extraction.

**Routing a message.** The message stays `{"tenant_id"}` (a lost or repeated message changes nothing). The worker runtime's `advance(tenantId)` calls `advanceRun`; when it returns `skipped` it calls `advanceUpdate`. An update can exist only when the run is `succeeded` (D6), and `advanceRun` skips a succeeded run, so the two never compete; a `skipped` caused by a held lease on the run cannot co-exist with an open update for the same reason.

### D8. `pin-release`: the only writer of the pin

A new update-only step in the worker: (1) read the current pin; if it is neither `from_release` nor `to_release`, fail `release_pin_moved` (somebody changed it meanwhile; nothing is overwritten); (2) check `manifestIdOf(to_versions) === to_release` and `assertComplete` again (the bucket may have changed since the request); (3) write `release-manifests/<to_release>.json` with `{ "versions": to_versions }` (same key, same text: idempotent); (4) overwrite the pin. A failure in (1)-(3) leaves the previous pin; (4) is a single overwrite. A retry after (4) finds the pin equal to `to_release` and repeats (3)-(4) harmlessly.

### D9. Failure, stranded work, retry and rollback

- **Step failure**: the update is `failed`; the failed step shows its code and message. CloudFormation has rolled back a failed stack, so the customer runs the new versions of the units whose steps succeeded, the old version of the failed unit, and the pin names the target. The panel says so.
- **Retry**: `POST /platform/tenants/{id}/release-updates/{updateId}/retry` (permission `tenant.release.update`) takes a `failed` update back to `pending` under the tenant lock, only when it is the newest update of the tenant and no other update is open (`409 UPDATE_NOT_FAILED`, `409 UPDATE_SUPERSEDED`, `409 UPDATE_IN_PROGRESS`); audits `release_update.retried`; queues the message. The failed step gets the next attempt; succeeded steps are kept.
- **Rollback**: a new update whose explicit target per unit is the `from_versions` of the failed (or any earlier) update. A `failed` update does not block a new one (the unique index covers only `pending` and `running`). The console pre-fills it ("Volver a las versiones anteriores").
- **Lost message**: the update stays `pending`; `requeuePendingRuns` is extended to also wake updates `pending` older than its cutoff.
- **Stranded step** (the ADMIN database was down when a step ended, the message went to the DLQ after three receives, the step stays `running`): the sweep also wakes updates whose current step is `running` with `started_at` older than the lease; the engine then reclaims the step (its existing lease rule) and runs it again, which every step tolerates. No SQL and no DLQ redrive are needed for an update. Runs keep their current behaviour (OQ-5).
- **The worker is down or disabled**: the update waits `pending`; the panel shows it.

### D10. Authorization

One new permission `tenant.release.update`, granted to `support` and `security` (the matrix of `tenant.provisioning.retry`), in `PERMISSIONS`, the `GRANTED` matrix and the frontend copy (the existing test keeps both lists equal). It guards preview, create and retry. `GET .../release` and the update reads use `tenant.provisioning.read` (sales, support, security, vendor auditor). All routes go through `requireStaff`, so a tenant token (including a tenant administrator's) is refused with `401`/`403` (U2). No K6 support grant is involved: the action deploys vendor artifacts and reads no tenant data. A second approver is not required in v1 (OQ-3).

### D11. Audit

Append-only `recordAudit`, in the same transaction as the state change: `release_update.requested` and `release_update.retried` (actor staff, tenant, target `release_update`/id, before and after as in D6), `release_update.step_started`, `.step_succeeded`, `.step_failed` (system, step and attempt, error code only), `release_update.completed` and `release_update.failed` (system, from and to release). The preview is not audited (it changes nothing). The existing audit screen reads them with no change.

### D12. API contract (added to `docs/api.md`)

| Route | Permission | Answer |
| --- | --- | --- |
| `GET /platform/tenants/{id}/release` | `tenant.provisioning.read` | `200 { release, versions, latest: { <unit>: version or null }, open_update_id or null }`; `404`; `503 RELEASE_UNAVAILABLE` |
| `POST /platform/tenants/{id}/release-updates/preview` | `tenant.release.update` | `200 { current, target, units, steps, warnings }`; `422 UNKNOWN_UNIT`, `RELEASE_INVALID`, `RELEASE_NOT_FOUND`, `RELEASE_INCOMPLETE`; `409 TENANT_NOT_ACTIVE`; `503 RELEASE_UNAVAILABLE` |
| `POST /platform/tenants/{id}/release-updates` | `tenant.release.update` | `202 { update, provisioning_queue }`; the 422 above, `422 NOTHING_TO_UPDATE`; `409 TENANT_NOT_ACTIVE`, `RUN_NOT_SUCCEEDED`, `UPDATE_IN_PROGRESS`, `PREVIEW_STALE` |
| `GET /platform/tenants/{id}/release-updates?limit=` | `tenant.provisioning.read` | `200 { updates: [...] }` newest first, `limit` 1..50, default 10 |
| `GET /platform/tenants/{id}/release-updates/{updateId}` | `tenant.provisioning.read` | `200 { update, steps }` (steps like the provisioning read, `label_key` `provisioning.step.<key>`, `pin-release` gets its own label); `404 UPDATE_NOT_FOUND` |
| `POST /platform/tenants/{id}/release-updates/{updateId}/retry` | `tenant.release.update` | `202 { status: "pending", provisioning_queue }`; `409 UPDATE_NOT_FAILED`, `UPDATE_SUPERSEDED`, `UPDATE_IN_PROGRESS` |

Bodies follow the unit's existing convention (bare JSON, snake_case, `ApiError` codes), not the generic `data` envelope of `docs/backend-standards.md`, so the console keeps one error mapper. Ids are validated with `uuidSchema`; bodies with zod. Route events are written with `npm run print:http-api-events`; `serverless-config.test.ts` keeps them equal to the route table.

### D13. The console

In the tenant detail, a "Versiones" panel (`release.panel.*`) for `active` tenants and users with `tenant.provisioning.read`:
- A table per unit: current version, latest published, and (with `tenant.release.update`) a choice: "Mantener", "Última publicada" (default for all), "Versión específica" with a text field.
- "Revisar cambios" calls the preview and shows the units that change (current to target), the steps that will run (the existing step labels), and the warnings. "Confirmar actualización" sends `expected_target_release`; the button is busy and disabled while in flight. `PREVIEW_STALE` re-runs the preview with a message.
- The progress of the open or last update with the step list shared with the provisioning panel (extracted into one component, not copied), polling every 5 s until terminal.
- A failed update shows "Reintentar" and "Volver a las versiones anteriores" (pre-fills explicit versions from `from_versions` and opens the preview) and a note that the pin names the target until it is retried or rolled back.
- The last 10 updates: date, who, units, from and to, status.
Labels in Spanish (`es-CL.json`), code and tests in English, `data-testid` for E2E, standalone OnPush components with signals, HTTP only through `ProvisioningApi`-style services, the existing UI components of ADMIN (ADMIN adopts the Stitch layout in its own change).

## Risks / Trade-offs

- [A new version of a service ships a changeset that breaks the running version of the other unit or a rollback] → `migrations` runs before the stacks and applies only new changesets; changesets must be expand-then-contract; a rollback does not undo changesets (Liquibase rollback is not used on tenant databases), stated in the preview warning `rollback_keeps_schema` when a service unit goes to an explicit version.
- [`latest` moves between preview and confirmation] → `expected_target_release` and `409 PREVIEW_STALE`.
- [Someone uses the manual procedure while an update runs] → `pin-release` fails `release_pin_moved` instead of overwriting; the preview warns `pin_changed_outside_admin`.
- [A failed update leaves mixed versions] → recorded `from_versions`, retry or one-click rollback; the panel explains the state; `smoke-checks` never ran, so nothing claims health.
- [Read access to the release bucket from the internet-facing function] → read-only, prefix-limited, no secret in the bucket; a config test pins the statements and the absence of write actions.
- [Two engines drift] → the shared helper of D7, extracted first with the run's tests unchanged.
- [The worker routes a message to the wrong work] → the run is checked first and an update exists only after the run succeeded; a db test drives both on the same tenant.
- [Fleet migration and an update migrate the same tenant database at once] → Liquibase's changelog lock serializes them; the loser fails with `migration_failed` and is retried.
- [Tenant suspended while an update runs] → the update finishes (stopping halfway is worse); suspension does not touch stacks.
- [Cost] → an update of one web unit is about three steps (pin, stack, smoke checks); no new AWS resource.

## Migration Plan

1. Branch `feature/admin-customer-release-update` from `qa` in `CC_SUIT_ADMIN`; tests first, one task at a time (`tasks.md`).
2. Changeset `0023` (new tables only, no change to existing rows), then backend, then console.
3. Deploy through the pipeline of ADMIN (API, worker and requeue are functions of one stack; the changeset is applied by the pipeline). Each AWS write needs the user's authorization.
4. First use on `dealer` in `qa`: update `web` to `latest` (the Stitch layout), verify the preview, the steps (`pin-release`, `tenant-admin-web`, `smoke-checks`), the audit, the provisioning run unchanged (`succeeded`, original `finished_at`), and `activate` untouched.
5. Rollback of the feature: the previous release of ADMIN; the new tables stay (unused) and the changeset rollback drops them if needed. Rollback of a customer: an update with explicit versions.

## Open Questions

- **OQ-1** `admin-rerun-provisioning-step` (unbuilt) reopens steps of the succeeded run and repins all three units; it conflicts with D1. Recommendation: withdraw its `release` part and either drop it or narrow it to "redeploy a unit at the same version" implemented as a `release_update` with `units` empty and an explicit step, so there is one engine path. Needs the user's decision before either change is built.
  - **As built (2026-12-17):** nothing in `admin-rerun-provisioning-step` was touched. The update engine does not reopen steps of a succeeded run, so the conflict stays as described. **Decided by the user (2026-12-17): do nothing.** `admin-rerun-provisioning-step` is left as it is and is not acted on here.
- **OQ-2** Customer pinning ("do not update", U6): a flag on the tenant that refuses `release_update` creation and, later, excludes the tenant from fleet rollouts. Out of v1.
  - **As built (2026-12-17):** not built, as recommended. There is no flag on the tenant to refuse updates.
- **OQ-3** Should an update in `prod` need a second approver (four eyes, like activation)? Recommendation: not in `qa`; decide before the first `prod` customer.
  - **As built (2026-12-17):** not built: an update needs one staff member with `tenant.release.update`, in `qa` and in any stage. **Decided by the user (2026-12-17): no second approver is needed**, in `qa` or in `prod`.
- **OQ-4** Should the console list the published versions of a unit (needs `s3:ListBucket` with a delimiter over `<unit>/`) instead of a free text field for an explicit version? Recommendation: free text plus the preview's completeness check in v1.
  - **As built (2026-12-17):** free text for an explicit version, plus the completeness check of the preview (`RELEASE_NOT_FOUND`, `RELEASE_INCOMPLETE`), as recommended. `ApiRole` has `s3:ListBucket` limited to the five prefixes, which only makes a missing key answer `NoSuchKey`; the console does not list versions.
- **OQ-5** Should the sweep's handling of a stranded `running` step (D9) also apply to provisioning runs? Recommendation: yes, in a follow-up, since it removes the DLQ procedure of section 8.5 for runs too.
  - **As built (2026-12-17):** not applied to runs. The sweep (`requeue-pending.ts`) takes an optional `lease`; the worker passes it, and it wakes only updates whose step is `running` past the lease. A stranded `running` step of a run still needs the procedure of section 8.5. The follow-up is to drop the option's restriction to updates.
- **OQ-6** Version ordering: should the preview mark a target older than the current one as a rollback? Versions are `YYYYMMDDTHHMMSS-<sha>` by convention, not by rule; recommendation: label by choice ("explicit") only, no ordering, until the format is a contract.
  - **As built (2026-12-17):** no ordering. A unit is labelled by the choice (`keep`, `latest`, `explicit`). The only warning tied to going back is `rollback_keeps_schema`, shown when a service unit (`tenant-admin-api` or `maestra`) goes to an explicit version, whatever its age.
