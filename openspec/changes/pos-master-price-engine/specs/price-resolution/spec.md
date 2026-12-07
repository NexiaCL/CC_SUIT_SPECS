# Capability: price-resolution

The ten-step algorithm B9.1 of `docs/pos-platform/03-phase1-product-master-data-model.md` as a pure function of the domain library, with the worked example B9.2 as a table-driven test and the Mexico flow B9.3 through the same code. Chile and Mexico profile values are illustrative and UNCONFIRMED [U] except where a source id is shown (IVA general rate 0.16 [V S-MEX-05]). Net and tax splitting and document grouping are design proposals (OQ-D4-15). Amounts below are in currency units; all instants are UTC.

**Fixture B92** (B9.2, tenant `T-CL-001`, profile `CL` version 1: `CLP`, 0 minor digits, `LINE`, `HALF_UP`, no cash step; tax category `STANDARD` rate 0.19; product tax assignment `STANDARD`; all lists `INCLUSIVE`):

| Record | Value |
|---|---|
| Lists and assignments (priority 100 each) | `PL-STD` to tenant, `PL-STOREB` to store B, `PL-WHOLESALE` to segment `WHOLESALE` |
| Entries for `BUT-S-250` (valid from 2026-11-01T00:00:00Z) | `PL-STD` min 1: 1,790. `PL-STOREB` min 1: 1,890. `PL-WHOLESALE` min 1: 1,690, min 6: 1,590 |
| Override O1 | tenant scope, `PERCENT_OFF` 10, min 1, priority 50, reason `WEEKEND`, 2026-12-05T00:00:00Z to 2026-12-07T00:00:00Z (exclusive) |
| Override O2 | store A scope, `FIXED_PRICE` 1,500, min 1, priority 10, reason `STORE_A_PROMO`, same period |

**Fixture TPL** (extra lists for precedence tests, on top of B92, Wednesday 2026-12-09T11:00:00Z unless stated): `PL-TERM` assigned to terminal `TERM-1` of store B with price 1,650 for `BUT-S-250`.

## ADDED Requirements

### Requirement: Pure price resolution function
The library SHALL export `resolvePrice(input, snapshot, options)` where `input` has tenant, store, terminal, optional customer segment, presentation, quantity `q` in presentations, the sale instant `t` and the master version, and `snapshot` is an immutable set of rows. The function SHALL do no IO, read no clock and keep no state. It SHALL return `RESOLVED` with a quote, or `NO_PRICE`, `NO_PROFILE`, `NO_TAX_CATEGORY`, `NO_TAX_RATE`, `TAX_STACKING_UNSUPPORTED`, `INVALID_QUANTITY`. All arithmetic SHALL be exact decimal arithmetic.

#### Scenario: Deterministic and order independent
- **WHEN** the same input is resolved twice, and again with every array of the snapshot shuffled
- **THEN** all results SHALL be deeply equal, and the snapshot SHALL be unchanged (frozen fixtures)

#### Scenario: No IO
- **WHEN** the price suite runs with `fetch`, `node:http`, `node:https`, `node:net`, `node:dns`, `node:fs` and the clock (`Date.now`, `new Date()` without argument) replaced by functions that fail the test when called
- **THEN** every scenario of this capability SHALL pass, and the lint rule `no-restricted-imports` SHALL report no violation in `packages/domain/src/pricing/`

#### Scenario: Invalid quantity
- **WHEN** `q` is 0, negative, or has more than 6 decimals
- **THEN** the result SHALL be `INVALID_QUANTITY`

#### Scenario: Binary floating point is never used
- **WHEN** a static test scans `packages/domain/src/pricing/` for `Number(`, `parseFloat`, and arithmetic on `number` typed money values
- **THEN** it SHALL find none, and the quote fields SHALL be strings

### Requirement: Step 1, profile in force
The function SHALL take the country of the store and the country profile version in force at `t` (the greatest `valid_from` not after `t`) for currency, minor digits, rounding point and method, cash step.

#### Scenario: Profile version switches at its start
- **WHEN** profile `CL` version 1 has rounding `HALF_UP` and version 2 starts at 2027-01-01T00:00:00Z with `HALF_EVEN`, and `t` is 2026-12-31T23:59:59Z, then 2027-01-01T00:00:00Z
- **THEN** the quotes SHALL record profile versions 1 then 2

