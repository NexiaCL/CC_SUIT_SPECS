# Capability: barcode-resolution

The resolution algorithm B8.4 of `docs/pos-platform/03-phase1-product-master-data-model.md` as a pure function of the domain library. GS1-dependent steps are UNCONFIRMED until the gate of `tasks.md` section 1 closes.

**Fixture R** (tenant `T-CL-001`, stores `S-A`, `S-B`, terminal `T1`, check-digit policy `STRICT` unless stated, unit price of `CHE-D-KG` 5,990 from a price stub):

| Barcode | Presentation |
|---|---|
| `EAN_13` `9000000000018` | `BUT-S-250` (base_quantity 0.25 kg) |
| `EAN_13` `9000000000025` | `BUT-S-250X6` |
| `EAN_13` `9000000000032` | `TOM-D-1` |
| `ITF_14` `19000000000039` | `TOM-D-12` (base_quantity 12) |
| `UPC_A` `012000003455` | `UPC-FIX` |
| `SCALE_ITEM` `00123`, no store scope | `CHE-D-KG` (VARIABLE) |
| `INTERNAL` `2000123099996` | `FIX-INT` |
| `EAN_13` `9000000000101` registered under `WARN` (bad check digit) | `WARN-ITEM` |
| `EAN_13` `9000000000117`, retired | former presentation `BUT-S-250` |

Patterns `TEN-20-W` and `TEN-21-P` as in `barcode-scale-patterns`. Rule rows as in B8.3.

## ADDED Requirements

### Requirement: Pure resolution function
The library SHALL export `resolveBarcode(input, replica, settings, options)` where `input` has the scanned string, tenant id, store id, terminal id, optional symbology, scanner prefix and suffix to strip, and `intent` (`SALE` default, `RETURN`). The function SHALL perform no IO, read no clock and read no global state, and SHALL return a result object with `status`, the resolved data and an `events` array.

#### Scenario: Result is deterministic
- **WHEN** the same input, replica and settings are passed twice
- **THEN** the two results SHALL be deeply equal, and the replica and the input SHALL be unchanged (frozen fixtures)

#### Scenario: No network access
- **WHEN** the resolution test suite runs with `fetch`, `node:http`, `node:https`, `node:net`, `node:dns` and `node:fs` replaced by functions that fail the test when called
- **THEN** every scenario of this capability SHALL pass

#### Scenario: No IO imports in the barcode module
- **WHEN** the lint rule `no-restricted-imports` for IO modules runs on `packages/domain/src/barcode/`
- **THEN** it SHALL report no violation

### Requirement: Sanitise (step 1)
The function SHALL trim spaces and control characters, remove the configured scanner prefix and suffix, and return `EMPTY` for an empty string.

#### Scenario: Whitespace only
- **WHEN** the input is `"  \t"`
- **THEN** the status SHALL be `EMPTY` and the replica SHALL not be read

#### Scenario: Scanner prefix and suffix
- **WHEN** the scanner prefix is `~`, the suffix is `\r` and the input is `"~9000000000018\r"`
- **THEN** the result SHALL be the same as for `9000000000018`

### Requirement: Classify and read GS1 and UPC-E candidates (steps 2 to 4)
The function SHALL classify digit-only strings of length 8, 12, 13 or 14 as GTIN candidates, strings starting with `01` followed by 14 digits (or with a GS1-128 or DataBar symbology hint) as GS1 candidates, 6 or 8 digit strings with symbology `UPC_E` as UPC-E candidates, and everything else as internal candidates.

#### Scenario: GS1-128 string
- **WHEN** the input is `010900000000003210LOT7` with symbology `GS1_128`
- **THEN** the status SHALL be `RESOLVED` to `TOM-D-1`, and the result SHALL carry scan data `10LOT7` unparsed

#### Scenario: UPC-E resolves like its UPC-A
- **WHEN** the input is `123450` with symbology `UPC_E`
- **THEN** the status SHALL be `RESOLVED` to `UPC-FIX`, the same presentation as for the input `012000003455`

#### Scenario: ITF-14 case code
- **WHEN** the input is `19000000000039`
- **THEN** the status SHALL be `RESOLVED` to `TOM-D-12` with quantity 1 (a case is its own presentation, converting to 12 base units elsewhere)

#### Scenario: Same item as UPC-A and EAN-13
- **WHEN** `UPC_A` `090000000018` is registered and the input is `0090000000018`
- **THEN** both inputs SHALL resolve to the same presentation

### Requirement: Check-digit policy (step 5)
For GTIN candidates the function SHALL apply the tenant policy: `STRICT` ends with `BAD_CHECK_DIGIT` and no lookup, `WARN` continues and flags the result, `OFF` skips the check. Internal candidates have no check digit.

