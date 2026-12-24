## ADDED Requirements

### Requirement: Tenant theming configuration storage
Each tenant SHALL have a theming profile stored in `tenant_config` containing: logo URL (S3 path), primary color (hex), secondary color (hex), and accent color (hex). All fields are optional; missing fields fall back to the platform default theme.

#### Scenario: Tenant has full theming configuration
- **WHEN** a tenant's `tenant_config` has logo, primary, secondary and accent colors defined
- **THEN** the API endpoint `GET /config/theming` returns all four values for that tenant

#### Scenario: Tenant has partial theming configuration
- **WHEN** a tenant's `tenant_config` has only logo defined and colors are null
- **THEN** `GET /config/theming` returns the logo URL and the platform default hex values for colors

#### Scenario: Tenant has no theming configuration
- **WHEN** a tenant has no entry in `tenant_config`
- **THEN** `GET /config/theming` returns the full platform default theme

---

### Requirement: Theming API endpoint
The system SHALL expose `GET /config/theming` (public, no auth required) that returns the tenant's theming profile resolved by tenant identifier in the request (subdomain or query param `tenant`).

#### Scenario: Valid tenant identifier in request
- **WHEN** the request includes a valid `tenant` identifier
- **THEN** the response is HTTP 200 with JSON `{ logoUrl, primaryColor, secondaryColor, accentColor }`

#### Scenario: Unknown tenant identifier
- **WHEN** the request includes a `tenant` identifier with no matching config
- **THEN** the response is HTTP 200 with the platform default theme (not a 404)

---

### Requirement: Dynamic theming application in frontend shell
The frontend root-config SHALL call `GET /config/theming` during bootstrap, before mounting any micro-frontend, and apply the returned values as CSS custom properties on the document root (`--color-primary`, `--color-secondary`, `--color-accent`, `--logo-url`).

#### Scenario: Theming loaded before MF mount
- **WHEN** the root-config bootstraps
- **THEN** it fetches theming, applies CSS custom properties, and only then triggers micro-frontend registration

#### Scenario: Theming API unavailable
- **WHEN** `GET /config/theming` returns an error or times out (> 3s)
- **THEN** the root-config applies the platform default theme and continues bootstrapping without blocking

---

### Requirement: Logo display using theming token
All micro-frontends that render a logo SHALL use `var(--logo-url)` as the image source, not a hardcoded asset path.

#### Scenario: Logo URL set in theming
- **WHEN** `--logo-url` is set on `:root`
- **THEN** the header MF displays the tenant logo from that URL

#### Scenario: No logo URL in theming
- **WHEN** `--logo-url` is empty or not set
- **THEN** the header MF displays the platform default logo asset

---

### Requirement: Theming admin panel
The admin section of cc-config-front SHALL provide a theming editor where a tenant admin can upload a logo (stored in S3) and pick primary/secondary/accent colors via a color picker, with a live preview before saving.

#### Scenario: Admin updates colors
- **WHEN** a tenant admin changes the primary color and clicks Save
- **THEN** `PUT /config/theming` updates `tenant_config` and the UI shows a success message

#### Scenario: Admin uploads logo
- **WHEN** a tenant admin uploads an image file (PNG/SVG, max 1 MB)
- **THEN** the system stores the file in S3 under the tenant's prefix and saves the URL in `tenant_config`

#### Scenario: Admin previews before saving
- **WHEN** the admin changes colors or logo in the editor
- **THEN** a preview panel reflects the new theming in real time without requiring a page reload