#### Scenario: No profile
- **WHEN** no profile of the store country has `valid_from` not after `t`
- **THEN** the result SHALL be `NO_PROFILE`

### Requirement: Step 2, candidate price lists and precedence
The candidate lists SHALL be those of the active assignments in force at `t` whose list is active, in force at `t` and of the store country, and whose scope matches the sale: the terminal, the selected customer segment (only when one is selected), the store, the tenant. If any in-force tenant assignment has `is_locked`, only the locked tenant assignments SHALL be candidates. Otherwise the order SHALL be scope specificity (terminal, customer segment, store, tenant), then lower `priority`, then the latest `valid_from`, then `id`. A list that appears twice SHALL keep its first position.

#### Scenario: Terminal outranks store outranks tenant
- **WHEN** fixture TPL is resolved for store B, terminal `TERM-1`, no segment, `q` 1, 2026-12-09T11:00:00Z
- **THEN** the candidates SHALL be `PL-TERM`, `PL-STOREB`, `PL-STD` in this order and the base price SHALL be 1,650

#### Scenario: Segment outranks store (OQ-D4-17 default)
- **WHEN** B92 case 5 is resolved (store B, segment `WHOLESALE`, `q` 3)
- **THEN** the candidates SHALL be `PL-WHOLESALE`, `PL-STOREB`, `PL-STD` and the base price SHALL be 1,690

#### Scenario: Segment not selected
- **WHEN** no segment is selected in store B
- **THEN** `PL-WHOLESALE` SHALL NOT be a candidate

#### Scenario: Locked tenant assignment
- **WHEN** the `PL-STD` tenant assignment has `is_locked` true and rows for terminal, segment and store assignments exist (stored before the lock), and store B, terminal `TERM-1`, segment `WHOLESALE`, `q` 1 is resolved on 2026-12-09T11:00:00Z
- **THEN** the candidates SHALL be only `PL-STD` and the base price 1,790

#### Scenario: Priority inside a scope
- **WHEN** two store B assignments have priority 100 and 50
- **THEN** the list with priority 50 SHALL come first, and with equal priority the latest `valid_from`, and with equal `valid_from` the lower `id`

#### Scenario: Assignment out of its validity
- **WHEN** an assignment has `valid_to` not after `t`, or `valid_from` after `t`, or its list is retired
- **THEN** it SHALL NOT be a candidate

#### Scenario: Tenant default of another country
- **WHEN** the tenant has a default list for `MX` and the sale is in a `CL` store
- **THEN** the `MX` list SHALL NOT be a candidate

### Requirement: Step 3, base price from the first list that yields one
For each candidate list in order, for the presentation, the function SHALL take for each `entry_key` the version in force at `t` (greatest `valid_from` not after `t`, then greatest `version_no`; no price if that row has `is_active` false or `valid_to` not after `t`), choose the tier with the greatest `min_quantity` not above `q`, and stop at the first list that yields a price. A list without a tier for `q` is skipped. If no list yields a price the result SHALL be `NO_PRICE`.

#### Scenario: Missing price falls through
- **WHEN** `PL-STOREB` has no entry for `BUT-S-250` and the sale is store B, `q` 1, 2026-12-09T11:00:00Z
- **THEN** the base price SHALL come from `PL-STD` (1,790) and the quote SHALL list both candidates and the chosen list `PL-STD`

#### Scenario: List with only a higher tier is skipped
- **WHEN** `PL-WHOLESALE` holds only the tier from 6 (1,590), segment `WHOLESALE`, store B, `q` 1
- **THEN** `PL-WHOLESALE` SHALL be skipped and the base price SHALL be 1,890 from `PL-STOREB`

#### Scenario: Quantity tier boundary
- **WHEN** `PL-WHOLESALE` has tiers 1 (1,690) and 6 (1,590) and the sale has `q` 5, then `q` 6
- **THEN** the base prices SHALL be 1,690 and 1,590, and the exact line amounts before override 8,450 (5 times 1,690) and 9,540 (6 times 1,590)

#### Scenario: Future-dated version is not used early
- **WHEN** `PL-STD` has version 1 (1,790) valid from 2026-11-01T00:00:00Z and version 2 (1,850) valid from 2026-12-15T00:00:00Z, and `t` is 2026-12-14T23:59:59Z, then 2026-12-15T00:00:00Z
- **THEN** the base prices SHALL be 1,790 then 1,850 and the quote SHALL reference the row id of the version used

