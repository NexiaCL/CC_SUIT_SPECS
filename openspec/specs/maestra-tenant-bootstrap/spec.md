# maestra-tenant-bootstrap Specification

## Purpose
TBD - created by archiving change maestra-aws-runtime-adapters. Update Purpose after archive.
## Requirements
### Requirement: A dedicated function seeds the tenant partition of a new customer
The stack of a customer SHALL contain one function `tenantBootstrap` that resolves its environment like the other functions, builds the consumer dependencies with the consumer role, reads `/ccsuite/<env>/tenants/<alias>/maestra/tenant/bootstrap` through the SSM reader and applies the `tenant-activated` event with `bootstrapTenant`. It SHALL return the outcome (`seeded`, `present` or `absent`) and SHALL close the pool it opened.

#### Scenario: First invocation for a new customer
- **WHEN** the function runs for a customer whose `tenant_ref` does not exist and whose bootstrap parameter holds a valid `tenant-activated` envelope
- **THEN** `tenant_ref`, the change counter and the partition hooks (units of measure included) exist afterwards and the outcome is `seeded`

#### Scenario: Second invocation
- **WHEN** the function runs again for the same customer
- **THEN** nothing is written and the outcome is `present`

#### Scenario: The run wrote no event
- **WHEN** the bootstrap parameter does not exist
- **THEN** the outcome is `absent` and nothing is written

### Requirement: Only the bootstrap function holds the consumer role
No function of the customer template SHALL have a database credential in its configured environment, and at run time only `tenantBootstrap` SHALL load the secret of the consumer role into its process; `tenantBootstrap` SHALL NOT load the secrets of the app, retention or loader roles (see the requirement of the runtime configuration about the credentials of the own role). The execution roles of the functions are limited to reading the SSM paths of the customer and of the platform; separating the role secrets at IAM level is OQ-MA5.

#### Scenario: The API process
- **WHEN** the `api` starts for a customer
- **THEN** its process has the app credentials and no variable of the consumer role

#### Scenario: The template of a customer
- **WHEN** the template of a customer is generated
- **THEN** no function has a `DB_*` variable in its configured environment

### Requirement: A rejected or malformed bootstrap event stops the invocation without writing
An event that is not valid JSON, is not of type `tenant-activated`, or is rejected by the consumer SHALL make the invocation fail with an error that names the reason and does not repeat the text of the event (it holds the entitlements of the customer). No partial partition SHALL remain.

#### Scenario: Wrong event type
- **WHEN** the parameter holds an event of another type
- **THEN** the invocation fails with "not a tenant-activated event" and no row is written

### Requirement: The provisioning run invokes the bootstrap and treats its failure as a failed step
After the stack of Maestra exists, the executor SHALL invoke `tenantBootstrap` synchronously, SHALL treat the outcomes `seeded` and `present` as success, and SHALL fail the step `maestra-services` for a function error or for the outcome `absent`, so the customer is not activated without a partition. The role of the executor SHALL allow `lambda:InvokeFunction` only on functions named `*-<env>-tenantBootstrap` (a function of a customer stack is named `<alias>-<env>-<suffix>`), and the run SHALL derive the name from that contract.

#### Scenario: Bootstrap fails
- **WHEN** the invocation returns a function error
- **THEN** the step is `failed`, the tenant stays `provisioning` and a retry invokes the function again

#### Scenario: Retry after success
- **WHEN** a retry runs the step for a customer that is already seeded
- **THEN** the step ends successfully with no change to the data

