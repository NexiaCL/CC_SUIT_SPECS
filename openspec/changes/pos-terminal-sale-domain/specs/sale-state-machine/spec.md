# Capability: sale-state-machine

`packages/pos-core/src/sale`. Six states, nine allowed transitions, the mapping to the four store statuses of E4, immutability of finished sales. Design D2 and D3.

## ADDED Requirements

### Requirement: Six states and nine allowed transitions
`SALE_STATES` SHALL be exactly `DRAFT`, `SUSPENDED`, `TENDERING`, `AWAITING_DOCUMENT`, `COMPLETED`, `CANCELLED`. `transitionSale(body, to, context)` SHALL allow exactly the 9 transitions of design D2 with their conditions and SHALL throw `SaleDomainError` with code `ILLEGAL_TRANSITION` for the other 27 ordered pairs, including every pair whose two states are equal. It SHALL be a pure function that returns a new body and never mutates its argument.

#### Scenario: Exhaustive table
- **WHEN** a test calls `transitionSale` for all 36 ordered pairs with a context that satisfies every condition
- **THEN** exactly 9 pairs SHALL succeed and 27 SHALL throw: the 15 pairs whose source state is not finished throw `ILLEGAL_TRANSITION`, and the 12 pairs whose source state is `COMPLETED` or `CANCELLED` throw `SALE_IMMUTABLE` (the immutability requirement is checked first)

#### Scenario: Condition not met
- **WHEN** `DRAFT` to `TENDERING` is requested with no active line, or with `totals.gross` equal to `"0"`
- **THEN** it SHALL throw `TRANSITION_CONDITION_FAILED` and the body SHALL be unchanged

#### Scenario: Tender captured blocks the way back
- **WHEN** `TENDERING` to `DRAFT` or to `CANCELLED` is requested with `tenderCount` 1
- **THEN** it SHALL throw `TRANSITION_CONDITION_FAILED`

#### Scenario: Tender captured cannot be suspended
- **WHEN** `TENDERING` to `SUSPENDED` is requested with `tenderCount` 0 or 1
- **THEN** it SHALL throw `ILLEGAL_TRANSITION`

#### Scenario: Suspension count and label
- **WHEN** a sale is suspended with the label `Maria`, resumed and suspended again with no label
- **THEN** `suspend.count` SHALL be 2, `suspend.label` SHALL be null after the second suspension, and `suspend.publishedVersion` SHALL stay as it was (null until `markSuspendPublished`)

#### Scenario: Label limits
- **WHEN** the label has 41 characters, or a control character
- **THEN** the transition SHALL throw `LABEL_INVALID`

#### Scenario: Empty cart is not suspended
- **WHEN** `DRAFT` to `SUSPENDED` is requested with 0 lines
- **THEN** it SHALL throw `TRANSITION_CONDITION_FAILED`

#### Scenario: Input is not mutated
- **WHEN** a transition succeeds
- **THEN** the argument body SHALL be deep-equal to a copy taken before the call

### Requirement: Mapping to the store statuses
`storeStatusOf(state)` SHALL return `DRAFT` for `DRAFT`, `TENDERING` and `AWAITING_DOCUMENT`, and the state name for the other three. After every store write the `SaleRecord.status` SHALL equal `storeStatusOf(body.state)`.

#### Scenario: Mapping table
- **WHEN** a test calls `storeStatusOf` for the 6 states
- **THEN** the results SHALL be `DRAFT`, `SUSPENDED`, `DRAFT`, `DRAFT`, `COMPLETED`, `CANCELLED`

#### Scenario: Store and body agree
- **WHEN** a sale goes `DRAFT`, `SUSPENDED`, `DRAFT`, `TENDERING` against the in-memory store
- **THEN** after each step the stored status SHALL equal `storeStatusOf` of the stored body state

### Requirement: Finished sales are immutable
Every function of `sale`, `checkout` and `idempotency` that would change a sale SHALL throw `SALE_IMMUTABLE` when the state is `COMPLETED` or `CANCELLED`, before it computes anything, and SHALL leave the store untouched.

#### Scenario: Completed sale refuses an edit
- **WHEN** `changeQuantity`, `voidLine`, `applyManualDiscount` and `transitionSale` are each called on a completed sale
- **THEN** each SHALL throw `SALE_IMMUTABLE` and the stored record SHALL be byte-equal to its earlier state

#### Scenario: Cancelled sale keeps its sequence
- **WHEN** a draft with sequence 7 is cancelled and a new draft is created for the same terminal
- **THEN** the new draft SHALL have sequence 8

### Requirement: Versioned body
`SaleBody.schemaVersion` SHALL be 1. A reader SHALL throw `SALE_BODY_VERSION_UNSUPPORTED` for any other value and for a missing value.

#### Scenario: Unknown version
- **WHEN** a body with `schemaVersion` 2 is read
- **THEN** the reader SHALL throw `SALE_BODY_VERSION_UNSUPPORTED`

#### Scenario: Size of a full cart
- **WHEN** the canonical JSON of a completed sale with `MAX_LINES` active lines is measured
- **THEN** it SHALL be at most 262,144 bytes, or `MAX_LINES` SHALL be lowered until it is