#### Scenario: Correction with the same valid_from
- **WHEN** versions 2 (1,850) and 3 (1,800) have the same `valid_from` 2026-12-15T00:00:00Z
- **THEN** at 2026-12-15T00:00:00Z the base price SHALL be 1,800 (greatest `version_no`)

#### Scenario: Withdrawn version gives no price and does not fall back
- **WHEN** version 4 with `is_active` false has `valid_from` 2027-01-01T00:00:00Z in `PL-STD` and the sale is at 2027-01-01T00:00:00Z
- **THEN** `PL-STD` SHALL yield no price from that entry (older versions are NOT used) and the next candidate, if any, SHALL be tried

#### Scenario: Entry past its end
- **WHEN** the only version has `valid_to` 2026-12-01T00:00:00Z and `t` is 2026-12-01T00:00:00Z
- **THEN** the entry SHALL yield no price (end exclusive)

#### Scenario: No price anywhere
- **WHEN** no candidate list yields a price
- **THEN** the result SHALL be `NO_PRICE` with the candidate list ids

### Requirement: Step 4, one override at most
The function SHALL select at most one override and SHALL NOT stack overrides. An override is eligible if its version in force at `t` (greatest `valid_from` not after `t`, then greatest `version_no`, per `override_key`) is active, `t` is before its `valid_to`, the presentation matches, its scope matches the sale, its `price_list_id` is empty or equals the chosen list, and its `min_quantity` is not above `q`. The choice SHALL be by scope specificity (terminal, segment, store, tenant), then lower `priority`, then latest `valid_from`, then `id`. `FIXED_PRICE` replaces the base price, `PERCENT_OFF` multiplies it by one minus percent over 100, `AMOUNT_OFF` subtracts with a floor of 0.

#### Scenario: Tenant override applies
- **WHEN** B92 case 1 is resolved (store B, `q` 1, 2026-12-05T11:00:00Z)
- **THEN** O1 SHALL apply, O2 SHALL NOT (store A scope), and the unit price SHALL be 1,701 (1,890 times 0.90)

#### Scenario: More specific scope wins and nothing stacks
- **WHEN** B92 case 3 is resolved (store A, `q` 1, 2026-12-05T11:00:00Z)
- **THEN** O1 and O2 are both eligible, O2 SHALL win (store scope over tenant scope), the unit price SHALL be 1,500, and it SHALL NOT be 1,350 (1,500 times 0.90) or 1,611 (1,790 times 0.90)

#### Scenario: Same scope, priority then date then id
- **WHEN** two tenant overrides are eligible with priority 50 and 40
- **THEN** priority 40 SHALL win. With equal priority the latest `valid_from`, then the lower `id`

#### Scenario: Window boundaries
- **WHEN** `t` is 2026-12-05T00:00:00Z, then 2026-12-06T23:59:59Z, then 2026-12-07T00:00:00Z
- **THEN** O1 SHALL apply at the first two instants and SHALL NOT apply at the third (`valid_from` inclusive, `valid_to` exclusive)

#### Scenario: Override types
- **WHEN** the base price is 1,790 and the override is `PERCENT_OFF` 10, then `AMOUNT_OFF` 200, then `AMOUNT_OFF` 2,000, then `FIXED_PRICE` 1,500
- **THEN** the unit prices SHALL be 1,611, 1,590, 0 and 1,500

#### Scenario: Minimum quantity of an override
- **WHEN** an override has `min_quantity` 3 and the sale has `q` 2, then `q` 3
- **THEN** it SHALL NOT apply at 2 and SHALL apply at 3

#### Scenario: Override restricted to a list
- **WHEN** an override has `price_list_id` `PL-STOREB` and the chosen list is `PL-STD`
- **THEN** it SHALL NOT apply

#### Scenario: Withdrawn override
- **WHEN** the version in force of an override has `is_active` false
- **THEN** it SHALL NOT apply, and an older active version SHALL NOT be used

#### Scenario: No override
- **WHEN** B92 case 4 is resolved (store B, `q` 1, Wednesday 2026-12-09T11:00:00Z)
- **THEN** the quote SHALL record no override and the unit price SHALL be 1,890

### Requirement: Step 5, exact unit price and line amount
The unit price is the price after the override and the line amount is the unit price times `q`, both exact. Nothing SHALL be rounded at this step.