#### Scenario: STRICT blocks before lookup
- **WHEN** the policy is `STRICT` and the input is `9000000000019`
- **THEN** the status SHALL be `BAD_CHECK_DIGIT` and the replica lookup spy SHALL record zero calls

#### Scenario: WARN flags the line
- **WHEN** the policy is `WARN` and the input is `9000000000101`
- **THEN** the status SHALL be `RESOLVED` to `WARN-ITEM` with flag `CHECK_DIGIT_WARNING`

#### Scenario: OFF raises no flag
- **WHEN** the policy is `OFF` and the input is `9000000000101`
- **THEN** the status SHALL be `RESOLVED` to `WARN-ITEM` with no flags

### Requirement: Exact lookup before any scale pattern (steps 6 and 7)
The function SHALL normalise the code (GTIN-14, or trimmed upper-case text), then search the replica for an active row by namespace, normalised code, store scope first and tenant scope second. For a GTIN candidate it SHALL search namespace `GTIN` first and then namespace `INTERNAL` with the sanitised text (design D5, assumption A3). A match SHALL skip the scale pattern step.

#### Scenario: Exact code
- **WHEN** the input is `9000000000018`
- **THEN** the status SHALL be `RESOLVED` to `BUT-S-250` with quantity 1 and base quantity 0.25 kg

#### Scenario: Exact internal code that starts with the scale prefix
- **WHEN** the input is `2000123099996` and the pattern `TEN-20-W` would read item `00123` and 9,999 g from it
- **THEN** the status SHALL be `RESOLVED` to `FIX-INT` (the exact code wins) and no weight SHALL be read

#### Scenario: Store scope beats tenant scope for scale items
- **WHEN** `SCALE_ITEM` `00123` exists for the tenant on `CHE-D-KG` and for store `S-A` on `CHE-ALT`, and the input `2000123012506` is scanned in store `S-A`
- **THEN** the item SHALL resolve to `CHE-ALT`, and in store `S-B` to `CHE-D-KG`

### Requirement: Scale patterns (step 8)
Only when the exact lookup found nothing and the string has 12 or 13 digits, the function SHALL try the active patterns of the store, then of the tenant, ordered by priority; the first whose prefix and length match wins. It SHALL look up the active `SCALE_ITEM` barcode for the item code (store scope first), compute the quantity (see `barcode-scale-patterns`) and continue to the post-checks. If no item is found the status SHALL be `UNKNOWN_SCALE_ITEM` with one unknown-code event.

#### Scenario: Weight label
- **WHEN** the input is `2000123012506`
- **THEN** the status SHALL be `RESOLVED` to `CHE-D-KG` with quantity 1.250 and line amount 7,488 from the stub (1.250 times 5,990 is 7,487.50, rounded half up to 0 digits)

#### Scenario: Price label
- **WHEN** the input is `2100123029907`
- **THEN** the status SHALL be `RESOLVED` to `CHE-D-KG` with quantity 0.499, embedded total 2,990, engine amount 2,989, difference 1 and no `PRICE_MISMATCH` flag (tolerance 5)

#### Scenario: Store pattern overrides tenant pattern of the same prefix
- **WHEN** a tenant pattern with prefix `20` (priority 10) and a store `S-A` pattern with prefix `20` and a different value range exist, and a code is scanned in `S-A`
- **THEN** the store pattern SHALL be applied, and in `S-B` the tenant pattern

#### Scenario: Priority order inside one scope
- **WHEN** two tenant patterns match the same code with priorities 10 and 5
- **THEN** the pattern with priority 5 SHALL be applied

#### Scenario: Unknown scale item
- **WHEN** the input is `2000999912344` (item code `00999` not registered)
- **THEN** the status SHALL be `UNKNOWN_SCALE_ITEM` and `events` SHALL hold one unknown-code event with the tenant, store, terminal, the raw and normalised code and reason `UNKNOWN_SCALE_ITEM`

#### Scenario: Pattern prefix on a code of the wrong length
- **WHEN** the input has 12 digits and only EAN-13 patterns exist
- **THEN** no pattern SHALL match and the algorithm SHALL continue at the retired check

### Requirement: Retired codes (step 9)
When no active row and no pattern matched, the function SHALL look for the most recently retired row with the same namespace and normalised code and return `RETIRED_CODE` with the former presentation as a hint. The line is blocked by default. The setting `retired_sale_policy` is returned in the result.

#### Scenario: Retired code scanned
- **WHEN** the input is `9000000000117` (retired from `BUT-S-250`)
- **THEN** the status SHALL be `RETIRED_CODE` with `former_presentation_id` of `BUT-S-250`, and `sale_policy` `BLOCK`

#### Scenario: Most recent retirement wins
- **WHEN** the same code was retired from two presentations at different dates
- **THEN** the hint SHALL be the presentation of the later retirement

#### Scenario: Active row wins over a retired one
- **WHEN** a code has both a retired row and a newer active row
- **THEN** the active row SHALL resolve

