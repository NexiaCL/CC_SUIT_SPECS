# platform-audit-ui Specification

## Purpose
TBD - created by archiving change pos-admin-console-web. Update Purpose after archive.
## Requirements
### Requirement: Audit table
The audit page SHALL list audit records newest first with paging.

#### Scenario: List
- **WHEN** the user opens `/audit`
- **THEN** `GET /platform/audit` SHALL be called once and the table SHALL show time (local, exact value in `title`), actor type and id, action, tenant, target, reason, a summary of `changes` and the correlation id, newest first

#### Scenario: Changes summary
- **WHEN** `changes` is `{ "status": { "old": "open", "new": "approved" } }`
- **THEN** the row SHALL show "status: open to approved" in the active locale, and an unknown shape SHALL be shown as text in a `<pre>` without interpreting HTML

#### Scenario: Paging
- **WHEN** the response has `next_cursor`
- **THEN** Load more SHALL be shown, disabled while loading

#### Scenario: Loading and error
- **WHEN** the request is pending or fails
- **THEN** a loading indicator or an error with Retry SHALL be shown

#### Scenario: Empty result
- **WHEN** the filters match nothing
- **THEN** a message SHALL say no records match and offer Clear filters

### Requirement: Filters
The user SHALL filter by tenant, action and date range, and the filters SHALL be in the URL.

#### Scenario: Filter by action and range
- **WHEN** the user sets action `change_request.approved`, from `2026-12-01T00:00` and to `2026-12-03T23:59`
- **THEN** the request SHALL carry `action=change_request.approved&from=...&to=...` as ISO times, and the URL query SHALL hold the same values

#### Scenario: Shared link
- **WHEN** a URL with filters is opened
- **THEN** the form SHALL be filled from it and the same request SHALL be made

#### Scenario: Tenant filter validation
- **WHEN** the tenant filter is not a UUID
- **THEN** the form SHALL show the field error and send no request

#### Scenario: Range validation
- **WHEN** `to` is before `from`
- **THEN** the form SHALL show the field error and send no request

### Requirement: Permission
Only roles with `audit.read` SHALL use the page.

#### Scenario: Allowed
- **WHEN** the user has role `security` or `vendor_auditor`
- **THEN** the Audit link SHALL be visible and the page SHALL load

#### Scenario: Not allowed
- **WHEN** the user has role `sales`
- **THEN** the link SHALL be hidden, opening `/audit` SHALL show a permission message and no request SHALL be sent, and a 403 from the API SHALL show the same message

