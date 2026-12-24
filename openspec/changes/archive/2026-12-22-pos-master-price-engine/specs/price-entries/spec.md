# Capability: price-entries

A price entry is the price of one presentation in one list for one quantity tier. It is append-only and versioned (B1, B3.7). Values from B11: `BUT-S-250` (written `BUT-250` in B9.2) 1,790 in `PL-STD`, 1,890 in `PL-STOREB`, 1,690 from 1 and 1,590 from 6 in `PL-WHOLESALE`; `BUT-S-250X6` 9,990; `TOM-D-1` 790; `CHE-D-KG` 5,990 per kg. Illustrative.

## ADDED Requirements

### Requirement: Add a price version
The master SHALL let an authorised user add a price version for (list, presentation, `min_quantity`) with `unit_price`, `valid_from`, optional `valid_to`, `is_active`, optional `reason_code` and `source_ref`. The first version of a new key creates the logical key `entry_key` with `version_no` 1. Later versions of the same (list, presentation, `min_quantity`) reuse the `entry_key` with `version_no` increased by 1. Rows SHALL be unique on (`tenant_id`, `price_list_id`, `presentation_id`, `min_quantity`, `valid_from`, `version_no`) and on (`tenant_id`, `entry_key`, `version_no`).

#### Scenario: First version
- **WHEN** a user adds 1,790 for `BUT-S-250`, `min_quantity` 1, `valid_from` 2026-11-01T00:00:00Z in `PL-STD`
- **THEN** the master SHALL answer 201 with `version_no` 1, a new `entry_key`, `is_active` true

#### Scenario: Tier is a separate entry
- **WHEN** a user adds 1,690 at `min_quantity` 1 and 1,590 at `min_quantity` 6 for `BUT-S-250` in `PL-WHOLESALE`
- **THEN** the master SHALL create two rows with different `entry_key` values, each with `version_no` 1

#### Scenario: Price change is a new version
- **WHEN** a user adds 1,850 for the entry of `PL-STD` with `valid_from` 2026-12-15T00:00:00Z
- **THEN** the master SHALL create a row with the same `entry_key`, `version_no` 2, and leave version 1 unchanged

#### Scenario: Correction keeps history
- **WHEN** a user corrects a mistaken price by adding 1,800 with the same `valid_from` as version 2
- **THEN** the master SHALL create `version_no` 3 with the same `valid_from`, and version 2 SHALL remain stored

#### Scenario: Withdraw a price
- **WHEN** a user adds a version with `is_active` false and `valid_from` 2027-01-01T00:00:00Z
- **THEN** the master SHALL store it as a new version and the entry SHALL give no price from that instant (see `price-resolution`)

#### Scenario: Tax mode and currency are inherited
- **WHEN** a version is added to an inclusive list
- **THEN** the response SHALL show the list `tax_mode` and `currency_code` and the request SHALL not accept its own values for them

### Requirement: Validation of a price version
The master SHALL reject invalid values at write time.

#### Scenario: Negative price (V12)
- **WHEN** `unit_price` is -1
- **THEN** the master SHALL answer 422 `PRICE_NEGATIVE`

#### Scenario: Zero price is accepted
- **WHEN** `unit_price` is 0
- **THEN** the master SHALL accept it (a 0 price is a valid price, 0 or more)

#### Scenario: Minimum quantity must be positive
- **WHEN** `min_quantity` is 0 or negative
- **THEN** the master SHALL answer 422 `MIN_QUANTITY_INVALID`

#### Scenario: Precision
- **WHEN** `unit_price` has more than 4 decimals or `min_quantity` more than 6
- **THEN** the master SHALL answer 422 `SCALE_EXCEEDED`

#### Scenario: Validity order
- **WHEN** `valid_to` is not after `valid_from`
- **THEN** the master SHALL answer 422

#### Scenario: Presentation of another tenant
- **WHEN** the presentation id belongs to another tenant or does not exist
- **THEN** the master SHALL answer 404 `PRESENTATION_NOT_FOUND`

#### Scenario: Retired list
- **WHEN** the list is retired
- **THEN** the master SHALL answer 422 `LIST_RETIRED`

### Requirement: Entries are append-only
No price entry row SHALL be updated or deleted by any role. The database SHALL refuse it with a trigger and the application role SHALL have no UPDATE or DELETE privilege.

#### Scenario: Update through the application role
- **WHEN** a test updates `unit_price` of an existing row as the application role
- **THEN** the database SHALL refuse it

#### Scenario: Update or delete as the table owner
- **WHEN** the same statements run as the migration (owner) role
- **THEN** the trigger SHALL still raise an error and the row SHALL stay unchanged

#### Scenario: No update or delete endpoint
- **WHEN** a client sends PUT, PATCH or DELETE to an entry
- **THEN** the master SHALL answer 405

### Requirement: Future-dated prices
A version with `valid_from` after the current instant SHALL be accepted and stored. It SHALL NOT affect resolution at any instant before its `valid_from`.

#### Scenario: Scheduled increase
- **WHEN** version 2 (1,850) has `valid_from` 2026-12-15T00:00:00Z and version 1 (1,790) is in force
- **THEN** the master SHALL accept version 2, and the in-force query at 2026-12-14T23:59:59Z SHALL return version 1 and at 2026-12-15T00:00:00Z version 2

#### Scenario: Backdated version
- **WHEN** a user adds a version with `valid_from` in the past
- **THEN** the master SHALL accept it, record `created_at` as the real time, and leave earlier rows unchanged. Past sales stay explainable because a sale line stores the version row id it used (contract C5)

### Requirement: Read prices and history
The master SHALL list entries of a list with filters on presentation and an `as_of` instant (the versions in force at that instant), and SHALL return the full version history of an `entry_key`.

#### Scenario: History of one price
- **WHEN** a user reads the history of the `PL-STD` entry of `BUT-S-250` after versions 1 to 3
- **THEN** the master SHALL return the three rows ordered by `version_no`

#### Scenario: As-of listing
- **WHEN** a user lists `PL-STD` as of 2026-12-20T00:00:00Z
- **THEN** the master SHALL return version 3 (1,800) for the `BUT-S-250` entry

### Requirement: Audit of price changes
Every added price version SHALL call the audit port once with action `price.version.add`, the actor, the old in-force value and the new value.

#### Scenario: One audit request per version
- **WHEN** a version is added
- **THEN** the audit port SHALL receive exactly one request with the tenant, actor, list, presentation, old and new unit price and the reason
