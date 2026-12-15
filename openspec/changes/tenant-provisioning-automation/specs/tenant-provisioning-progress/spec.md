## ADDED Requirements

### Requirement: Progress API
The system SHALL expose `GET /platform/tenants/{id}/provisioning` to staff with the permission `tenant.provisioning.read`.
The response SHALL contain the run (id, status, attempt, started, finished) and, in order, every step with key, label key,
status (`pending`, `running`, `succeeded`, `failed`), attempt, started, finished, and for a failed step an error code and a
sanitized message.

#### Scenario: Run in progress
- **WHEN** staff read the progress of a tenant whose step `database` is running
- **THEN** the response lists 11 steps, four `succeeded`, `database` `running` and six `pending`

#### Scenario: No run
- **WHEN** staff read the progress of a tenant that has no run
- **THEN** the response is 404

#### Scenario: Permission
- **WHEN** a staff member without `tenant.provisioning.read` calls the endpoint
- **THEN** the response is 403

### Requirement: Retry action
The system SHALL expose `POST /platform/tenants/{id}/provisioning/retry`, permitted only for a run with status `failed`
and for staff with `tenant.provisioning.retry`.

#### Scenario: Retry a running run
- **WHEN** staff call retry on a run that is `running`
- **THEN** the response is 409 and the run is unchanged

### Requirement: Progress screen in the ADMIN console
The ADMIN web console SHALL show on the tenant detail page a stepper with the steps in order, each with its status,
elapsed time and, when failed, the error message and a retry button for permitted staff. While the run is not terminal the
screen SHALL refresh every 5 seconds, and it SHALL stop refreshing when the run is `succeeded` or `failed`.

#### Scenario: Staff follow the deployment
- **WHEN** staff open the detail of a tenant in `provisioning`
- **THEN** the stepper shows the current step as running and updates without a page reload

#### Scenario: Failure shown
- **WHEN** a step fails
- **THEN** the stepper marks it failed, shows the message and shows the retry button only to staff who may retry

#### Scenario: Finished
- **WHEN** the run succeeds
- **THEN** all steps show `succeeded`, polling stops and the tenant status shows `active`

### Requirement: Text and accessibility
Every text of the screen SHALL be a key in `es-CL.json` and `en.json`. Status SHALL be conveyed by text and icon, not by
colour alone, and the stepper SHALL announce status changes to assistive technology.

#### Scenario: i18n check
- **WHEN** the i18n check runs
- **THEN** every provisioning key exists in both languages

### Requirement: Progress does not leak infrastructure secrets
The progress API and the screen SHALL NOT include credentials, tokens, connection strings, account ids or resource ARNs of
other customers.

#### Scenario: Response content
- **WHEN** a progress response is inspected
- **THEN** it contains no password, secret, token or ARN
