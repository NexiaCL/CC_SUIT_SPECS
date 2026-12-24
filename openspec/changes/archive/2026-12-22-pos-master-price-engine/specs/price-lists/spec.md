# Capability: price-lists

Illustrative data comes from B9.2 and B11 of `docs/pos-platform/03-phase1-product-master-data-model.md` (tenant `T-CL-001`, Chile profile example: currency CLP, 0 minor digits, inclusive prices, tax STANDARD rate 0.19, rounding `LINE` `HALF_UP`). All Chile profile values are UNCONFIRMED [U] (no source in `sources.md`). They are test data, not requirements.

## ADDED Requirements

### Requirement: Customer segments
The master SHALL let an authorised user create, list and retire customer segments with a `code` unique per tenant and a `name`. A segment is a price scope only. Phase 1 has no customer table.

#### Scenario: Create a segment
- **WHEN** a user creates segment `WHOLESALE` named "Wholesale"
- **THEN** the master SHALL answer 201 with status ACTIVE

#### Scenario: Duplicate code
- **WHEN** a second segment `WHOLESALE` is created in the same tenant
- **THEN** the master SHALL answer 409 `SEGMENT_CODE_TAKEN`, and the same code in another tenant SHALL be accepted

#### Scenario: Retire a segment used by an assignment
- **WHEN** a segment with an active assignment is retired
- **THEN** the master SHALL answer 409 `SEGMENT_IN_USE` listing the assignment ids

### Requirement: Create a price list
The master SHALL let an authorised user create a price list with `code` (unique per tenant), `name`, `country_code`, `currency_code`, `tax_mode` (`INCLUSIVE`, `EXCLUSIVE`), `is_tenant_default` and optional validity. When `currency_code` or `tax_mode` is omitted the master SHALL take them from the country profile in force (`currency_code`, `price_tax_mode_default`).

#### Scenario: List with profile defaults
- **WHEN** a user creates list `PL-STD` for country `CL` without currency and tax mode
- **THEN** the master SHALL answer 201 with `currency_code` `CLP` and `tax_mode` `INCLUSIVE` (profile example values)

#### Scenario: Currency different from the profile is rejected (V6)
- **WHEN** a user creates a list for country `CL` with `currency_code` `USD`
- **THEN** the master SHALL answer 422 `CURRENCY_MISMATCH` stating the profile currency, and SHALL NOT create the list

#### Scenario: Unknown country profile
- **WHEN** the country has no profile in force
- **THEN** the master SHALL answer 422 `COUNTRY_PROFILE_NOT_FOUND`

#### Scenario: Code unique per tenant
- **WHEN** two lists with code `PL-STD` are created in one tenant
- **THEN** the second SHALL be rejected with 409 `PRICE_LIST_CODE_TAKEN`, and the same code SHALL be accepted in another tenant

#### Scenario: Validity order
- **WHEN** `valid_to` is not after `valid_from`
- **THEN** the master SHALL answer 422

### Requirement: One active tenant default list per country
For each tenant and country at most one active price list SHALL have `is_tenant_default` true. The rule SHALL be enforced by a database unique constraint on (`tenant_id`, `country_code`, `default_slot`) where `default_slot` is 1 for an active default and empty otherwise.

#### Scenario: Second default is rejected
- **WHEN** `PL-STD` is the active default for `CL` and a user creates another default list for `CL`
- **THEN** the master SHALL answer 409 `DEFAULT_LIST_EXISTS`

#### Scenario: A default for another country is accepted
- **WHEN** a default list for country `MX` is created in the same tenant
- **THEN** the master SHALL accept it

#### Scenario: Retired default frees the slot
- **WHEN** the default list is retired and a new default is created
- **THEN** the master SHALL accept the new one

### Requirement: Attributes freeze with the first entry
`country_code`, `currency_code` and `tax_mode` of a list SHALL NOT change after the list has an entry. Name and validity MAY change.

#### Scenario: Change of tax mode after entries
- **WHEN** a user changes `tax_mode` of `PL-STD` from `INCLUSIVE` to `EXCLUSIVE` and the list has an entry
- **THEN** the master SHALL answer 409 `LIST_ATTRIBUTE_FROZEN`

#### Scenario: Change of tax mode before entries
- **WHEN** the list has no entry
- **THEN** the change SHALL be accepted and `row_version` SHALL increase

### Requirement: Publish check of the tenant default list (V7)
Publishing a tenant default list SHALL succeed only if, for every presentation of the tenant with `can_sell` true, the list has a price entry in force at the publish instant for the smallest quantity of the presentation (1 for a fixed presentation, `min_increment` for a variable one). On failure the response SHALL list the missing presentations. On success `published_at` SHALL be set.

#### Scenario: Missing price blocks publish
- **WHEN** the tenant has sellable presentations `BUT-S-250`, `BUT-S-250X6` and `TOM-D-1`, the default list `PL-STD` prices only the first two, and a user publishes it
- **THEN** the master SHALL answer 422 `PUBLISH_BLOCKED` with `missing` containing `TOM-D-1`, and `published_at` SHALL stay empty

#### Scenario: Complete list publishes
- **WHEN** every sellable presentation has a price in force and the user publishes
- **THEN** the master SHALL answer 200 with `published_at` set

#### Scenario: Future-dated price does not count
- **WHEN** the only price of `TOM-D-1` has `valid_from` after the publish instant
- **THEN** the publish SHALL be blocked and `TOM-D-1` listed

#### Scenario: Variable presentation uses its minimum increment
- **WHEN** `CHE-D-KG` has `min_increment` 0.005 and the list holds only a tier with `min_quantity` 1
- **THEN** the publish SHALL be blocked for `CHE-D-KG`, and a tier with `min_quantity` 0.005 SHALL satisfy it

#### Scenario: Non-default list publishes without the check
- **WHEN** a store list that is not a tenant default is published
- **THEN** the master SHALL stamp `published_at` without the completeness check

### Requirement: Retire instead of delete
A price list SHALL never be physically removed. Retiring SHALL set status RETIRED and keep entries and assignments readable.

#### Scenario: Retire a list with an active assignment
- **WHEN** a list with an active assignment is retired
- **THEN** the master SHALL answer 409 `LIST_IN_USE` listing the assignments, until they are retired

#### Scenario: Delete is not offered
- **WHEN** a client calls DELETE on a price list
- **THEN** the master SHALL answer 405

### Requirement: Tenant isolation of price data
All five price tables SHALL have `tenant_id` first in primary key, unique constraints, indexes and foreign keys, forced row-level security on the session tenant, and the application role SHALL NOT own them.

#### Scenario: Cross-tenant read through the API
- **WHEN** a user of tenant B requests a price list of tenant A
- **THEN** the master SHALL answer 404

#### Scenario: Cross-tenant read through the application role
- **WHEN** a test connects as the application role with the session tenant B and selects from the five tables
- **THEN** no row of tenant A SHALL be returned, and with no session tenant set the result SHALL be empty

#### Scenario: Composite foreign keys keep tenants apart
- **WHEN** a direct insert of an entry points at a list or presentation of another tenant
- **THEN** the database SHALL refuse it
