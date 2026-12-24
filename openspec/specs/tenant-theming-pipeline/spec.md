# tenant-theming-pipeline Specification

## Purpose
TBD - created by archiving change frontend-tenant-theming-refresh. Update Purpose after archive.
## Requirements
### Requirement: Theming API calls include the current tenant
The system SHALL include the authenticated user's tenant identifier in every
`config/theming` request: as a `tenant` query parameter on `GET` and as `tenantId` in
the body on `PUT`.

#### Scenario: Loading the branding screen
- **WHEN** an authenticated user opens `private/configuracion/branding`
- **THEN** the system SHALL call `GET config/theming?tenant=<currentTenantId>`, where
  `currentTenantId` is decoded from the user's access token

#### Scenario: Saving branding changes
- **WHEN** an authenticated user saves the branding form
- **THEN** the system SHALL call `PUT config/theming` with a body that includes
  `tenantId: <currentTenantId>`

### Requirement: The running app applies the tenant's saved theming
The system SHALL apply the current tenant's `colorPrimary`, `colorSecondary`, and
`colorAccent` to the rendered UI after successfully fetching them.

#### Scenario: Tenant has saved custom colors
- **WHEN** the private layout loads and the tenant's theming fetch succeeds with
  non-default color values
- **THEN** the system SHALL update the corresponding CSS custom properties so
  `brand-primary`/`brand-secondary`/`brand-accent`-based UI elements render those colors

### Requirement: Tenants without saved theming get a default modern palette
The system SHALL render a defined default color palette when a tenant has no saved
theming or the theming fetch fails, without any broken/unstyled state.

#### Scenario: New tenant with no branding configured
- **WHEN** the private layout loads for a tenant that has never saved theming
- **THEN** the system SHALL render using the default palette (`colorPrimary: #1b4ddb`,
  `colorSecondary: #4bd6fd`, `colorAccent: #7c6cf6`)

#### Scenario: Theming fetch fails
- **WHEN** the theming fetch request fails (network error, non-2xx response)
- **THEN** the system SHALL continue rendering with the default palette and SHALL NOT
  show an error state that blocks the private layout from loading

