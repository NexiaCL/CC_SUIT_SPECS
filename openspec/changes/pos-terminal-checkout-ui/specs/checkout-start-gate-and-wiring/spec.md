# Capability: checkout-start-gate-and-wiring

`checkout.providers.ts`, `BlockedBannerComponent`, the gate. Design D5, D6.

## ADDED Requirements

### Requirement: The gate decides only the start of a sale
`CheckoutGate` SHALL combine, in this order, the `SaleStartGate` of P01, the replica (`canSell` of P03 with reasons `NO_REPLICA` and `REPLICA_TOO_OLD`) and the till (`TillContext`, reason `NO_TILL`), SHALL show the first failing reason with its action text, and SHALL apply only while the cart has no active line.

#### Scenario: Reasons in order
- **WHEN** the three inputs are all closed
- **THEN** the shown reason SHALL be the one from `SaleStartGate`; with that open it SHALL be `NO_REPLICA` or `REPLICA_TOO_OLD`; with that open it SHALL be `NO_TILL`

#### Scenario: Default is closed
- **WHEN** no provider supplies `SaleStartGate`
- **THEN** the gate SHALL be closed with reason `NO_OPERATOR` and the scan field SHALL be disabled

#### Scenario: Sale in progress
- **WHEN** the cart has 2 lines and the replica becomes `BLOCK`
- **THEN** the cashier SHALL still be able to scan, edit, pay and finish

#### Scenario: Warning level
- **WHEN** the replica level is `WARN`
- **THEN** selling SHALL be allowed and the status bar slot of P03 SHALL show the age

#### Scenario: Stale block with the tenant policy
- **WHEN** the replica is older than the block limit and the cart is empty
- **THEN** the banner SHALL read `REPLICA_TOO_OLD` with the action "connect to update" and the scan field SHALL be disabled (criterion 10)

#### Scenario: Ignored scans are counted
- **WHEN** the gate is closed and the scanner emits 2 codes
- **THEN** the banner SHALL show "2 scans ignored" and no line SHALL be added

#### Scenario: The banner is announced
- **WHEN** the gate closes
- **THEN** the banner SHALL have `role="alert"`

### Requirement: Replica client assembly
`checkout.providers.ts` SHALL provide `REPLICA_CLIENT` built from the credential, the transport for the branch server (fetch from `createLanFetch` of P04) or the master (bearer token), the store and the clock, with the cursor state of P03 as amended (`appliedSeq`), and SHALL contain no proof builder, body hash or key registration; SHALL call `requestSync()` at start and every `REPLICA_POLL_SECONDS` (15) with jitter up to 20 percent and the `Retry-After` of a `TRANSIENT` result; SHALL on `AUTH_REQUIRED` recover the authorisation and repeat once; and SHALL refresh the catalogue cache after every apply.

#### Scenario: Base URL choice
- **WHEN** the configuration has a branch server address, and when it has none
- **THEN** the transport SHALL use the branch server through `createLanFetch` (LAN headers added there), then the master with the bearer header

#### Scenario: Trigger cadence
- **WHEN** a fake timer advances 15 s ten times with all answers `UP_TO_DATE`
- **THEN** `requestSync` SHALL have been called 11 times (start and ten ticks) within the jitter

#### Scenario: Throttled
- **WHEN** a sync returns `TRANSIENT` with `retryAfterSeconds` 59
- **THEN** the next call SHALL not be sooner than 59 s later

#### Scenario: Auth recovery
- **WHEN** a sync returns `AUTH_REQUIRED`
- **THEN** `recoverLanAuth()` (LAN, after the single 401 retry of `createLanFetch`) or `accessToken()` (cloud) SHALL be called once and the sync SHALL be repeated once

#### Scenario: No own LAN proof
- **WHEN** the static test scans `features/checkout/**` (not `testing/**`)
- **THEN** it SHALL find no `bh`, `X-Device-Proof` or JWS construction and no call to `registerLanKey`; LAN requests SHALL go through `createLanFetch`

#### Scenario: Cache refresh
- **WHEN** the client reports an applied page
- **THEN** `CatalogueCache.refresh()` SHALL run once and a scan after it SHALL see the new price

#### Scenario: The page can wait for the runtime
- **WHEN** the real providers of the feature are configured and the function of `CHECKOUT_READY` is called from outside an injection context, as the page does in `ngOnInit`
- **THEN** it SHALL call `ready()` of the runtime once and resolve, and it SHALL NOT throw NG0203

#### Scenario: No credential
- **WHEN** the device has no credential
- **THEN** no client SHALL be built, no request SHALL be sent and the banner SHALL show `NO_OPERATOR`

### Requirement: Contracts are read optionally
The feature SHALL read `OperatorContext`, `TillContext`, `SaleStartGate` and `ApprovalRequester` with `{ optional: true }` and the fail-closed defaults of P01, and SHALL NOT provide them.

#### Scenario: Static check
- **WHEN** the static test scans `features/checkout` for `provide: OperatorContext` and the other three
- **THEN** it SHALL find none, and every `inject(<class>)` SHALL pass `{ optional: true }`

#### Scenario: A provider is used
- **WHEN** a test provides an open gate, an operator, a till and an approval requester
- **THEN** the screen SHALL allow selling and the operator name SHALL show in the header

### Requirement: Commands token for the next change
`CHECKOUT_COMMANDS` SHALL be a multi-provider token of commands `{id, key, labelKey, enabled, run}`; the page SHALL render a button and bind a key for every registered command, and the keys `F4`, `F6` and `F7` SHALL be reserved.

#### Scenario: A command is added
- **WHEN** a test provides one extra command bound to `F6`
- **THEN** the page SHALL show its button and `F6` SHALL run it

#### Scenario: Key conflict
- **WHEN** two commands claim the same key
- **THEN** the page SHALL refuse to start with `COMMAND_KEY_CONFLICT` naming the key (a development error)
