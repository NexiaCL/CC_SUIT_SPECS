## ADDED Requirements

### Requirement: The first administrator of a customer can use the price API
The master SHALL grant `price.read`, `price.write` and `price.publish` to the role `tenant_admin`, and SHALL keep cost, audit and feed permissions out of that role. A role that can write SHALL also read.

#### Scenario: tenant_admin adds and publishes
- **WHEN** a user whose only role is `tenant_admin` creates a price list, adds an entry and publishes the list
- **THEN** the three calls are authorised

#### Scenario: tenant_admin and costs
- **WHEN** a user whose only role is `tenant_admin` calls a cost route
- **THEN** the master answers 403

### Requirement: The console reflects the role without being the authority
The console SHALL show write controls when the token holds a role that the master maps to `price.write`, the Publish control only for a role that maps to `price.publish`, SHALL show a read-only note otherwise, and SHALL handle a 403 with a clear message even when the controls were shown. The Prices section SHALL leave the deferred navigation and the placeholder page and the placeholder of the product detail SHALL be removed.

#### Scenario: Controls follow the role
- **WHEN** the token holds `tenant_admin`
- **THEN** create, edit, add price, assign, override and publish controls are shown

#### Scenario: A reader
- **WHEN** the token holds a role that only reads prices
- **THEN** the tabs show data and no write control

#### Scenario: Navigation
- **WHEN** the console opens
- **THEN** Prices is a link in the navigation and no entry says "coming later"
