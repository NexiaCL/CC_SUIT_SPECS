# Capability: barcode-registry

Illustrative data comes from section B11 of `docs/pos-platform/03-phase1-product-master-data-model.md` (fictional tenant `T-CL-001`, fictional codes). Values are examples for tests, not requirements. Statements that depend on GS1 rules are UNCONFIRMED until task 1.x of `tasks.md` closes (see `gtin-validation`).

## ADDED Requirements

### Requirement: Register a barcode for a presentation
The master SHALL let an authorised user register a barcode for one presentation of the tenant. The barcode has a `symbology` (`EAN_8`, `EAN_13`, `UPC_A`, `UPC_E`, `ITF_14`, `GS1_128`, `GS1_DATABAR`, `SCALE_ITEM`, `INTERNAL`), a `code_namespace` derived from it (`GTIN`, `INTERNAL`, `SCALE_ITEM`), the `raw_code`, the `normalized_code`, `check_digit_valid`, an optional `scope_store_id` (only for `SCALE_ITEM`), `source`, and `is_primary`. The master SHALL derive `scope_key` (the store id when `scope_store_id` is set, otherwise the tenant id) and `active_slot` (1 while active, empty when retired).

#### Scenario: EAN-13 registered
- **WHEN** a user of tenant `T-CL-001` registers symbology `EAN_13`, raw code `9000000000018` for presentation `BUT-S-250`
- **THEN** the master SHALL answer 201 with `normalized_code` `09000000000018`, `code_namespace` `GTIN`, `check_digit_valid` true, `is_primary` true, `status` ACTIVE and `active_slot` 1

#### Scenario: Code length does not match the symbology
- **WHEN** a user registers symbology `EAN_13` with raw code `90000000018` (11 digits)
- **THEN** the master SHALL answer 422 with error code `INVALID_CODE_FORMAT` and SHALL NOT create a row

#### Scenario: ITF-14 case code is a different GTIN from the single unit
- **WHEN** a user registers `ITF_14` `19000000000039` for presentation `TOM-D-12` and `EAN_13` `9000000000032` for presentation `TOM-D-1`
- **THEN** both SHALL be accepted with normalised codes `19000000000039` and `09000000000032`, because they are different GTIN-14 values

#### Scenario: Internal code is trimmed and upper-cased
- **WHEN** a user registers symbology `INTERNAL` with raw code ` abc-01 `
- **THEN** the master SHALL store `normalized_code` `ABC-01` in namespace `INTERNAL` and SHALL NOT apply a check digit or a prefix rule

#### Scenario: GS1-128 keeps only the GTIN
- **WHEN** a user registers `GS1_128` with raw code `010900000000003210LOT7` for presentation `TOM-D-1`
- **THEN** the master SHALL store `normalized_code` `09000000000032` and `raw_code` `0109000000000032`, and SHALL NOT store the lot element (BC-6)

#### Scenario: Unknown presentation or presentation of another tenant
- **WHEN** a user registers a barcode for a presentation id that does not exist in the tenant, or exists only in another tenant
- **THEN** the master SHALL answer 404 `PRESENTATION_NOT_FOUND` and, at database level, the composite foreign key (`tenant_id`, `presentation_id`) SHALL refuse a direct insert that mixes tenants

### Requirement: Check-digit policy at registration
The master SHALL apply the tenant setting `barcode.check_digit_policy` (`STRICT` default, `WARN`, `OFF`) to GTIN symbologies at registration (BC-5). `check_digit_valid` SHALL always store the computed result.

#### Scenario: STRICT rejects a wrong check digit
- **WHEN** the policy is `STRICT` and a user registers `EAN_13` `9000000000019` (correct digit is 8)
- **THEN** the master SHALL answer 422 `BAD_CHECK_DIGIT` and SHALL NOT create a row

#### Scenario: WARN accepts and records the problem
- **WHEN** the policy is `WARN` and a user registers `EAN_13` `9000000000101` (correct digit is 0)
- **THEN** the master SHALL answer 201 with `check_digit_valid` false and a warning `CHECK_DIGIT_INVALID`

#### Scenario: OFF accepts without a warning
- **WHEN** the policy is `OFF` and a user registers `EAN_13` `9000000000101`
- **THEN** the master SHALL answer 201, `check_digit_valid` false, no warning

