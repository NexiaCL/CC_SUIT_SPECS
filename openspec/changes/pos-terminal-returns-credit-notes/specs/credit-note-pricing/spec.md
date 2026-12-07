# Capability: credit-note-pricing

`packages/pos-core/src/returns` (`reprice.ts`, `build.ts`). Pricing from the stamps and the remainder rule. Design D4. Risk R-10.

## ADDED Requirements

### Requirement: Price from the stamped quote, never from the catalogue
`repriceFromQuote(quote, quantity, instant)` SHALL build a pricing snapshot from the stamp (profile fields, unit price, tax category and rate) and call `resolvePrice` of the vendored library, and the credit amounts SHALL not depend on the replica's current content.

#### Scenario: Full return reproduces the line
- **WHEN** the whole butter line (3 x 1,990, gross 5,970, net 5,017, tax 953) is returned in one return
- **THEN** the credit line SHALL have gross `5970`, net `5017` and tax `953`

#### Scenario: Price changed since the sale
- **WHEN** the replica's butter price is now 2,490 and 1 pack is returned
- **THEN** the credit line gross SHALL be `1990`

#### Scenario: Manual discount kept
- **WHEN** the original line had a 10 percent manual discount (unit price 1,791, gross 5,373)
- **THEN** returning the 3 packs SHALL give gross `5373`, net `4515` and tax `858`

#### Scenario: Tax rate changed since the sale
- **WHEN** the replica now has another rate for the category
- **THEN** the credit tax SHALL still use the stamped rate

### Requirement: The last portion takes the remainder
When the returned quantity equals the quantity still returnable, the line's gross SHALL be the original gross minus the gross already refunded; with a profile that rounds at line the net and the tax SHALL be the original net and tax minus those already refunded. The cumulative refund of a line SHALL never exceed the original.

#### Scenario: Three single returns
- **WHEN** the butter line of 3 packs is returned one pack at a time
- **THEN** the credit lines SHALL be gross 1,990 / net 1,672 / tax 318, again 1,990 / 1,672 / 318, and then 1,990 / 1,673 / 317, and the cumulative SHALL be 5,970 / 5,017 / 953

#### Scenario: Weighted partial then rest
- **WHEN** 0.500 kg of 1.500 kg (gross 3,735) is returned and then 1.000 kg
- **THEN** the first credit gross SHALL be `1245` and the second `2490`, summing to `3735`

#### Scenario: Property
- **WHEN** 1,000 generated lines of P01's generator are each returned in 1 to 4 random portions (seeded)
- **THEN** for every line the cumulative gross SHALL equal the original gross when all quantity is returned, and SHALL never exceed it at any step

#### Scenario: Document-level rounding
- **WHEN** the profile rounds at `DOCUMENT` and a line is returned in 3 portions
- **THEN** the cumulative gross SHALL equal the original and the cumulative net and tax SHALL differ from the original by at most 1 minor unit per tax group

### Requirement: Credit note totals and the port check
The credit note totals SHALL come from `totalise` of the return quotes (or the remainder sums at line level), SHALL map to the port's `Totals`, and SHALL satisfy the five equalities of the port; `verifyDocumentAgainstSale` SHALL compare them with the echo.

#### Scenario: Through the test signer
- **WHEN** 200 generated returns (random lines and portions) are signed as `credit_note` by the test signer
- **THEN** each SHALL be `MATCH`

#### Scenario: Port equalities
- **WHEN** the draft of a two-line return is built
- **THEN** the sum of `lineTotal` SHALL equal `totals.total`, `subtotal + taxTotal` SHALL equal `total`, and the tax breakdown sums SHALL equal `subtotal` and `taxTotal`

#### Scenario: No negative amounts
- **WHEN** any draft of a return is built
- **THEN** every amount SHALL be a non-negative decimal string

### Requirement: Exact arithmetic
All amounts SHALL be decimal strings handled by `Decimal`.

#### Scenario: Static check
- **WHEN** the scan of `packages/pos-core/src/returns` runs
- **THEN** it SHALL find no `parseFloat`, `toFixed` or arithmetic operator on an amount variable