#### Scenario: Exact value kept
- **WHEN** a presentation priced 1,745 gets a 10 percent override, `q` 1
- **THEN** the quote SHALL carry exact unit price `1570.5000` and exact line amount `1570.5000`

### Requirement: Step 6, tax
The function SHALL take the tax category of the product for the country in force at `t` (the store override category first when given), then the rate in force at `t`. For an `INCLUSIVE` list the line amount is the gross, the net is the gross divided by one plus the rate and the tax is the gross minus the net. For an `EXCLUSIVE` list the line amount is the net, the tax is the net times the rate and the gross is the sum. Categories of kind exempt or zero rate SHALL use rate 0.

#### Scenario: Inclusive split
- **WHEN** an inclusive line has gross 8,586 and rate 0.19
- **THEN** the exact net SHALL be 7,215.12605 and the exact tax 1,370.87395 (shown to 5 decimals) before step 7

#### Scenario: Exclusive split
- **WHEN** an exclusive list prices a presentation at net 1,745, `q` 1, rate 0.19, no override
- **THEN** the exact tax SHALL be 331.55 and the exact gross 2,076.55

#### Scenario: Exempt category
- **WHEN** the category is `EXEMPT` and an inclusive line has gross 1,790
- **THEN** the net SHALL be 1,790 and the tax 0

#### Scenario: Store override category
- **WHEN** the product has `STANDARD` and the store supplies override category `EXEMPT`
- **THEN** the tax SHALL be computed with `EXEMPT`

#### Scenario: Rate in force at the sale instant (fictional rates for the test)
- **WHEN** category `STANDARD` has rate 0.19 until 2026-12-31T23:59:59Z and 0.20 from 2027-01-01T00:00:00Z, and an inclusive line of 1,790 is sold at each instant
- **THEN** the rounded splits SHALL be net 1,504 and tax 286 (1,790 over 1.19 is 1,504.201, rounded 1,504), then net 1,492 and tax 298 (1,790 over 1.20 is 1,491.667, rounded 1,492)

#### Scenario: Missing tax data
- **WHEN** the product has no tax assignment in force, or the category has no rate in force
- **THEN** the result SHALL be `NO_TAX_CATEGORY` or `NO_TAX_RATE`

#### Scenario: More than one category
- **WHEN** the product has two active tax categories for the country
- **THEN** the result SHALL be `TAX_STACKING_UNSUPPORTED` (OQ-D4-6)

### Requirement: Step 7, one rounding step from the profile
The function SHALL round once, at the point and with the method of the profile, to the minor digits of the currency. At `LINE` for an inclusive list the gross SHALL be rounded first, the net derived from the rounded gross and rounded, and the tax SHALL be the difference, so the amount paid is never changed by the tax split. At `LINE` for an exclusive list the net and the tax SHALL be rounded and the gross SHALL be their sum. At `DOCUMENT` the quote SHALL carry exact values and no rounded values, and `totalise` rounds (see below).

#### Scenario: Rounding point matters
- **WHEN** a presentation priced 1,745 with a 10 percent override is sold with `q` 6 at rounding point `LINE`
- **THEN** the rounded gross SHALL be 9,423 (exact 9,423.00) and SHALL NOT be 9,426 (rounding the unit price 1,571 first, then multiplying)

#### Scenario: Inclusive gross is the paid amount
- **WHEN** the exact inclusive gross is 1,570.50 at `LINE` `HALF_UP`, 0 digits
- **THEN** the rounded gross SHALL be 1,571, the net 1,320 (1,571 over 1.19 is 1,320.17) and the tax 251, and net plus tax SHALL equal 1,571

#### Scenario: Rounding methods
- **WHEN** the exact gross is 1,570.50 and the method is `HALF_UP`, `HALF_EVEN`, `UP`, `DOWN`
- **THEN** the rounded gross SHALL be 1,571, 1,570, 1,571 and 1,570

#### Scenario: Exclusive line rounding
- **WHEN** the exclusive line of the step 6 scenario is rounded at `LINE`, `HALF_UP`
- **THEN** the net SHALL be 1,745, the tax 332 and the gross 2,077

#### Scenario: Net plus tax always equals gross
- **WHEN** a property test resolves 1,000 inputs generated from a fixed seed across both tax modes, rates 0, 0.16 and 0.19, and 0 and 2 minor digits
- **THEN** for every `LINE` quote the rounded net plus the rounded tax SHALL equal the rounded gross

