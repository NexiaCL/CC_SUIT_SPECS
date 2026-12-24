# Capability: tenant-lifecycle

Fixed test values: staff `ana` (role `sales`), `ben` (role `support`), `carla` (role `security`).
Example tenant: alias `acme-demo`, display name `Acme Demo`, country `CL`, plan `standard-example`,
first administrator email `owner@acme-demo.example`.

## ADDED Requirements

### Requirement: Tenant record is created pending
The unit SHALL let a staff member holding `tenant.create` create a tenant with alias, display name,
country code, plan code and first-administrator email, and SHALL store it in state `pending` with an
open `activate` change request and a platform audit record, in one transaction.

#### Scenario: Create a tenant
- **WHEN** `ana` posts alias `acme-demo`, display name `Acme Demo`, country `CL`, plan `standard-example` and email `owner@acme-demo.example`
- **THEN** the response SHALL be 201 with status `pending`, `country_profile_version` null and `entitlements_version` 1
- **AND** exactly one `change_request` with action `activate`, status `open` and requester `ana` SHALL exist
- **AND** exactly one audit record with action `tenant.created` SHALL exist

#### Scenario: Duplicate alias
- **WHEN** a second tenant is created with alias `ACME-DEMO`
- **THEN** the response SHALL be 409 `ALIAS_TAKEN` and no row SHALL be added

#### Scenario: Invalid alias or email
- **WHEN** the alias is `A` or `acme demo`, or the email is `owner`
- **THEN** the response SHALL be 422 with the field named and nothing SHALL be stored

#### Scenario: Unknown plan
- **WHEN** the plan code is `gold`
- **THEN** the response SHALL be 422 `UNKNOWN_PLAN`

#### Scenario: A pending tenant is not announced
- **WHEN** the tenant is created
- **THEN** no row SHALL exist in `outbox_event` for it

### Requirement: Activation needs a different second person
A change request SHALL be decided only by a staff member holding `tenant.approve` who is not the
requester, and the tenant SHALL change state only on approval.

#### Scenario: Creator stays pending
- **WHEN** `ana` creates the tenant and no one decides
- **THEN** the tenant SHALL remain `pending` and sign-in for its administrator SHALL be impossible

#### Scenario: Creator cannot approve
- **WHEN** the requester tries to approve their own request (even if the requester also holds `tenant.approve`)
- **THEN** the response SHALL be 403 `SELF_APPROVAL_FORBIDDEN`, the request SHALL stay `open` and an audit record `change_request.self_approval_denied` SHALL exist

#### Scenario: Second approver activates
- **WHEN** `ben` approves the open request of `ana`
- **THEN** the tenant SHALL be `active` with `activated_at` set, the request SHALL be `approved` with decider `ben`, and audit records `change_request.approved` and `tenant.activated` SHALL exist

#### Scenario: Approver without permission
- **WHEN** a `sales` user other than the requester tries to approve
- **THEN** the response SHALL be 403 `FORBIDDEN` and the tenant SHALL stay `pending`

#### Scenario: Rejection keeps the state
- **WHEN** `carla` rejects the request with a reason
- **THEN** the tenant SHALL stay `pending`, the request SHALL be `rejected` and a new `activate` request MAY be opened by `ana`

#### Scenario: Decision is single-shot
- **WHEN** two approvers decide the same request concurrently
- **THEN** exactly one SHALL succeed and the other SHALL receive 409 `REQUEST_ALREADY_DECIDED`, and exactly one `tenant.activated` audit record SHALL exist

#### Scenario: Activation is atomic
- **WHEN** writing the outbox row fails during approval
- **THEN** the tenant SHALL remain `pending`, the request SHALL remain `open` and no audit record of the approval SHALL exist

### Requirement: Suspension and reinstatement use the same rule
Suspending an active tenant and reinstating a suspended tenant SHALL each require a change request by
a staff member with the matching request permission and approval by a different staff member holding
`tenant.approve`.

#### Scenario: Suspend an active tenant
- **WHEN** `ben` requests suspension of an active tenant with reason code `NON_PAYMENT_NOTICE` and `carla` approves
- **THEN** the tenant SHALL be `suspended`, `suspended_at` SHALL be set and audit records SHALL exist

#### Scenario: Reinstate a suspended tenant
- **WHEN** `ben` requests reinstatement and `carla` approves
- **THEN** the tenant SHALL be `active` again

#### Scenario: Invalid transition
- **WHEN** suspension is requested for a `pending` tenant, or reinstatement for an `active` tenant
- **THEN** the response SHALL be 409 `INVALID_TRANSITION` and no request SHALL be created

#### Scenario: One open request per action
- **WHEN** a second `suspend` request is opened while one is `open`
- **THEN** the response SHALL be 409 `REQUEST_ALREADY_OPEN`

#### Scenario: Sales cannot request suspension
- **WHEN** `ana` requests suspension
- **THEN** the response SHALL be 403 `FORBIDDEN`

### Requirement: Tenant states are listed and read by staff
The unit SHALL let staff holding `tenant.read` list tenants (filter by status, page size at most 100)
and read one tenant with its open change requests.

#### Scenario: List by status
- **WHEN** three tenants exist with statuses `pending`, `active`, `active` and the filter is `active`
- **THEN** the response SHALL contain 2 tenants

#### Scenario: Page size limit
- **WHEN** the requested page size is 500
- **THEN** the response SHALL contain at most 100 items or be rejected with 422, never more than 100

#### Scenario: Unknown tenant
- **WHEN** a tenant id does not exist
- **THEN** the response SHALL be 404 `TENANT_NOT_FOUND`
