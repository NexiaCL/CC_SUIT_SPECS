## ADDED Requirements

### Requirement: Activation starts a provisioning run
When a second staff member approves the `activate` change request of a tenant, the system SHALL set the tenant status to
`provisioning`, create exactly one provisioning run for the tenant with its ordered steps, and enqueue the run. The system
SHALL NOT set the status to `active` or emit `tenant-activated` at approval time.

#### Scenario: Approval starts the run
- **WHEN** staff member B approves the activation request of tenant `comercialcastro` created by staff member A
- **THEN** the tenant status is `provisioning`, one run with status `pending` exists with every step `pending`, and no `tenant-activated` event exists

#### Scenario: Second approval does not duplicate the run
- **WHEN** the same approval is submitted twice
- **THEN** the second call is rejected and the tenant still has exactly one run

### Requirement: Fixed ordered steps
The run SHALL contain the steps `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database`, `migrations`,
`tenant-admin-api`, `tenant-admin-web`, `maestra-services`, `smoke-checks` and `activate`, executed in that order. A step
SHALL start only when every previous step has status `succeeded`.

#### Scenario: Order is enforced
- **WHEN** the step `database` fails
- **THEN** the steps `migrations` to `activate` remain `pending` and the run status is `failed`

### Requirement: Idempotent steps
Every step SHALL check for the resource it creates before creating it, so that running a step again after a partial
success completes it without creating a duplicate or failing on "already exists".

#### Scenario: Retry after partial success
- **WHEN** the step `dns-zone` created the hosted zone but failed before recording the delegation, and is retried
- **THEN** the same hosted zone is reused, the delegation is created, and the step is `succeeded`

### Requirement: Retry from the failed step
Staff with the permission `tenant.provisioning.retry` SHALL be able to retry a failed run. The retry SHALL restart at the
failed step, keep the results of succeeded steps, increase the attempt counter of that step and record an audit entry.

#### Scenario: Retry keeps completed work
- **WHEN** a run failed at `migrations` and staff retry it
- **THEN** `reserve-names` to `database` stay `succeeded`, `migrations` has attempt 2, and the run status is `running`

#### Scenario: Retry without permission
- **WHEN** a staff member without `tenant.provisioning.retry` retries a run
- **THEN** the response is 403 and the run is unchanged

### Requirement: Activation only after success
The step `activate` SHALL run only after `smoke-checks` succeeded. It SHALL set the tenant status to `active`, emit
`tenant-activated` through the outbox and start the first administrator invitation in one transaction.

#### Scenario: Successful run activates
- **WHEN** all steps up to `smoke-checks` have succeeded and `activate` runs
- **THEN** the tenant status is `active`, one `tenant-activated` event is in the outbox and the invitation is created

#### Scenario: Failed run leaves the tenant not active
- **WHEN** the run is `failed`
- **THEN** the tenant status stays `provisioning`, no invitation exists and sign-in for the tenant is refused

### Requirement: Step timeouts and sanitized errors
Each step SHALL have a timeout. On timeout or error the step SHALL be `failed` with an error code and a message that
contains no secret, credential, token or stack trace.

#### Scenario: Certificate validation timeout
- **WHEN** the certificate is not validated within the step timeout
- **THEN** the step is `failed` with code `certificate_validation_timeout` and the message names the pending domain only

### Requirement: Audit of every transition
Every run start, step transition and retry SHALL be written to the platform audit with the run id, step key, attempt and
actor (staff user or `system`).

#### Scenario: Audit trail
- **WHEN** a run completes
- **THEN** the audit holds one entry for the run start, entries for each step start and end, and the activation entry

### Requirement: Feature flag
When `PROVISIONING_ENABLED` is false, approval of an activation request SHALL behave as before this change (the tenant
becomes `active` in the same transaction) and no run SHALL be created. Every deployed stage that provisions customers
(`qa`) SHALL declare the flag as a stage value, set to `true`, on the API function; the default of the stage values is `false`.

#### Scenario: A deployed provisioning stage turns the flag on
- **WHEN** the stage values of a stage that provisions customers are read
- **THEN** `provisioningEnabled` is `true` for that stage and the API function receives it as `PROVISIONING_ENABLED`

#### Scenario: Flag off
- **WHEN** the flag is off and an activation request is approved
- **THEN** the tenant is `active` immediately and no run exists

### Requirement: The worker can write its logs
The executor role SHALL be allowed to write to the log group of every provisioning function of its environment, whatever the casing of the function name (`cc-suit-admin-<env>-provisioningWorker`, `…-provisioningRequeue`), so that a failed step can be diagnosed from the logs.

#### Scenario: The log permission covers the deployed function names
- **WHEN** the log resource of the executor role is matched against `/aws/lambda/cc-suit-admin-qa-provisioningWorker` and `/aws/lambda/cc-suit-admin-qa-provisioningRequeue`
- **THEN** both match and no log group of another environment does

### Requirement: A failed step is diagnosable from the logs
When a step fails, the worker SHALL write to its log the step key, the attempt, the error code and the cause of the failure (limited in length). The cause SHALL NOT be stored in the run, its steps or the audit, and SHALL NOT be shown on the provisioning screen: those keep only the safe code and message.

#### Scenario: A failed step leaves its cause in the log only
- **WHEN** the step `migrations` fails and the underlying error holds the output of Liquibase
- **THEN** the log has one line with the step key, the attempt, the code `migration_failed` and the output, while the step row and the progress API show only the code and `Migrating the unit tenantadmin failed`