### Requirement: Document totals
The library SHALL export `totalise(quotes, profile)`. At rounding point `LINE` the totals SHALL be the sums of the rounded lines. At `DOCUMENT` the totals SHALL be computed per tax category and rate from the sums of the exact values, rounded once, then summed (design D10, UNCONFIRMED, OQ-D4-15).

#### Scenario: Line versus document, inclusive
- **WHEN** two lines each have exact gross 1,570.50 at rate 0.19, 0 digits, `HALF_UP`
- **THEN** at `LINE` the totals SHALL be gross 3,142, net 2,640, tax 502, and at `DOCUMENT` gross 3,141, net 2,639, tax 502

#### Scenario: Line versus document, exclusive
- **WHEN** two exclusive lines each have net 1,745 at rate 0.19
- **THEN** at `LINE` the totals SHALL be net 3,490, tax 664, gross 4,154, and at `DOCUMENT` net 3,490, tax 663, gross 4,153 (exact tax 663.10)

#### Scenario: Two rates in one document
- **WHEN** a document has a `STANDARD` line and an `EXEMPT` line
- **THEN** the totals SHALL be the sums of the two groups with no rate mixed

### Requirement: Step 8, cash rounding
The library SHALL export `applyCashRounding(total, profile)` that rounds only a document total at tender with the cash step and method of the profile. With no step the total SHALL be returned unchanged. The function SHALL NOT change any line.

#### Scenario: Illustrative step of 10
- **WHEN** the profile has cash step 10 and method `HALF_UP` and the totals are 3,142 and 3,145
- **THEN** the results SHALL be 3,140 and 3,150

#### Scenario: No cash step
- **WHEN** the profile has no cash step
- **THEN** 3,142 SHALL be returned unchanged

### Requirement: Step 10, the quote records what the sale line needs
The quote SHALL carry the price list id, the `price_entry` version row id and tier `min_quantity`, the override id and version (or none), the tax category code and rate, the tax mode, the profile country and version, the master version from the input, the exact unit price, the exact line amount and the rounded gross, net and tax (at `LINE`), plus the ordered candidate list ids. Step 9 (manual discounts and cashier price changes) SHALL NOT be implemented in the library.

#### Scenario: Quote content for case 2
- **WHEN** B92 case 2 is resolved
- **THEN** the quote SHALL contain list `PL-WHOLESALE`, the row id of the 1,590 entry (tier 6), override O1 version 1, category `STANDARD`, rate 0.190000, profile `CL` version 1, the given master version, exact unit price 1,431.0000

### Requirement: Worked example B9.2 as a table-driven test
The test suite SHALL contain one table-driven test whose rows are the five cases below and which asserts each step separately: candidates (step 2), base price (step 3), override (step 4), unit price and line (step 5), tax (step 6) and rounded amounts (step 7). Net and tax of cases other than 2 are recomputed for this change (net rounded half up, tax by difference).

| Case | Inputs (UTC) | Step 2 candidates | Step 3 base | Step 4 override | Unit | Line (gross) | Net | Tax |
|---|---|---|---|---|---|---|---|---|
| 1 | store B, no segment, q 1, 2026-12-05T11:00:00Z | PL-STOREB, PL-STD | 1,890 (PL-STOREB tier 1) | O1: 1,890 times 0.90 | 1,701 | 1,701 | 1,429 | 272 |
| 2 | store B, WHOLESALE, q 6, 2026-12-05T11:00:00Z | PL-WHOLESALE, PL-STOREB, PL-STD | 1,590 (tier 6) | O1: 1,590 times 0.90 | 1,431 | 8,586 | 7,215 | 1,371 |
| 3 | store A, no segment, q 1, 2026-12-05T11:00:00Z | PL-STD | 1,790 | O2 wins over O1: fixed 1,500 | 1,500 | 1,500 | 1,261 | 239 |
| 4 | store B, no segment, q 1, 2026-12-09T11:00:00Z | PL-STOREB, PL-STD | 1,890 | none | 1,890 | 1,890 | 1,588 | 302 |
| 5 | store B, WHOLESALE, q 3, 2026-12-09T11:00:00Z | PL-WHOLESALE, PL-STOREB, PL-STD | 1,690 (tier 1, 3 is below 6) | none | 1,690 | 5,070 | 4,261 | 809 |

