## ADDED Requirements

### Requirement: SAP B1 configuration per tenant
The system SHALL allow a tenant admin to configure SAP B1 connection parameters via the admin panel: Service Layer URL, company database (CompanyDB), username, and password. All fields are required to enable SAP integration. The password SHALL be stored encrypted (KMS).

#### Scenario: Admin saves valid SAP B1 configuration
- **WHEN** a tenant admin submits all four SAP B1 parameters with valid formats
- **THEN** the system stores them encrypted in `tenant_config.sap` and sets `sap.enabled = true`

#### Scenario: Admin saves incomplete SAP B1 configuration
- **WHEN** a tenant admin submits SAP B1 params with one or more fields missing
- **THEN** the system returns HTTP 400 with field-level errors and does NOT set `sap.enabled = true`

#### Scenario: Admin removes SAP B1 configuration
- **WHEN** a tenant admin clicks "Disable SAP integration" and confirms
- **THEN** `sap.enabled` is set to `false` and SAP params are cleared from storage

---

### Requirement: SAP B1 connection test
Before saving the SAP B1 configuration, the admin panel SHALL allow the tenant admin to test the connection. The test SHALL attempt to authenticate with SAP Service Layer and return success or failure with a human-readable message.

#### Scenario: Successful connection test
- **WHEN** the admin clicks "Test Connection" with valid SAP B1 params
- **THEN** the system attempts login to SAP Service Layer and returns "Connection successful" with the SAP system version

#### Scenario: Failed connection test (invalid credentials)
- **WHEN** the admin clicks "Test Connection" with incorrect SAP credentials
- **THEN** the system returns the SAP error message (e.g., "Invalid credentials") without saving the configuration

#### Scenario: Failed connection test (unreachable host)
- **WHEN** the admin clicks "Test Connection" with an unreachable SAP URL
- **THEN** after a 10-second timeout the system returns "Host unreachable" without saving the configuration

---

### Requirement: Conditional SAP execution in backend services
Every backend service that currently sends data to SAP SHALL check `tenant_config.sap.enabled` before executing any SAP integration call. If SAP is not enabled, the service SHALL complete the business operation locally without error.

#### Scenario: SAP enabled — data sent to SAP
- **WHEN** a business operation (e.g., new reception, product update) is processed and `sap.enabled = true`
- **THEN** the service executes the SAP integration call after the local operation succeeds

#### Scenario: SAP disabled — operation completes locally
- **WHEN** a business operation is processed and `sap.enabled = false`
- **THEN** the service completes the local operation, skips all SAP calls, and returns success

#### Scenario: SAP call fails — local operation preserved
- **WHEN** a business operation succeeds locally but the subsequent SAP call fails
- **THEN** the local record is preserved with `sap_status = error`, a CloudWatch error is logged, and the operation response to the caller still indicates success for the business operation

---

### Requirement: SAP status visibility in admin panel
The admin panel SHALL show a SAP B1 integration status widget displaying: enabled/disabled state, date of last successful call, and count of records with `sap_status = error` (with a link to view them).

#### Scenario: SAP enabled with recent activity
- **WHEN** an admin views the SAP configuration panel
- **THEN** the widget shows "Enabled", the timestamp of the last successful SAP call, and the error count

#### Scenario: SAP disabled
- **WHEN** an admin views the SAP configuration panel with SAP disabled
- **THEN** the widget shows "Disabled" and a button to configure and enable SAP

---

### Requirement: Tenant config fetched per Lambda invocation
Each Lambda service SHALL resolve the tenant's SAP configuration at the start of every handler invocation from `cc_maestra` API or cache (warm Lambda, TTL 5 min). It SHALL NOT use hardcoded config files for SAP parameters.

#### Scenario: Config loaded from cache (warm Lambda)
- **WHEN** a Lambda is warm and tenant config was fetched less than 5 minutes ago
- **THEN** the handler uses the cached config without making a network call to cc_maestra

#### Scenario: Config loaded fresh (cold start or cache expired)
- **WHEN** a Lambda starts cold or the cache TTL has expired
- **THEN** the handler fetches tenant config from cc_maestra before processing the business logic
