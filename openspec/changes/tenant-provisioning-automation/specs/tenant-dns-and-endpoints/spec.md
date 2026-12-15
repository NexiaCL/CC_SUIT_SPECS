## ADDED Requirements

### Requirement: Hosted zone per customer
The system SHALL create a Route53 hosted zone `<alias>.<base-domain>` for each tenant, with `nexia.cl` as the default base
domain from configuration, and SHALL delegate it with NS records in the parent zone.

#### Scenario: Zone and delegation
- **WHEN** the step `dns-zone` succeeds for `comercialcastro`
- **THEN** the zone `comercialcastro.nexia.cl` exists and the parent zone holds NS records pointing to it

#### Scenario: Names inside the zone are independent
- **WHEN** a record is added or removed in `comercialcastro.nexia.cl`
- **THEN** no record of `lan.nexia.cl` changes

### Requirement: Reserved aliases
The system SHALL reject as tenant alias any of `www`, `api`, `admin`, `pos`, `mfl`, `maestra`, `status`, `mail`, and
SHALL keep the alias immutable once a run exists for the tenant.

#### Scenario: Reserved alias
- **WHEN** staff create a tenant with alias `api`
- **THEN** the request is rejected with a validation error

### Requirement: Endpoint naming
The system SHALL publish the tenant admin console at `admin.<alias>.<base-domain>`, the tenant admin API at
`api.<alias>.<base-domain>` and the Maestra API at `maestra.<alias>.<base-domain>`. The zone apex `<alias>.<base-domain>`
and the names `pos.<alias>.<base-domain>` and `mfl.<alias>.<base-domain>` SHALL be reserved and not assigned.

#### Scenario: Names for a customer
- **WHEN** a run succeeds for `lan`
- **THEN** `admin.lan.nexia.cl`, `api.lan.nexia.cl` and `maestra.lan.nexia.cl` resolve and `lan.nexia.cl` and `pos.lan.nexia.cl` are unassigned

### Requirement: Certificates per customer
The system SHALL request an ACM certificate for `<alias>.<base-domain>` and `*.<alias>.<base-domain>` validated by DNS in
the customer zone, one in `us-east-1` for CloudFront and one in the stack region for API Gateway. The step SHALL wait until
both are issued or fail on timeout.

#### Scenario: Certificates issued
- **WHEN** validation records exist in the customer zone
- **THEN** both certificates reach `ISSUED` and their ARNs are recorded for the stack steps

### Requirement: API custom domains
Each per-customer API stack SHALL create an API Gateway custom domain with the regional certificate and a Route53 alias
record in the customer zone.

#### Scenario: API resolves
- **WHEN** the tenant admin API stack of `lan` is deployed
- **THEN** `api.lan.nexia.cl` answers the health route over HTTPS