#### Scenario: Each case passes each step
- **WHEN** the table-driven test runs
- **THEN** all five rows SHALL pass every step assertion, and the test names SHALL show the case number and the step

#### Scenario: Case 2 split of the document
- **WHEN** case 2 is rounded
- **THEN** the net SHALL be 7,215 (8,586 over 1.19 is 7,215.126) and the tax 1,371, as printed in B9.2

### Requirement: Same flow under another country profile (B9.3)
The same function and the same data shapes SHALL produce the Mexico example by changing profile and tax records only.

#### Scenario: Mexico example
- **WHEN** profile `MX` (currency `MXN`, 2 minor digits, `INCLUSIVE`, `LINE`, `HALF_UP`, illustrative), category `GENERAL` rate 0.16, a list price 42.90 for `BUT-S-250`, a tenant override `PERCENT_OFF` 10 and `q` 6 are resolved
- **THEN** the unit price SHALL be 38.61, the gross 231.66, the net 199.71 (231.66 over 1.16 is 199.7069) and the tax 31.95

#### Scenario: No country constant in the library
- **WHEN** a static test scans `packages/domain/src/pricing/` for the literals `CLP`, `MXN`, `0.19`, `0.16`, `1.19`, `1.16`
- **THEN** it SHALL find none outside test fixtures

### Requirement: Conformance vectors and portability
The library SHALL publish `conformance/price.vectors.json`. Every scenario of this capability that has numbers SHALL have a vector (input, snapshot reference, expected quote with decimal strings). The runner SHALL execute the vectors against (a) the TypeScript source under Node (cloud build), (b) the compiled bundle for the branch server, (c) a browser-target bundle run in a `node:vm` context without Node globals (terminal proxy). All SHALL produce identical output. A changed expected value SHALL be a breaking change of the library version. The real branch-server and terminal pipelines run the same file in Phase 2.

#### Scenario: Three builds agree
- **WHEN** the runner executes all vectors on the three builds
- **THEN** the outputs SHALL be equal string for string

#### Scenario: Vectors are independent
- **WHEN** a vector is added
- **THEN** its expected values SHALL be taken from this spec or the data model document and not generated by running the implementation

#### Scenario: Coverage
- **WHEN** a coverage test reads the vector file
- **THEN** it SHALL contain B9.2 cases 1 to 5, the precedence cases (terminal, segment, locked), fall-through, tier 5 and 6, override boundaries, future-dated version, withdrawn version, rounding methods, line and document totals, cash rounding and the Mexico case

### Requirement: Adapter for the price port of barcode resolution
The library SHALL provide an adapter that implements `PriceQuotePort.quote(presentationId, quantity)` of `pos-master-barcodes` on top of `resolvePrice`, returning the exact unit price and the rounded line amount, or no price.

#### Scenario: Weight label line amount
- **WHEN** `CHE-D-KG` is priced 5,990 per kg in the tenant default list (inclusive, 0 digits, `HALF_UP`) and the port is asked for quantity 1.250
- **THEN** it SHALL return unit price 5,990 and line amount 7,488 (1.250 times 5,990 is 7,487.50)

#### Scenario: Price label engine amount
- **WHEN** the port is asked for quantity 0.499 of the same presentation
- **THEN** it SHALL return line amount 2,989 (0.499 times 5,990 is 2,989.01)

#### Scenario: No price
- **WHEN** no list yields a price
- **THEN** the port SHALL return no price

### Requirement: Diagnostic quote endpoint
The master SHALL expose an authorised dry-run `POST /v1/price-quotes/test` that loads the needed rows of the caller's tenant, calls `resolvePrice` at a given instant and returns the quote, with amounts as strings. It SHALL write nothing.

#### Scenario: Quote for case 2
- **WHEN** a user posts store B, segment `WHOLESALE`, `BUT-S-250`, quantity "6", at 2026-12-05T11:00:00Z against fixture B92 loaded in the database
- **THEN** the response SHALL be 200 with unit price "1431.0000", gross "8586", net "7215" and tax "1371"

#### Scenario: Other tenant's prices are invisible
- **WHEN** a user of tenant B quotes a presentation priced only in tenant A
- **THEN** the response SHALL be 404 `PRESENTATION_NOT_FOUND`
