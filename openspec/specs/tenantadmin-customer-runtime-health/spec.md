# tenantadmin-customer-runtime-health Specification

## Purpose
TBD - created by archiving change tenantadmin-aws-runtime-adapters. Update Purpose after archive.
## Requirements
### Requirement: A deployed customer API answers its health check
The `api` function of a customer stack started with `ADAPTERS=aws` SHALL answer `GET /health` with 200 and no body that names the customer, the database or any configuration, once its environment is resolved from SSM.

#### Scenario: Smoke check after the run
- **WHEN** the step `smoke-checks` of a run calls `https://api.<alias>.<base>/health` after the stacks of the customer exist
- **THEN** it receives 200

#### Scenario: Health does not need the database
- **WHEN** the customer database is unreachable
- **THEN** `/health` still answers 200 and an endpoint that reads the database answers its standard error

### Requirement: An endpoint whose adapter does not exist in AWS fails closed
The device credential verifier and issuer of the nodes are development adapters (keyed by `DEVICE_CREDENTIAL_DEV_KEY`, OQ-K2 and OQ-T2) and a customer does not receive that key. With `ADAPTERS=aws` the device credential adapters SHALL refuse every call with a defined error (`501 NOT_IMPLEMENTED`, no detail), SHALL NOT accept a development credential, and SHALL NOT make the start fail, so the rest of the API serves.

#### Scenario: A node enrols against a customer
- **WHEN** a request reaches an endpoint that needs the device credential
- **THEN** the answer is `501` with code `NOT_IMPLEMENTED` and nothing was issued or accepted

#### Scenario: A development credential
- **WHEN** a credential signed with a development key is presented
- **THEN** it is refused

### Requirement: The K3 relay is off until its delivery is decided
The customer template SHALL keep the schedule rule of `k3Relay` disabled, so no function fails every minute for want of a publisher. The function SHALL stay deployed. With `ADAPTERS=aws` its container SHALL refuse to build, because its publisher and its replay source are files, so an invocation that reaches it fails with a defined error instead of writing to the file system of the Lambda.

#### Scenario: The relay is invoked in AWS
- **WHEN** the `k3Relay` function is invoked with `ADAPTERS=aws`
- **THEN** it fails naming that the relay is not available in the AWS set, and no file is written

#### Scenario: Template of a customer
- **WHEN** the release of the tenant admin API is turned into the template of a customer
- **THEN** the rule of `k3Relay` has `State: DISABLED` and the rule of `enrolmentCleanup` stays `ENABLED`

### Requirement: The key set and the master feed come from the platform and the customer Maestra
With `ADAPTERS=aws` the key set SHALL be read from `KEYSET_URL` (the platform value `keyset-url`), and the master feed SHALL be the HTTP client of the Maestra of the same customer, with its URL and service key resolved from the customer and platform parameters. The service key SHALL be the platform value that Maestra accepts, so the two units of a customer agree.

#### Scenario: Feed of the same customer
- **WHEN** the API of customer `dealer` asks the master feed
- **THEN** it calls the Maestra of `dealer` with the service key of the platform, and no other customer's Maestra

### Requirement: A new customer gets its tenant row before it serves data
The data endpoints of the API answer `TENANT_NOT_PROVISIONED` until the unit holds the row of the customer in `tenant_ref`, which only the K1 event `tenant-activated` creates. The provisioning run leaves that event in SSM (`/ccsuite/<env>/tenants/<alias>/tenantadmin/tenant/bootstrap`); the stack of a customer SHALL therefore have a function `tenantAdminBootstrap` that applies it through the same consumer a K1 event goes through, with the `app` role as its only database role. It SHALL be idempotent, answer `{ outcome }` with `seeded`, `present` or `absent`, and repeat no part of the event, which holds the entitlements of the customer. Its name SHALL differ from the function of Maestra, since function names are unique per account and region and the customer template gives both units the form `<alias>-<environment>-<suffix>`.

#### Scenario: First start of a customer
- **WHEN** `tenantAdminBootstrap` runs for a customer with no row in `tenant_ref` and the event in SSM
- **THEN** the row exists, the answer is `seeded`, and `GET /v1/stores` with a valid token no longer answers `TENANT_NOT_PROVISIONED`

#### Scenario: Run again
- **WHEN** the function runs again for the same customer
- **THEN** the answer is `present` and nothing is written

#### Scenario: The run recorded no event
- **WHEN** there is no `bootstrap` parameter for the customer
- **THEN** the answer is `absent`, and the run fails its step instead of activating a customer that answers `TENANT_NOT_PROVISIONED`

#### Scenario: The names of the two bootstrap functions
- **WHEN** the customer templates of the tenant admin API and of Maestra are built for the same customer
- **THEN** no Lambda function physical name appears in both

