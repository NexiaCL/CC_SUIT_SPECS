# Capability: price-overrides

A price override is the minimal promotion data of Phase 1: a time-boxed change of the base price. It is not a promotion campaign (no campaign, rule or coupon tables, Part B section 16.2). Data from B9.2: O1 tenant scope, 10 percent off, min 1, priority 50, reason `WEEKEND`; O2 store A, fixed price 1,500, min 1, priority 10, reason `STORE_A_PROMO`; both from 2026-12-05T00:00:00Z to 2026-12-07T00:00:00Z (exclusive end, design D14). Illustrative.

## ADDED Requirements

### Requirement: Add an override version
The master SHALL let an authorised user add an override version with `scope_type` and `scope_id`, optional `price_list_id`, `presentation_id`, `override_type` (`FIXED_PRICE`, `PERCENT_OFF`, `AMOUNT_OFF`), `value`, `min_quantity` (default 1), `valid_from`, `valid_to` (required), `priority`, `reason_code` (required), optional `source_ref` and `is_active`. The first version creates `override_key` with `version_no` 1.

#### Scenario: Tenant percent override
- **WHEN** a user adds O1 (tenant scope, `PERCENT_OFF` 10, priority 50, reason `WEEKEND`)
- **THEN** the master SHALL answer 201 with `version_no` 1

#### Scenario: Store fixed price override
- **WHEN** a user adds O2 for store A (`FIXED_PRICE` 1,500, priority 10)
- **THEN** the master SHALL answer 201

#### Scenario: An override always ends (V9)
- **WHEN** `valid_to` is missing, or not after `valid_from`
- **THEN** the master SHALL answer 422 `OVERRIDE_END_REQUIRED` or `OVERRIDE_PERIOD_INVALID`

#### Scenario: Reason is required
- **WHEN** `reason_code` is missing
- **THEN** the master SHALL answer 422

#### Scenario: Value ranges
- **WHEN** `value` is negative, or `PERCENT_OFF` is above 100
- **THEN** the master SHALL answer 422 `OVERRIDE_VALUE_INVALID`

#### Scenario: Scope existence
- **WHEN** the scope is a store not in `store_ref`, or a segment that does not exist
- **THEN** the master SHALL answer 422 `STORE_NOT_FOUND` or `SEGMENT_NOT_FOUND`

#### Scenario: Optional list restriction
- **WHEN** `price_list_id` is set to `PL-STOREB`
- **THEN** the override SHALL apply only when `PL-STOREB` is the chosen list (see `price-resolution`)

### Requirement: Overrides are append-only and versioned
Override rows SHALL never be updated or deleted. A change, correction or withdrawal SHALL be a new version with `version_no` increased by 1 for the same `override_key`, and `is_active` false SHALL withdraw it.

#### Scenario: Shorten an override
- **WHEN** a user adds version 2 of O1 with an earlier `valid_to`
- **THEN** version 1 SHALL stay stored unchanged

#### Scenario: Withdraw an override
- **WHEN** a user adds version 2 of O2 with `is_active` false and the same `valid_from`
- **THEN** O2 SHALL stop applying from its `valid_from` (version in force is version 2, withdrawn)

#### Scenario: Database refuses update and delete
- **WHEN** an update or delete of an override row is attempted as the application role or as the owner
- **THEN** it SHALL be refused, and PUT, PATCH and DELETE on the API SHALL answer 405

### Requirement: Overrides never stack
For a given sale only one override SHALL be selected, so the effect of two overrides is never combined. This rule is tested in `price-resolution`. The master SHALL NOT offer a stacking option (OQ-D4-21).

#### Scenario: Overlapping overrides are allowed to exist
- **WHEN** O1 (tenant) and O2 (store A) cover the same period
- **THEN** the master SHALL accept both and SHALL NOT warn of stacking, because only one applies per sale

### Requirement: Audit of override changes
Every override version SHALL call the audit port once with action `price.override.add`, including the reason code and the source reference.

#### Scenario: One audit request
- **WHEN** an override version is added
- **THEN** the audit port SHALL receive exactly one request with actor, tenant, the new row, `reason_code` and `source_ref`