### Requirement: Uniqueness of active codes per tenant (BC-1, BC-2, BC-3)
Within one tenant, an active barcode SHALL be unique on (`code_namespace`, `normalized_code`, `scope_key`). The rule SHALL be enforced by a unique constraint including `tenant_id` and `active_slot`, and SHALL NOT span tenants.

#### Scenario: Same code, same presentation is idempotent (BC-2)
- **WHEN** `EAN_13` `9000000000018` is active on `BUT-S-250` and a user registers the same code for `BUT-S-250` again
- **THEN** the master SHALL answer 200 with the existing row and SHALL NOT create a second row

#### Scenario: Same code, other presentation is rejected (BC-3)
- **WHEN** `EAN_13` `9000000000018` is active on `BUT-S-250` and a user registers it for `BUT-S-250X6`
- **THEN** the master SHALL answer 409 `BARCODE_CONFLICT` naming the presentation code that owns it, and SHALL NOT create a row

#### Scenario: EAN-13 and UPC-A forms of one item are one code
- **WHEN** `UPC_A` `090000000018` is active on presentation `X1` and a user registers `EAN_13` `0090000000018` for `X1`
- **THEN** both normalise to `00090000000018` and the master SHALL answer 200 with the existing row (BC-2)

#### Scenario: Same code in two tenants is accepted
- **WHEN** tenant A and tenant B each register `EAN_13` `9000000000018` for a presentation of their own
- **THEN** both SHALL be accepted, and the 409 body of a conflict inside tenant A SHALL NOT mention tenant B

#### Scenario: Concurrent registrations create one row
- **WHEN** two requests register the same new code for two different presentations of one tenant at the same time
- **THEN** exactly one SHALL succeed with 201 and the other SHALL fail with 409 `BARCODE_CONFLICT`, and the table SHALL hold one active row for that code

#### Scenario: Scale item code scope
- **WHEN** a `SCALE_ITEM` code `00123` exists with no store scope and a user registers `SCALE_ITEM` `00123` with `scope_store_id` store `S-A` for another presentation
- **THEN** both SHALL be accepted because their `scope_key` differs, and the store scope SHALL win at resolution (see `barcode-resolution`)

### Requirement: Restricted and coupon prefixes
The master SHALL classify a GTIN symbology code with the platform table `barcode_prefix_rule` (see `gtin-validation`) and apply the rule action at registration.

#### Scenario: Restricted-circulation code as GTIN is refused
- **WHEN** a user registers `EAN_13` `2070000000001` (prefix 20, valid check digit)
- **THEN** the master SHALL answer 422 `RESTRICTED_PREFIX` with the hint to register it as `INTERNAL` or `SCALE_ITEM`

#### Scenario: Same digits registered as INTERNAL are accepted
- **WHEN** a user registers symbology `INTERNAL` with raw code `2000123099996`
- **THEN** the master SHALL accept it with `normalized_code` `2000123099996`

#### Scenario: Coupon range is not a product
- **WHEN** a user registers `EAN_13` `9900000000004` (prefix 99)
- **THEN** the master SHALL answer 422 `NOT_A_PRODUCT` and SHALL NOT create a row

#### Scenario: Publication range is accepted
- **WHEN** a user registers `EAN_13` `9780000000002`
- **THEN** the master SHALL accept it as a standard GTIN

### Requirement: Primary barcode
Each presentation with at least one active barcode SHALL have exactly one primary barcode.

#### Scenario: First barcode becomes primary
- **WHEN** the first barcode of a presentation is registered without `is_primary`
- **THEN** it SHALL be stored with `is_primary` true

#### Scenario: Promoting another barcode demotes the old one
- **WHEN** a presentation has primary barcode A and a user registers barcode B with `is_primary` true
- **THEN** B SHALL be primary, A SHALL be not primary, in one transaction

#### Scenario: Retiring the primary promotes the oldest active
- **WHEN** the primary barcode of a presentation is retired and the presentation has other active barcodes
- **THEN** the oldest active barcode by `valid_from` SHALL become primary

### Requirement: Retire instead of delete (C4)
A barcode SHALL never be physically removed. A retire call SHALL set `status` RETIRED, `retired_at`, `retire_reason` and clear `active_slot`.

