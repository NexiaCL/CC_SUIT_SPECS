## ADDED Requirements

### Requirement: The first administrator of a customer can use the barcode API
The master SHALL grant `barcode.read` and `barcode.write` to the role `tenant_admin`, and SHALL keep `barcode.reassign` with `tenant-owner`. A role that can write SHALL also read.

#### Scenario: tenant_admin registers a barcode
- **WHEN** a user whose only role is `tenant_admin` calls `POST /v1/barcodes`
- **THEN** the call is authorised

#### Scenario: tenant_admin cannot reassign
- **WHEN** a user whose only role is `tenant_admin` registers a code that needs `barcode.reassign`
- **THEN** the master answers 403

#### Scenario: No change for the price and cost permissions
- **WHEN** a user whose only role is `tenant_admin` calls a price or cost route
- **THEN** the answer is as before this change

### Requirement: The console reflects the role without being the authority
The console SHALL show the barcode write controls when the token holds a role that the master maps to `barcode.write`, SHALL show the read-only note for `catalogue-reader`, and SHALL handle a 403 from the API with a clear message even when the controls were shown.

#### Scenario: Controls follow the role
- **WHEN** the token holds `tenant_admin`
- **THEN** the register, create, edit, retire and settings controls are shown

#### Scenario: A 403 after showing the controls
- **WHEN** the API answers 403 to a write
- **THEN** the dialog shows that the role does not allow it and nothing is changed
