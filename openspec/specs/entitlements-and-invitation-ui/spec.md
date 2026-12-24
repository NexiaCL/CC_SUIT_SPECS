# entitlements-and-invitation-ui Specification

## Purpose
TBD - created by archiving change pos-admin-console-web. Update Purpose after archive.
## Requirements
### Requirement: Edit entitlements
Staff with `entitlement.edit` SHALL change entitlement values with the version they saw.

#### Scenario: Edit a limit
- **WHEN** `acme-demo` has `max_stores` 4 at entitlements version 1 and the user sets 5
- **THEN** the app SHALL send `PUT /platform/tenants/{id}/entitlements` with `{ "expected_version": 1, "values": { "max_stores": 5 } }`, show version 2 and `max_stores` 5, and a message that other units apply the change when they receive the event

#### Scenario: Only changed keys
- **WHEN** the user changes one of four keys
- **THEN** `values` SHALL hold that key only

#### Scenario: Nothing changed
- **WHEN** no value differs from the loaded one
- **THEN** Save SHALL be disabled and no request SHALL be sent

#### Scenario: Type-aware inputs
- **WHEN** the form renders `max_stores` (integer) and `module.pos` (boolean)
- **THEN** the integer SHALL use a number input with minimum 0 and a label, and the boolean a labelled checkbox

#### Scenario: Stale version
- **WHEN** the API answers 409 `VERSION_CONFLICT` (the same call made twice)
- **THEN** the form SHALL show the localised message, offer Reload and keep the user's values

#### Scenario: Invalid value
- **WHEN** the API answers 422 `VALIDATION_FAILED` for `max_stores`
- **THEN** the field SHALL show the error naming the key and not the submitted value

#### Scenario: Busy button
- **WHEN** the request is in flight
- **THEN** Save SHALL be disabled and busy

#### Scenario: Role
- **WHEN** the user lacks `entitlement.edit`
- **THEN** the entitlements SHALL be read-only

### Requirement: First administrator invitation
The console SHALL show the invitation delivery result and SHALL reissue the invitation for an active tenant whose first administrator has not accepted.

#### Scenario: Delivery shown after approval
- **WHEN** an activation is approved and the answer carries `invitation_delivery` `sent`
- **THEN** the page SHALL show that the invitation was sent to the first administrator email, and SHALL NOT show or request any invitation token

#### Scenario: Delivery failed
- **WHEN** `invitation_delivery` is a failure value
- **THEN** the page SHALL show a visible warning and offer Reissue invitation

#### Scenario: Reissue
- **WHEN** the user confirms Reissue invitation for active tenant `acme-demo`
- **THEN** the app SHALL send `POST /platform/tenants/{id}/invitations`, disable the button while it runs and show the delivery result

#### Scenario: Already accepted
- **WHEN** the API answers 409 `INVITATION_ALREADY_ACCEPTED`
- **THEN** the localised message SHALL be shown and Reissue SHALL be hidden after reload

#### Scenario: Not active
- **WHEN** the tenant is pending or suspended
- **THEN** Reissue invitation SHALL not be offered

#### Scenario: Role
- **WHEN** the user lacks `invitation.reissue`
- **THEN** Reissue SHALL be hidden

