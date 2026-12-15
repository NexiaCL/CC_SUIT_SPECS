## Context

A run of `CC_SUIT_ADMIN` has eleven ordered steps (`src/provisioning/steps.ts`). The engine (`src/provisioning/engine.ts`) claims the first step that is not `succeeded`, but only when the run itself is not `succeeded` or `failed` (`claimNextStep` returns nothing for those), runs it, and records the result. `retryRun` takes a `failed` run back to `pending`, so the failed step gets the next attempt; it is the only way back, it is the endpoint `POST /platform/tenants/:id/provisioning/retry` with permission `tenant.provisioning.retry` (support, security), and it queues the same message that starts a run (`queueRun`).

A step reads the release it needs when it runs, from the parameter `release/version` that `reserve-names` wrote (`pinnedRelease` in `stack-steps.ts`). So when a unit of a customer changes after its step succeeded, nothing reaches the customer: the run is `succeeded` and the engine ignores it. On 2026-12-15 this was recovered by hand twice for `dealer` (see `tenantadmin-aws-runtime-adapters`, `reports/2026-12-15-dealer-first-run.md`): a manifest written to S3, the parameter overwritten, rows of `provisioning_run` and `provisioning_step` edited with SQL, a message sent to the queue, and the run restored to `succeeded` at the end.

Facts that bound the design. The `api` function of ADMIN has these AWS permissions only: the issuer keys of KMS, read of the database catalogue in SSM, `sqs:SendMessage` to the provisioning queue and `ses:SendEmail`. It cannot write to S3 or overwrite an SSM parameter; the worker can, because the steps do. The `api` function already opens `withPlatform` transactions that update `provisioning_run` and `provisioning_step` (that is how a retry works). The run row already holds `release_version`, the version that was asked for when the run started, and `reserve-names` reads it through the step request.

## Goals / Non-Goals

**Goals:**
- A support or security user can run again a repeatable step of an `active` customer, and optionally move the customer to a newer release, from the ADMIN console, with no SQL and no S3 or SSM access.
- The action cannot repeat `activate`, cannot touch a step that creates or consumes state, and cannot run while a worker holds the run.
- Every use is audited with who, which step and which release.
- A run is `succeeded` again when the work ends, without anybody editing it.

**Non-Goals:**
- Rerunning `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database` or `migrations` by the user. (`reserve-names` is reopened by the action itself to repin; the user does not pick it.)
- Rerunning a step of a run that is `running`, or of a tenant that is not `active`. A `failed` run keeps using the retry.
- Widening the permissions of the `api` function.
- Selecting several steps at once (OQ-1).

## Decisions

### D1. A new action beside the retry, not a change of it
`POST /platform/tenants/:id/provisioning/steps/:stepKey/rerun`, body `{ "release"?: string }`, permission `tenant.provisioning.rerun` (support, security, the matrix of the retry). The retry keeps its meaning ("resume the failed step of a failed run"); mixing the two would make an `active` customer's run look like a failure. Alternatives rejected: a flag on the retry (it would have to accept a run that is not failed, and its audit action name is the contract of the screen), and a script that edits the database (it needs the platform password, which is what hurt on the day).

### D2. Which steps, and why
Repeatable by the user: `tenant-admin-api`, `tenant-admin-web`, `maestra-services`, `smoke-checks`. They deploy a stack (CloudFormation with the same inputs changes nothing, with new inputs updates it) or only check. `maestra-services` and `tenant-admin-api` also call their bootstrap function, which is idempotent (`present` the second time). Refused with `STEP_NOT_RERUNNABLE`: `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database` (create or consume state: names, zones, certificates, a key, roles and secrets), `migrations` (fix forward, never reapply: checksum rules), and `activate`, always, because it requires the tenant in `provisioning`, would fail on an active one and, if it could run, would emit a second `tenant-activated` and a second invitation. The refusal list is in one constant that a test checks against `PROVISIONING_STEP_KEYS`, so a new step is refused until somebody decides.

### D3. The release is repinned by reopening `reserve-names`, not by the API
The `api` function cannot write the manifest or the parameter, and giving it S3 and SSM write would widen the one function that faces the internet and holds the sign-in key. The worker already does it: `reserve-names` resolves the version in the run (`resolveRelease`, which turns `latest` into the manifest of the newest complete version of each unit), writes the manifest, and overwrites `release/version`. That step is idempotent (same names, a parameter overwritten), so when the request carries a `release` the action stores it in `provisioning_run.release_version` and reopens `reserve-names` as well; the worker repins first, then runs the chosen step, then `smoke-checks`. When the body has no `release` the pin stays as it is.

