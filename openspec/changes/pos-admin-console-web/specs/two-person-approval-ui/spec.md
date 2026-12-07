# Capability: two-person-approval-ui

Activation, suspension and reinstatement need a request by one staff member and a decision by another.

## ADDED Requirements

### Requirement: Pending approvals view
The approvals page SHALL list tenants waiting for a decision, and each tenant SHALL show its open requests.

#### Scenario: Pending activations
- **WHEN** the user opens `/approvals`
- **THEN** the page SHALL call `GET /platform/tenants?status=pending`, list each pending tenant with its alias, who requested the activation and when, and open the detail for the decision

#### Scenario: Open suspend or reinstate request
- **WHEN** an active tenant has an open `suspend` request
- **THEN** its detail page SHALL show the request with the reason code, and the approvals page SHALL show a link "tenants with open requests" explaining that the console reads them from each tenant's detail

#### Scenario: Empty
- **WHEN** no tenant is pending
- **THEN** the page SHALL say there is nothing waiting

### Requirement: Approve or reject a request
A staff member with `tenant.approve` who is not the requester SHALL approve or reject an open request.

#### Scenario: Approve an activation
- **WHEN** staff member `ben` (support) approves the open `activate` request of `acme-demo` requested by `ana`, with a confirm dialog that names the tenant
- **THEN** the app SHALL send `POST /platform/change-requests/{id}/decision` with `{ "decision": "approve" }`, disable the confirm button while it runs, show the tenant as `active` and show the invitation delivery result "sent"

#### Scenario: Reject with a reason
- **WHEN** `ben` rejects with the reason "duplicate customer"
- **THEN** the body SHALL be `{ "decision": "reject", "reason": "duplicate customer" }`, the request SHALL show as rejected and the tenant SHALL stay `pending`

#### Scenario: Reject needs a reason in the UI
- **WHEN** the reason is empty on Reject
- **THEN** the confirm button SHALL stay disabled and an inline message SHALL explain why

#### Scenario: Already decided
- **WHEN** the API answers 409 `REQUEST_ALREADY_DECIDED`
- **THEN** the localised message SHALL be shown and the detail reloaded

#### Scenario: Profile not published at approval
- **WHEN** the API answers 409 `PROFILE_NOT_PUBLISHED`
- **THEN** the localised message SHALL be shown and the request SHALL stay open

#### Scenario: Role
- **WHEN** the user lacks `tenant.approve`
- **THEN** Approve and Reject SHALL be hidden

### Requirement: Self-approval is blocked in the UI and in the API
The requester SHALL not be able to decide their own request, and the console SHALL show why.

#### Scenario: UI blocks
- **WHEN** staff member `ana` (token `sub` equals `requested_by`) views the open request she made
- **THEN** Approve and Reject SHALL be disabled with `aria-disabled="true"` and the text "you requested this; another staff member must decide", and pressing them SHALL send no request (zero decision calls counted)

#### Scenario: Other member can decide
- **WHEN** `ben` views the same request
- **THEN** Approve and Reject SHALL be enabled

#### Scenario: API blocks too
- **WHEN** a decision call answers 403 `SELF_APPROVAL_FORBIDDEN` (a stale page)
- **THEN** the localised message SHALL be shown, the request list SHALL reload, and the call SHALL NOT be retried

#### Scenario: End to end
- **WHEN** the Playwright run signs in as `ben` (support), requests a suspension and tries to approve it
- **THEN** the controls SHALL be disabled, and after signing in as `carla` (support) the approval SHALL succeed; a sales requester (`ana`) holds no approve right and sees a waiting text instead

### Requirement: Request suspension or reinstatement
Support or security staff SHALL open a suspend or reinstate request, which a second staff member decides.

#### Scenario: Suspend request needs a reason code
- **WHEN** the user opens Request suspension for active tenant `acme-demo` and chooses reason code `NON_PAYMENT_NOTICE` with a free-text reason
- **THEN** the app SHALL send `POST /platform/tenants/{id}/change-requests` with `{ "action": "suspend", "reason_code": "NON_PAYMENT_NOTICE", "reason": "..." }`, show the open request, and say that a second staff member must approve

#### Scenario: Missing reason code
- **WHEN** the reason code is empty for a suspension
- **THEN** the form SHALL show the field error and send no request

#### Scenario: Reinstate
- **WHEN** the user requests reinstatement of suspended tenant `gamma`
- **THEN** the body SHALL be `{ "action": "reinstate" }` and the open request SHALL show

#### Scenario: Invalid transition and duplicate
- **WHEN** the API answers 409 `INVALID_TRANSITION` or `REQUEST_ALREADY_OPEN`
- **THEN** the matching localised message SHALL be shown

#### Scenario: Confirmation
- **WHEN** the user submits a suspension
- **THEN** a dialog SHALL have named the tenant and said that approval by another member suspends its sign-in and sales of its units
