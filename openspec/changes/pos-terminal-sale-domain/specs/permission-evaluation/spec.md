# Capability: permission-evaluation

`packages/pos-core/src/permissions`. Roles to permissions and limits, and the three decisions. Design D9. Offline credential handling (verifiers, snapshot expiry, supervisor verification) is P06.

## ADDED Requirements

### Requirement: Three decisions
`evaluatePermission(policy, roles, request)` SHALL return `ALLOW`, `REQUIRES_APPROVAL` (with `needs` and `reason` `LIMIT_EXCEEDED` or `NOT_GRANTED`) or `DENY` (with `reason` `UNKNOWN_ROLE` or `NOT_GRANTED`) by the rules of design D9. It SHALL be pure and SHALL read no clock.

#### Scenario: Cashier within limit
- **WHEN** roles are `["cashier"]` and the request is `sale.discount.apply` with percent `"5"`
- **THEN** the decision SHALL be `ALLOW`

#### Scenario: Cashier above limit
- **WHEN** the percent is `"10"`
- **THEN** the decision SHALL be `REQUIRES_APPROVAL` with `reason` `LIMIT_EXCEEDED` and `needs` `approval.grant`

#### Scenario: Supervisor covers it
- **WHEN** roles are `["supervisor"]` and the percent is `"10"`
- **THEN** the decision SHALL be `ALLOW`, and with percent `"25"` it SHALL be `REQUIRES_APPROVAL`

#### Scenario: Not granted
- **WHEN** roles are `["cashier"]` and the request is `return.create`
- **THEN** the decision SHALL be `REQUIRES_APPROVAL` with `reason` `NOT_GRANTED`

#### Scenario: Unknown role
- **WHEN** roles are `["stockist"]`
- **THEN** the decision SHALL be `DENY` with `reason` `UNKNOWN_ROLE`

#### Scenario: Approval cannot be approved
- **WHEN** roles are `["cashier"]` and the request is `approval.grant`
- **THEN** the decision SHALL be `DENY` with `reason` `NOT_GRANTED`

### Requirement: Each permission has its own limit
`evaluatePermission` SHALL measure `sale.discount.apply` against `maxDiscountPercent`, `sale.line.void` against `maxLineVoidAmount`, `till.cash.move` against `maxCashMovement`, `return.create` and `return.retired-product` against `maxReturnAmount`, and `till.close.blind` and `till.close.review` against `maxVarianceAmount`, and SHALL treat a request with no value for its limit as `REQUIRES_APPROVAL` with `LIMIT_EXCEEDED`.

#### Scenario: Variance limit
- **WHEN** roles are `["cashier"]` and the request is `till.close.blind` with amount `"1000"`, then `"1001"`
- **THEN** the decisions SHALL be `ALLOW` then `REQUIRES_APPROVAL`

#### Scenario: Supervisor variance limit
- **WHEN** roles are `["supervisor"]` and the request is `till.close.review` with amount `"10000"`, then `"15000"`
- **THEN** the decisions SHALL be `ALLOW` then `REQUIRES_APPROVAL`

#### Scenario: Missing value
- **WHEN** the request is `sale.discount.apply` with no `percent`
- **THEN** the decision SHALL be `REQUIRES_APPROVAL` with `reason` `LIMIT_EXCEEDED`

#### Scenario: Permission with no limit
- **WHEN** the request is `receipt.reprint` for a cashier
- **THEN** the decision SHALL be `ALLOW`

### Requirement: Union of roles, maximum of limits
For several roles the permissions SHALL be the union and each limit the maximum. An empty role list SHALL be `DENY UNKNOWN_ROLE`.

#### Scenario: Two roles
- **WHEN** roles are `["cashier", "supervisor"]` and the discount is 20 percent
- **THEN** the decision SHALL be `ALLOW`

#### Scenario: Empty roles
- **WHEN** the role list is empty
- **THEN** the decision SHALL be `DENY` with `reason` `UNKNOWN_ROLE`

### Requirement: Amounts compare as decimals
Limits and request amounts SHALL be decimal strings compared exactly.

#### Scenario: Boundary
- **WHEN** the cashier's line-void limit is `"20000"` and the amount is `"20000"`, then `"20000.01"`
- **THEN** the decisions SHALL be `ALLOW` then `REQUIRES_APPROVAL`

### Requirement: The default table is data with a label and only the fail-closed default
The table that `evaluatePermission` evaluates for a tenant SHALL come from the role definitions of the operator snapshot (`OperatorRepository.getRoleDefinitions()`, amendment A-4) turned into a `PolicyTable` by `policyTableFrom` of `pos-terminal-operators-offline-credentials` and provided through `OperatorContext.policy()`; this change SHALL NOT read the repository or map definitions. `DEFAULT_POLICY_TABLE` is the fail-closed default used when no definition is stored. It SHALL contain the roles `cashier`, `supervisor` and `manager` with the numbers of design D9, SHALL be exported with `isPlaceholder: true`, and a test SHALL fail if another module imports it other than through a function that takes the table as a parameter.

#### Scenario: Tenant table comes from role definitions
- **WHEN** a test supplies the table built by `policyTableFrom` from a snapshot with the role `CASHIER` and `evaluatePermission` runs for that role
- **THEN** the decision SHALL follow that table and `DEFAULT_POLICY_TABLE` SHALL NOT be consulted; with the default table the same role SHALL be `DENY` with reason `UNKNOWN_ROLE`

#### Scenario: Table values
- **WHEN** the table is read
- **THEN** the cashier discount limit SHALL be `"5"`, the supervisor `"20"` and the manager `"100"`

#### Scenario: Manager has every permission
- **WHEN** the permissions of `manager` are compared with the 15 values of `Permission`
- **THEN** all 15 SHALL be present

### Requirement: Approvals are recorded on the sale
`recordApproval(body, approval)` SHALL append an `Approval` to `SaleBody.approvals` and SHALL refuse with `APPROVAL_PERMISSION_MISMATCH` an approval whose `permission` is not the one being exercised and with `APPROVAL_SELF` one whose `approverId` equals the sale's `operatorId`.

#### Scenario: Self approval
- **WHEN** the approver is the operator of the sale
- **THEN** it SHALL throw `APPROVAL_SELF`

#### Scenario: Recorded
- **WHEN** a supervisor approval for `sale.discount.apply` is recorded
- **THEN** `approvals` SHALL contain it with `scope` `ONLINE` or `OFFLINE` as given
