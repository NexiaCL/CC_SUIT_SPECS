## Why

A retry in ADMIN repeats only the step that failed, and it only exists for a run that `failed`. Twice on 2026-12-15 (customer `dealer`) a unit changed after its step had already succeeded: a new tenant admin package for the `/health` fix, and the new `tenantAdminBootstrap` function. Each time the run could not move and the fix had to be done by hand: write a release manifest to S3, overwrite the release parameter in SSM, put the step (and for an `active` customer also the run) back to `pending` with SQL on the ADMIN database, send a message to the queue and, at the end, restore the run to `succeeded`. It needed a database password read from a Lambda configuration, it took an operator who knew the engine, and one slip (resetting `activate`) would have issued a second invitation to a customer that was already active. The user asked for it to be a button (`reports/2026-12-15-dealer-first-run.md` of `tenantadmin-aws-runtime-adapters`, follow-up of the same day).

## What Changes

- **A new action** `POST /platform/tenants/:id/provisioning/steps/:stepKey/rerun` that runs a step of an `active` customer again, with a new permission `tenant.provisioning.rerun` (support and security, like the retry).
- **Only steps that can be repeated.** `tenant-admin-api`, `tenant-admin-web`, `maestra-services` and `smoke-checks`: they deploy stacks or check them, and a stack update with the same inputs changes nothing. The others (`reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database`, `migrations`) create or consume state, and `activate` is never repeatable (it needs the tenant in `provisioning` and sends an invitation). The action refuses them with a clear code.
- **One transaction, then the worker.** The action reopens the chosen step, always reopens `smoke-checks` after it (the verification of what was just deployed), puts the run back to `pending`, audits it, and wakes the worker through the same queue message as a retry.
- **The release can be repinned in the same action.** An optional `release` (`latest` or a concrete version, as the run accepts today) is resolved with the same function that `reserve-names` uses, the manifest is written, and `release/version` is overwritten, so the operator never hand-writes a manifest id.
- **The engine closes the run.** When the last reopened step succeeds and nothing is left to do, the run goes back to `succeeded` with its finish time. Today a run whose last step is not `activate` would stay `running` forever.
- **A button in the tenant screen** of the ADMIN console: for an `active` tenant and a staff member with the permission, each repeatable step gets "Volver a ejecutar", with a confirmation and an optional "usar la última versión publicada".
- **Not changed**: the retry of a failed run, the order and the content of the steps, what a step does when it runs the first time.

## Capabilities

### New Capabilities
- `provisioning-step-rerun`: which steps of an active customer can run again, the conditions, what the action changes, how the release is repinned, how the run is closed, and who may do it.

### Modified Capabilities
<!-- None in openspec/specs: tenant-provisioning-run is still a change delta of tenant-provisioning-automation (not archived). Its requirement "Retry resumes at the failed step" stays; this change adds a second way to run a step again and a rule for closing a run. The parent is annotated in the last group of tasks. -->

## Impact

- Code (`CC_SUIT_ADMIN/backend`): `src/provisioning/engine.ts` (a `rerunStep` next to `retryRun`, and closing the run), `src/provisioning/handlers.ts` (the route), `src/auth/permissions.ts` (the permission and its matrix), `src/provisioning/release-catalogue.ts` (reused), `serverless.yml` (one route event, written with `npm run print:http-api-events`).
- Code (`CC_SUIT_ADMIN/frontend`): `src/app/tenants/` (the api call, the button, its confirmation), `src/app/auth/permissions.ts`.
- AWS: one more route on the ADMIN API; no new resource. The action writes the release manifest and one SSM parameter through the ports the run already has.
- Customers: none to reprovision.
- Not in this change: rerunning the earlier steps (database, migrations), an action for a customer whose run is `running`, the alarm on the dead-letter queue of the provisioning queue (a separate follow-up of the same report).
