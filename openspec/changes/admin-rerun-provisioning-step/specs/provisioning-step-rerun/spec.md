## ADDED Requirements

### Requirement: A repeatable step of an active customer can be run again
`POST /platform/tenants/:id/provisioning/steps/:stepKey/rerun` SHALL run again one of `tenant-admin-api`, `tenant-admin-web`, `maestra-services` or `smoke-checks` for a tenant whose status is `active` and whose run is `succeeded`. It SHALL answer `202` with the run `pending`, and the worker SHALL be woken through the queue of the provisioning run.

#### Scenario: Rerun the tenant admin API of an active customer
- **WHEN** a user with the permission asks to rerun `tenant-admin-api` of `dealer`, which is `active` with a `succeeded` run
- **THEN** the answer is `202`, the step and `smoke-checks` are `pending`, the run is `pending`, and a message for the tenant is queued

#### Scenario: Rerun smoke-checks only
- **WHEN** the step asked for is `smoke-checks`
- **THEN** only that step is reopened and the run is `pending`

### Requirement: Steps that create state and the activation are refused
The action SHALL refuse `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database`, `migrations`, `activate` and any step key it does not know with `STEP_NOT_RERUNNABLE` (`422`), and SHALL change nothing. No use of the action SHALL set `activate` to `pending`, because `activate` requires the tenant in `provisioning` and would send a second invitation and a second `tenant-activated` event. A step that is added to the run SHALL be refused until it is listed as repeatable.

#### Scenario: The activation
- **WHEN** the step asked for is `activate`
- **THEN** the answer is `422 STEP_NOT_RERUNNABLE` and no row changed

#### Scenario: A step that creates the database
- **WHEN** the step asked for is `database` or `migrations`
- **THEN** the answer is `422 STEP_NOT_RERUNNABLE` and no row changed

### Requirement: Only a finished run of an active tenant is reopened
The action SHALL answer `409 RUN_BUSY` when the run is `pending` or `running`, `409 RUN_NOT_SUCCEEDED` when it is `failed` (a failed run uses the retry), and `409 TENANT_NOT_ACTIVE` when the tenant is not `active`. It SHALL answer `404` when the tenant or its run does not exist. Two simultaneous requests SHALL NOT both reopen the run.

#### Scenario: A run that is running
- **WHEN** a worker holds the run
- **THEN** the answer is `409 RUN_BUSY` and nothing changed

#### Scenario: A failed run
- **WHEN** the run is `failed`
- **THEN** the answer is `409 RUN_NOT_SUCCEEDED` and the message says to use the retry

#### Scenario: A suspended customer
- **WHEN** the tenant is `suspended`
- **THEN** the answer is `409 TENANT_NOT_ACTIVE`

#### Scenario: Two users at once
- **WHEN** two requests arrive for the same tenant at the same time
- **THEN** exactly one reopens the run and the other answers `409 RUN_BUSY`

### Requirement: The release can be repinned in the same action
When the body carries `release`, the action SHALL store it as the version the run asks for, SHALL reopen `reserve-names` so that the worker resolves and pins it again with the function that the first run uses, and the chosen step SHALL read the new pin. The `api` function SHALL NOT write the release manifest or the release parameter itself. A `release` that is not `latest` or a valid concrete version SHALL be refused with `422` and change nothing. Without `release` the pin SHALL stay as it is.

#### Scenario: A newer release for the API
- **WHEN** `tenant-admin-api` is rerun with `release` `latest`
- **THEN** `reserve-names`, `tenant-admin-api` and `smoke-checks` are reopened, and the worker pins the newest complete release before it deploys the API

#### Scenario: No release in the body
- **WHEN** the body has no `release`
- **THEN** `reserve-names` is not reopened and the pin is unchanged

#### Scenario: An invalid release
- **WHEN** `release` is `../x` or empty
- **THEN** the answer is `422` and nothing changed

### Requirement: The run is closed when the work ends
When a step succeeds and no step of the run is left that is not `succeeded`, the engine SHALL set the run to `succeeded` with its finish time and SHALL record the event `provisioning.run_completed`. A first run SHALL behave as before, closing at `activate`, with no second event.

#### Scenario: A rerun ends
- **WHEN** the last reopened step succeeds
- **THEN** the run is `succeeded` and the audit holds `provisioning.run_completed`

#### Scenario: A first run
- **WHEN** `activate` succeeds in a first run
- **THEN** the run is `succeeded` once and `provisioning.run_completed` is not recorded twice

### Requirement: The action needs a permission and is audited
The action SHALL require the permission `tenant.provisioning.rerun`, granted to `support` and `security`, and SHALL record `provisioning.step_rerun` with the actor, the step, the attempt it had and the requested release. The record SHALL hold no secret.

#### Scenario: A user without the permission
- **WHEN** a sales user asks for a rerun
- **THEN** the answer is `403` and nothing changed

#### Scenario: The audit of a rerun
- **WHEN** a rerun is accepted
- **THEN** one `provisioning.step_rerun` event names the actor, the step and the release, in the same transaction as the reopening

### Requirement: The console offers the action only where it applies
The tenant detail SHALL show "Volver a ejecutar" for a repeatable step when the tenant is `active`, the run is `succeeded` and the user has the permission, with a confirmation that names the step and the pinned release and an option to use the latest release that warns that the pin moves for the three units. It SHALL NOT show it for any other step, state or user.

#### Scenario: An active customer and a support user
- **WHEN** a support user opens an active customer
- **THEN** the four repeatable steps show the button and the others do not

#### Scenario: A customer whose run is running
- **WHEN** the run is `running`
- **THEN** no step shows the button
