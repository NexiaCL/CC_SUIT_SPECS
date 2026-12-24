## MODIFIED Requirements

### Requirement: Theming API endpoint
The system SHALL expose `GET /config/theming` (public, no auth required) that returns the tenant's theming profile resolved by tenant identifier in the request (subdomain or query param `tenant`). The tenant identifier SHALL be resolved dynamically per request; it SHALL NOT be sourced from a platform build-time constant or default that is fixed for all requests in a given deployment.

#### Scenario: Valid tenant identifier in request
- **WHEN** the request includes a valid `tenant` identifier
- **THEN** the response is HTTP 200 with JSON `{ logoUrl, primaryColor, secondaryColor, accentColor }`

#### Scenario: Unknown tenant identifier
- **WHEN** the request includes a `tenant` identifier with no matching config
- **THEN** the response is HTTP 200 with the platform default theme (not a 404)

#### Scenario: Tenant identifier resolved per request, not per deployment
- **WHEN** two requests to the same deployed environment specify different tenant identifiers (subdomain or query param)
- **THEN** each request's response reflects its own tenant's theming, without requiring separate builds or deployments per tenant

### Requirement: Dynamic theming application in frontend shell
The frontend root-config SHALL resolve the tenant identifier at runtime bootstrap — first from the subdomain of `window.location.hostname` if it matches a known tenant subdomain pattern, then from an explicit `tenant` query param (for local development), then falling back to a platform-configured default tenant only if neither resolves. The resolved identifier SHALL be used to call `GET /config/theming` before mounting any micro-frontend, applying the returned values as CSS custom properties on the document root (`--color-primary`, `--color-secondary`, `--color-accent`, `--logo-url`). The root-config source and build configuration SHALL NOT set the tenant identifier as a static, hardcoded value for all environments.

#### Scenario: Theming loaded before MF mount
- **WHEN** the root-config bootstraps
- **THEN** it resolves the tenant identifier at runtime, fetches theming, applies CSS custom properties, and only then triggers micro-frontend registration

#### Scenario: Theming API unavailable
- **WHEN** `GET /config/theming` returns an error or times out (> 3s)
- **THEN** the root-config applies the platform default theme and continues bootstrapping without blocking

#### Scenario: No subdomain or query param match
- **WHEN** the root-config cannot resolve a tenant identifier from the subdomain or query param
- **THEN** it falls back to the platform-configured default tenant, preserving current behavior for the existing deployment without requiring a subdomain migration
