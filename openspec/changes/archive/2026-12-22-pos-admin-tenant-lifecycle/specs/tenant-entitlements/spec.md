# Capability: tenant-entitlements

Seed plan `standard-example` (an example sized on 4 stores x 6 terminals = 24 terminals, not a
requirement): `max_stores` 4, `max_terminals` 24, `module.product_master` true, `module.pos` true.

## ADDED Requirements

### Requirement: Entitlements are data defined by a catalogue
The unit SHALL define valid entitlement keys and their types in `entitlement_definition` and SHALL
copy a plan's values into the tenant at creation. No entitlement SHALL be hard-coded in handlers.

#### Scenario: Plan snapshot at creation
- **WHEN** a tenant is created with plan `standard-example`
- **THEN** `GET /platform/tenants/{id}` SHALL show `max_stores` 4, `max_terminals` 24, `module.product_master` true, `module.pos` true and `entitlements_version` 1

#### Scenario: Plan change does not move existing tenants
- **WHEN** the plan `standard-example` value `max_stores` is changed to 6 in the catalogue after a tenant exists
- **THEN** the existing tenant SHALL still show `max_stores` 4

#### Scenario: A new key needs no code change
- **WHEN** a key `module.reports` of type boolean is added to the catalogue by a changeset
- **THEN** an entitlement edit with that key SHALL be accepted without a code change

### Requirement: Edit with optimistic version
The unit SHALL let staff holding `entitlement.edit` change entitlement values with
`expected_version`, SHALL raise `entitlements_version` by exactly 1 per accepted edit and SHALL audit it.

#### Scenario: Accepted edit
- **WHEN** `ana` sets `max_stores` to 5 with `expected_version` 1
- **THEN** the response SHALL be 200 with `entitlements_version` 2, `max_stores` 5 and `max_terminals` 24 unchanged, and an audit record with field name `max_stores`, old 4 and new 5 SHALL exist

#### Scenario: Stale version
- **WHEN** the same edit is sent again with `expected_version` 1
- **THEN** the response SHALL be 409 `VERSION_CONFLICT` and the value SHALL stay 5

#### Scenario: Unknown key
- **WHEN** the body contains `max_warehouses` 3
- **THEN** the response SHALL be 422 `UNKNOWN_ENTITLEMENT` and nothing SHALL change

#### Scenario: Type and range
- **WHEN** `max_stores` is `-1`, `2.5` or `"four"`, or `module.pos` is `"yes"`
- **THEN** the response SHALL be 422 and nothing SHALL change

#### Scenario: Empty edit
- **WHEN** the body has no values
- **THEN** the response SHALL be 422 and the version SHALL not change

#### Scenario: No permission
- **WHEN** a `vendor_auditor` sends an edit
- **THEN** the response SHALL be 403 `FORBIDDEN`

### Requirement: No billing data
The unit SHALL NOT store prices, invoices, usage meters or payment data in 1.0.

#### Scenario: Schema check
- **WHEN** a schema test lists the columns of `plan`, `plan_entitlement` and `tenant_entitlement`
- **THEN** no column name SHALL contain `price`, `amount`, `invoice`, `currency` or `billing`

### Requirement: Entitlements are published and not enforced here
The unit SHALL publish entitlement values in K1 and SHALL NOT enforce store or terminal limits itself.

#### Scenario: Lowering below usage
- **WHEN** `max_stores` is set to 1 for a tenant that the POS unit reports with 3 stores
- **THEN** the edit SHALL be accepted (this unit does not know the usage) and the `tenant-entitlements-changed` event SHALL carry 1
