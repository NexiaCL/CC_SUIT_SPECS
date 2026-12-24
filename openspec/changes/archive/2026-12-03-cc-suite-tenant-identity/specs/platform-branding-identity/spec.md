## ADDED Requirements

### Requirement: Platform product identity is distinct from tenant identity
The platform SHALL be identified as "CC Suite" in all platform-level artifacts (documentation titles/descriptions, npm/module package scope, compiled bundle and source file names for shared/orchestration code, and API metadata). No platform-level artifact SHALL use a tenant's name as the platform's own identity, including the current tenant, Comercial Castro.

#### Scenario: Documentation references the platform
- **WHEN** a document describes the platform itself (architecture, standards, API overview) rather than a specific tenant's data or behavior
- **THEN** it refers to the platform as "CC Suite"

#### Scenario: Package scope identifies the platform, not a tenant
- **WHEN** a new package is published for a shared platform module (root-config, a micro-frontend, a shared library)
- **THEN** its package scope is `@cc-suite/*`, not `@comercial-castro/*` or any other tenant name

#### Scenario: API metadata identifies the platform
- **WHEN** `docs/api-spec.yml` declares the API title, description, or contact information
- **THEN** these fields identify "CC Suite", not a specific tenant

### Requirement: Tenant identity never hardcoded as a platform default
No platform source file, build configuration, or compiled artifact SHALL contain a tenant identifier (e.g., `comercial-castro`) as a hardcoded default, constant, or fallback value. Tenant identifiers SHALL only exist as data resolved at runtime (from the request) or stored in `tenant_config`.

#### Scenario: Build-time environment file
- **WHEN** a platform build configuration file (e.g., `index.ejs`, `environment.ts`) is inspected
- **THEN** it contains no hardcoded tenant identifier string

#### Scenario: A new tenant is onboarded
- **WHEN** a second tenant is added to `tenant_config`
- **THEN** no platform source file requires modification to recognize the new tenant

### Requirement: Historical and tenant-scoped mentions remain unaffected
References to "Comercial Castro" that describe the tenant itself — its data, its row in `tenant_config`, example scenarios naming it as a concrete tenant, or narrative/historical context — SHALL remain unchanged. This requirement applies only to platform-level identifiers, not to tenant data or tenant-scoped documentation content.

#### Scenario: Spec scenario names a real tenant as an example
- **WHEN** a spec scenario illustrates behavior using "Comercial Castro" as a concrete example tenant
- **THEN** that reference is left as-is and is not considered a violation of platform identity rules
