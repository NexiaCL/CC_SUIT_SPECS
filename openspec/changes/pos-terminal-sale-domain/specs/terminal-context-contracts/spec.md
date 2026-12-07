# Capability: terminal-context-contracts

`packages/pos-core/src/checkout/context.ts`. Design D12. Shared by P06, P07, P08, P09, P10, P11, P24 and P25.

## ADDED Requirements

### Requirement: Five abstract classes usable as injection tokens
`pos-core` SHALL export the abstract classes `OperatorContext`, `SaleStartGate`, `TillContext`, `ApprovalRequester` and `FiscalGateway` with the members of design D12, using `ReadSignal<T>` (`() => T`) for reactive values, and SHALL import nothing from `@angular/*`.

#### Scenario: Members
- **WHEN** the type test compares each class with the table of design D12
- **THEN** every member SHALL exist with its type, and a signal created by Angular SHALL be assignable to `ReadSignal<T>` (checked in the terminal's Vitest suite)

#### Scenario: No Angular
- **WHEN** the import scan runs over `packages/pos-core/src`
- **THEN** it SHALL find no `@angular` specifier

#### Scenario: Usable as a token
- **WHEN** a Vitest test provides `{ provide: OperatorContext, useValue: fake }` and injects `OperatorContext` in a component
- **THEN** it SHALL receive `fake`

### Requirement: Fail-closed defaults next to each class
Each class SHALL have an exported default: `NO_OPERATOR_CONTEXT` (operator null, `DEFAULT_POLICY_TABLE`), `CLOSED_SALE_START_GATE` (not allowed, reason `NO_OPERATOR`), `NO_TILL_CONTEXT` (null), `REFUSING_APPROVAL_REQUESTER` (always null) and `UNAVAILABLE_FISCAL_GATEWAY`. A helper `orDefault(provided, fallback)` SHALL return the provided object or the default.

#### Scenario: Defaults deny
- **WHEN** each default is read
- **THEN** the operator SHALL be null, the gate SHALL be closed with reason `NO_OPERATOR`, the till null, the approval null, and the fiscal gateway not ready with reason `NO_INSTANCE`, `detail` null and `updateRequired` false

#### Scenario: Fiscal default makes no call
- **WHEN** `UNAVAILABLE_FISCAL_GATEWAY.sign` and `.consult` are called with any request
- **THEN** each SHALL return `{ok: false, error}` with code `NO_INSTANCE`, `origin` `client` and `retryHint` `none`, and no network or store function SHALL be invoked (spies)

#### Scenario: Optional injection
- **WHEN** a consumer injects with `{ optional: true }` and no provider exists
- **THEN** `orDefault(null, default)` SHALL return the default

### Requirement: Approval request type
`ApprovalRequest` SHALL have `permission`, optional `amount` and `percent` (decimal strings), `saleId` (UUID or null), `requesterId` and `context`, and SHALL be defined in `permissions` beside `Approval`.

#### Scenario: Shape
- **WHEN** the type test builds a request for a discount
- **THEN** it SHALL compile with `context` `DISCOUNT` and `percent` `"10"`, and a request with `amount` as a number SHALL not compile