### Requirement: Unknown codes (step 10)
When nothing matched, the function SHALL evaluate the prefix rule. A `REJECT` action SHALL give `NOT_A_PRODUCT`. Otherwise the status SHALL be `UNKNOWN_CODE` and `events` SHALL hold exactly one unknown-code event (contract C8) that the caller publishes when a connection exists.

#### Scenario: Unknown valid code
- **WHEN** the input is `9000000000056`
- **THEN** the status SHALL be `UNKNOWN_CODE` and `events` SHALL contain exactly one unknown-code event with the tenant, store, terminal, scanned string and normalised code `09000000000056`

#### Scenario: Coupon range
- **WHEN** the input is `9900000000004`
- **THEN** the status SHALL be `NOT_A_PRODUCT` and `events` SHALL be empty

#### Scenario: Unknown internal text
- **WHEN** the input is `abc-777`
- **THEN** the status SHALL be `UNKNOWN_CODE` with normalised code `ABC-777`

### Requirement: Post-checks and intent (step 11)
For a found presentation the function SHALL check that presentation, variant and product are active, that the presentation can be sold, that the variant is sellable in the store, and (when a price port is given) that a price exists. Otherwise `NOT_SOLD_HERE` or `NO_PRICE`. With `intent` `RETURN` the activity and sellability checks SHALL be skipped and the result SHALL carry the entity statuses. A fixed presentation SHALL have quantity 1. A variable one SHALL carry the embedded quantity, or the entered quantity requested from the caller.

#### Scenario: Variant not sold in this store
- **WHEN** `9000000000032` is scanned in a store where the variant of `TOM-D-1` has `is_sellable` false
- **THEN** the status SHALL be `NOT_SOLD_HERE`

#### Scenario: Retired presentation for a sale and for a return
- **WHEN** `9000000000018` belongs to a retired presentation
- **THEN** with `intent` `SALE` the status SHALL be `NOT_SOLD_HERE`, and with `intent` `RETURN` the status SHALL be `RESOLVED` with `presentation_status` RETIRED

#### Scenario: No price
- **WHEN** the price port returns no price for `BUT-S-250`
- **THEN** the status SHALL be `NO_PRICE`

#### Scenario: Variable presentation scanned without a weight
- **WHEN** `9000000000070` is registered on a `VARIABLE` presentation and scanned
- **THEN** the status SHALL be `RESOLVED` with `quantity_required` true and no quantity

### Requirement: Conformance vectors
The library SHALL publish `conformance/barcode.vectors.json` with one entry per scenario of this change (input, replica fixture reference, settings, expected result). A runner SHALL execute them in the cloud build. The same file SHALL be the contract for the branch-server and terminal builds of Phase 2. A change that alters an expected value SHALL be treated as a breaking change of the library version.

#### Scenario: Vectors cover the roadmap tests
- **WHEN** the vector file is validated by a coverage test
- **THEN** it SHALL contain at least one vector per status (`RESOLVED`, `EMPTY`, `BAD_CHECK_DIGIT`, `UNKNOWN_SCALE_ITEM`, `RETIRED_CODE`, `NOT_A_PRODUCT`, `UNKNOWN_CODE`, `NOT_SOLD_HERE`, `NO_PRICE`) and the UPC-E, scale weight, scale price and exact-before-pattern cases

#### Scenario: Vectors are produced from independent expectations
- **WHEN** a vector is added
- **THEN** its expected value SHALL be taken from this spec or the data model document, not generated by running the implementation

### Requirement: Diagnostic resolution endpoint
The master SHALL expose an authorised dry-run that applies `resolveBarcode` to the master database for the caller's tenant, so that scale patterns and codes can be checked from the admin side. It SHALL write nothing and SHALL return the same result object, without publishing events.

#### Scenario: Dry-run of a weight label
- **WHEN** a user posts `{ "code": "2000123012506", "store_id": "S-B" }` to the diagnostic endpoint and `CHE-D-KG` has a price of 5,990 per kg in the price engine
- **THEN** the response SHALL be 200 with status `RESOLVED`, presentation `CHE-D-KG`, quantity "1.250" as a string and line amount "7488", priced by the real price port of the price engine

#### Scenario: Dry-run of a weight label without a price
- **WHEN** the same request is posted for a tenant where `CHE-D-KG` has no price at S-B
- **THEN** the response SHALL be 200 with status `NO_PRICE`

#### Scenario: Dry-run without a store
- **WHEN** the request has no `store_id` (no country, so no price context)
- **THEN** the price check SHALL be skipped as when no price port is supplied (design D3)

#### Scenario: Another tenant's data is invisible
- **WHEN** a user of tenant B posts a code registered only in tenant A
- **THEN** the response SHALL be 200 with status `UNKNOWN_CODE`