#### Scenario: Retire a barcode
- **WHEN** a user retires the active barcode `9000000000018` with reason `LABEL_CHANGE`
- **THEN** the master SHALL answer 200, the row SHALL remain with `retired_at` set and `active_slot` empty, and a later list without filter `status=RETIRED` SHALL not show it as active

#### Scenario: No delete operation exists
- **WHEN** a client calls DELETE on a barcode
- **THEN** the master SHALL answer 405, and the application database role SHALL have no DELETE privilege on `barcode`

#### Scenario: Retire requires a reason
- **WHEN** a retire call has no reason
- **THEN** the master SHALL answer 422 `REASON_REQUIRED`

#### Scenario: Retired presentation keeps resolvable barcodes
- **WHEN** a presentation is retired in the catalogue
- **THEN** its barcode rows SHALL remain unchanged and available to resolution with `intent` RETURN

### Requirement: Cooling-off before reassignment (BC-4)
A retired code SHALL NOT be assigned to a different presentation before `retired_at` plus the tenant setting `barcode.reuse_cooling_days` (default 0). After that period only a user with permission `barcode.reassign` SHALL do it, with a reason, and the action SHALL be audited through the audit port.

#### Scenario: Cooling-off still running
- **WHEN** the tenant setting is 180 days, code `9000000000018` was retired on 2026-12-01 from `BUT-S-250`, and on 2027-03-01 a user registers it for `BUT-S-250X6`
- **THEN** the master SHALL answer 409 `COOLING_OFF_ACTIVE` with `available_from` 2027-05-30T00:00:00Z (180 days after retirement)

#### Scenario: Cooling-off elapsed, permission present
- **WHEN** the same call is made on 2027-05-30 by a user with `barcode.reassign` and reason `PACK_REPLACES_SINGLE`
- **THEN** the master SHALL answer 201 and SHALL call the audit port once with action `barcode.reassign`, the former and new presentation ids and the reason

#### Scenario: Cooling-off elapsed, permission missing
- **WHEN** the same call is made by a user without `barcode.reassign`
- **THEN** the master SHALL answer 403 `PERMISSION_DENIED`

#### Scenario: Default tenant setting of 0 days
- **WHEN** the tenant keeps the default of 0 days and a user with permission registers a retired code for another presentation on the day of retirement
- **THEN** the master SHALL accept it

#### Scenario: Same presentation reuse needs no cooling-off
- **WHEN** a retired code is registered again for the presentation it was retired from
- **THEN** the master SHALL create a new active row (assumption A4)

### Requirement: Tenant barcode settings
The master SHALL keep one settings row per tenant with `check_digit_policy` (`STRICT` default, `WARN`, `OFF`), `reuse_cooling_days` (0 or more, default 0) and `retired_sale_policy` (`BLOCK` default, `ASK_SUPERVISOR`).

#### Scenario: Defaults for a tenant without a row
- **WHEN** a tenant has no settings row and the settings are read
- **THEN** the master SHALL return `STRICT`, 0 and `BLOCK`

#### Scenario: Invalid value
- **WHEN** a user sets `check_digit_policy` to `LAX` or `reuse_cooling_days` to -1
- **THEN** the master SHALL answer 422 and keep the stored values

### Requirement: Tenant isolation of barcode data
Every barcode table SHALL carry `tenant_id` as the first column of its primary key, unique constraints, indexes and foreign keys, and SHALL have forced row-level security on the session tenant. The application database role SHALL NOT own the tables.

#### Scenario: Cross-tenant read through the API
- **WHEN** a user of tenant B requests a barcode id that belongs to tenant A
- **THEN** the master SHALL answer 404

#### Scenario: Cross-tenant read through the application role
- **WHEN** a test connects as the application role with the session tenant set to B and selects all rows of `barcode`
- **THEN** the result SHALL contain no row of tenant A, and with no session tenant set the result SHALL be empty

#### Scenario: Platform table is read-only for tenants
- **WHEN** the application role tries to insert, update or delete a row of `barcode_prefix_rule`
- **THEN** the database SHALL refuse it

### Requirement: Barcode listing and lookup
The master SHALL list the barcodes of a presentation and fetch one by id, with filters on status.

#### Scenario: List barcodes of a presentation
- **WHEN** a user lists barcodes of `BUT-S-250` with one active and one retired barcode
- **THEN** the master SHALL return both, each with `status`, and the default filter SHALL return active only
