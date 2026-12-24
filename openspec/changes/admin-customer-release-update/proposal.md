## Why

The unit pipelines publish new versions of `tenant-admin-api`, `maestra`, `web` and `catalogue-web` to `s3://nexia-deploys`, but a customer that is already `active` only receives them through a manual procedure: compose a manifest and upload it to `release-manifests/<id>.json`, overwrite `/ccsuite/<env>/tenants/<alias>/release/version` in SSM, set the affected `provisioning_step` rows and the run back to `pending` with SQL, send one message to the provisioning queue, and restore the run to `succeeded` with its original `finished_at` at the end. It was done six times for `dealer` on 2026-12-15 (memory `qa-release-and-platform-state`, `catalogue-console-customer-deploy-state`; section 8.5 of `docs/aws-deployment-and-liquibase.md`). It needs a database password, an operator who knows the engine, and one slip (resetting `activate`) sends a second invitation to an active customer. The new TENANT_ADMIN web layout (`tenantadmin-stitch-layout`) must now reach the existing customers, and every later release will need the same. Vendor staff need a button.

## What Changes

- **A release update of a customer** is a new kind of work in `CC_SUIT_ADMIN`, separate from the provisioning run: its own record (`release_update`) and its own steps (`release_update_step`), executed by the existing worker. The provisioning run of an active customer is never reopened, so `activate` can never run again.
- **Per unit, default "everything to latest".** For each release unit the staff member keeps the current version, takes the `latest` pointer of the unit, or names an explicit version (which also gives rollback). Only the steps of units whose version changes are executed: `migrations` for a service unit, the stack step of each changed unit, always preceded by a new step `pin-release` and followed by `smoke-checks`.
- **Preview before acting.** A side-effect free preview returns the current and the target version of each unit, the target manifest id, the steps that will run and warnings. The update must name the target manifest id it confirms; if `latest` moved in between, it is refused as stale.
- **New API in ADMIN**: `GET /platform/tenants/{id}/release`, `POST /platform/tenants/{id}/release-updates/preview`, `POST /platform/tenants/{id}/release-updates`, `GET /platform/tenants/{id}/release-updates`, `GET /platform/tenants/{id}/release-updates/{updateId}`, `POST /platform/tenants/{id}/release-updates/{updateId}/retry`.
- **One update at a time.** Refused while the customer has an update `pending` or `running`, while its provisioning run is not `succeeded`, or when the tenant is not `active`; a double click creates one update (row locks plus a partial unique index).
- **Failure handling.** The pin is written only after the target release is checked complete, so a failed `pin-release` leaves the previous pin. A failed later step keeps the update `failed` with its `from` release recorded: staff retry it from the failed step or start a rollback update to the previous versions. The requeue sweep also wakes updates left `pending` or stranded `running` past their lease, so a lost message or a DLQ'd one does not need SQL.
- **Authorization and audit.** New permission `tenant.release.update` (support, security); reads use `tenant.provisioning.read`. Tenant administrators cannot reach these routes. Every request, retry and outcome is audited with the actor, the tenant, the from and to manifest and versions, and the units.
- **The `api` function gains read-only access** to the release pointers, manifests and unit objects in the release bucket and to the release parameter of each tenant, so the preview reads exactly what the worker will deploy. It gains no write permission.
- **A "Versiones" panel** in the tenant detail of the ADMIN console for active customers: current and latest versions per unit, the per-unit choice, the preview, the confirmation, the progress with polling, "Reintentar" for a failed update, "Volver a las versiones anteriores", and the last updates.
- **Not changed**: the provisioning run, its retry, its 12 steps and what a step does the first time; the release layout and `manifestIdOf`; the unit pipelines.

## Capabilities

### New Capabilities
- `customer-release-update`: how vendor staff update the release units of an active customer: the current release, the preview, the update request and its conditions, the steps chosen from the changed units, the pin, the execution by the worker, failure, retry and rollback, concurrency, authorization and audit.
- `customer-release-update-console`: the "Versiones" panel of the ADMIN console that offers the preview, the update, its progress, retry and rollback.

### Modified Capabilities
<!-- None in openspec/specs (empty). tenant-provisioning-run and tenant-provisioning-progress are still change deltas of tenant-provisioning-automation (not archived); their requirements are not changed: this change adds a separate kind of work and leaves the run alone. The overlap with the unbuilt change admin-rerun-provisioning-step is an open question (OQ-1 of design.md). -->

## Impact

- Code (`CC_SUIT_ADMIN/backend`): new `src/provisioning/release-update/` (plan, preview, request, engine, steps), `src/provisioning/release-catalogue.ts` (export the completeness check, add the composition of a per-unit target), a new step `pin-release`, `src/provisioning/requeue-pending.ts`, `src/handlers/provisioning-worker.ts` and `src/app/compose-worker.ts` (route a message to the run or to the update), `src/app/compose.ts`, `compose-aws.ts` and `deps.ts` (read-only release ports for the `api` function, local file adapters), `src/auth/permissions.ts`, models in the database layer, `serverless.yml` (routes, environment, `ApiRole` read statements), `docs/api.md`.
- Database: Liquibase changeset `0023-release-update.sql` (two tables, partial unique index, RLS, grants to `admin_app_platform`).
- Code (`CC_SUIT_ADMIN/frontend`): `src/app/tenants/` (api, models, the panel, a shared step list), `src/app/auth/permissions.ts`, `src/assets/i18n/es-CL.json`, `e2e/release-update.spec.ts`.
- AWS: six routes on the ADMIN HTTP API, read-only statements on `ApiRole`, one environment variable. No new resource. Deployed by the pipeline of ADMIN.
- Docs: section 8.5 of `docs/aws-deployment-and-liquibase.md` (the button replaces the manual procedure, which stays only as the emergency path when ADMIN is down).
- Customers: none to reprovision. `dealer` is the first to be updated with it.