Consequence to state: the pin names the version of all three units. A unit whose step is not reopened keeps running its old stack until its own step runs, and the next retry or rerun of it will pick the new pin. That is the same as today with a hand-written manifest. The screen says so (D7).

### D4. Atomic reopening in one platform transaction
The action locks the run row (`FOR UPDATE`, as `retryRun` does), and checks in the same transaction: the tenant is `active`, the run is `succeeded` (a `failed` one is retried, a `pending` or `running` one answers `RUN_BUSY` with `409`), and the step is repeatable. Then it sets to `pending` the chosen step, `smoke-checks` (if it is not the chosen one), and `reserve-names` when a `release` came; sets `release_version` when it came; sets the run to `pending` with `finished_at` null; and writes the audit event `provisioning.step_rerun` with the actor, the step, the attempt it had and the requested release (a version string, not a secret). After the commit it queues the message with the same `queueRun` the retry uses. If the message is lost the steps stay `pending` and the screen shows a run that is `pending`; a second use answers `RUN_BUSY` until the existing `requeue-pending` mechanism or a worker picks it up.

`activate` is never in that set of rows. A test asserts that no path of the action can set `activate` to `pending`.

### D5. The engine closes the run
Today a run becomes `succeeded` only when the step `activate` finishes (`recordResult` with `isLast`). After a rerun the last step to finish is not `activate`, so the run would stay `running` forever (this is what the hand recovery had to patch). `recordResult` now also checks, after a step succeeds, whether any step is left that is not `succeeded`; when none is, the run becomes `succeeded` with `finished_at` set and one audit event `provisioning.run_completed`. For a first run nothing changes: `activate` is the last and already closes it in its own transaction, so the new check finds the run already closed and does nothing.

### D6. Permission and audit
One new permission, `tenant.provisioning.rerun`, granted to `support` and `security` like the retry, in `PERMISSIONS`, in the matrix and in the frontend copy of the permission list (a test keeps both equal). The audit event is read by the existing audit screen with no change.

### D7. The button
In the tenant detail, for a tenant that is `active` and a user with the permission, each repeatable step has "Volver a ejecutar". A dialog asks for confirmation, shows the step and the release now pinned, and offers "Usar la última versión publicada"; when it is checked, the dialog warns that the pin moves for all three units and only the steps that are rerun are redeployed. The call result sets the screen to `pending` and the existing polling shows the steps as they run. The labels are Spanish like the rest of the console; the code and tests are English.

## Risks / Trade-offs

- [A repeated deploy step breaks a working customer] → a stack update with the same inputs is a no-op; with a new release it is exactly the intended change, and `smoke-checks` always follows it. A failure leaves the run `failed`, which the retry already handles, and CloudFormation rolls back.
- [The pin moves for units whose step is not reopened] → stated in the dialog and in the audit event (the release and the step); OQ-1 considers selecting several steps.
- [Two people press it at once] → the row lock and the `RUN_BUSY` check inside it make the second one fail cleanly.
- [Someone repeats a step that is not safe] → the refusal constant (D2) and the test that no path reopens `activate` or a step of state.
- [The message is lost after the commit] → the steps are `pending`, which is visible; `requeue-pending` exists for a `pending` run.
- [The engine change closes a run too early] → it closes only when every step is `succeeded`, in the same transaction as the last result; tested with a first run, a retry, and a rerun.

## Migration Plan

1. Branch from `qa` in `CC_SUIT_ADMIN`; tests first, one task at a time (see `tasks.md`).
2. Backend first (engine, action, permission, route), then the console. The route is added with `npm run print:http-api-events`, and the config test keeps `serverless.yml` equal to the route table.
3. Deploy through the pipeline of ADMIN (the API and the worker are both functions of that stack).
4. Use it on `dealer` once, for `smoke-checks` (no release change), and check the audit trail and that the run ends `succeeded`.
5. Rollback: the previous release of ADMIN; a rerun that already ran leaves only audited, normal step results.

## Open Questions

- **OQ-1**: Should the action accept several steps (`steps: [...]`) so that a new release can be applied to all deploy steps at once? Recommendation: not now; one step per use, the dialog explains the pin.
- **OQ-2**: Should a `suspended` tenant be allowed? Recommendation: no; reinstating it comes first.
- **OQ-3**: Is `maestra-services` safe to repeat while Maestra holds data? A stack update of the same template only replaces code and configuration, and its bootstrap is idempotent; confirm with one real rerun on `dealer` before the console shows it for every customer.
