## ADDED Requirements

### Requirement: Multi-provider JWT validation in Lambda Authorizer
The Lambda Authorizer SHALL validate JWT tokens from any of the three supported providers (Keycloak, Google, custom) by inspecting the `iss` (issuer) claim. It SHALL resolve the correct public key or JWKS endpoint based on the issuer and verify the token signature and expiry.

#### Scenario: Valid Keycloak JWT
- **WHEN** a request arrives with a Keycloak-issued JWT (`iss` matches tenant's Keycloak realm URL)
- **THEN** the Authorizer fetches Keycloak JWKS, verifies the RS256 signature and expiry, and returns an Allow policy

#### Scenario: Valid Google JWT
- **WHEN** a request arrives with a Google-issued JWT (`iss` is `accounts.google.com` or `https://accounts.google.com`)
- **THEN** the Authorizer fetches Google JWKS (`https://www.googleapis.com/oauth2/v3/certs`), verifies the RS256 signature and expiry, and returns an Allow policy

#### Scenario: Valid custom JWT
- **WHEN** a request arrives with a custom JWT (`iss` matches the platform's own issuer domain)
- **THEN** the Authorizer retrieves the tenant's public key from Secrets Manager, verifies the RS256 signature and expiry, and returns an Allow policy

#### Scenario: Expired JWT (any provider)
- **WHEN** a request arrives with a JWT whose `exp` claim is in the past
- **THEN** the Authorizer returns a Deny policy regardless of the provider

#### Scenario: Tampered JWT signature
- **WHEN** a request arrives with a JWT that has a valid structure but an invalid signature
- **THEN** the Authorizer returns a Deny policy

#### Scenario: Unknown issuer
- **WHEN** a request arrives with a JWT whose `iss` does not match any known provider for the tenant
- **THEN** the Authorizer returns a Deny policy and logs a warning with the unknown issuer value

---

### Requirement: JWKS key caching
The Lambda Authorizer SHALL cache public keys (JWKS) in Lambda memory with a TTL of 5 minutes to avoid fetching keys on every request.

#### Scenario: Cache hit within TTL
- **WHEN** the Authorizer processes a request and cached JWKS keys are less than 5 minutes old
- **THEN** it verifies the token using cached keys without making an external HTTP call

#### Scenario: Cache miss or expired
- **WHEN** the Authorizer processes a request and JWKS cache is empty or older than 5 minutes
- **THEN** it fetches fresh JWKS from the provider's endpoint, updates the cache, and verifies the token

#### Scenario: JWKS endpoint unreachable
- **WHEN** the external JWKS endpoint returns an error or times out
- **THEN** the Authorizer uses the last known cached keys if available (stale-while-revalidate); if no cache exists, it returns a Deny policy and logs an error

---

### Requirement: Tenant resolution in Authorizer
The Authorizer SHALL resolve the tenant from the JWT `iss` claim or from the API Gateway request context (subdomain/path prefix) before determining which JWKS endpoint or public key to use.

#### Scenario: Tenant resolved from JWT issuer
- **WHEN** the `iss` claim contains the tenant identifier (e.g., `https://auth.tenant-abc.platform.com`)
- **THEN** the Authorizer matches it to the correct tenant config without additional request headers

#### Scenario: Tenant resolved from request context
- **WHEN** the `iss` is a generic provider (Google) and the subdomain or `X-Tenant-ID` header identifies the tenant
- **THEN** the Authorizer uses the `X-Tenant-ID` value (or subdomain) to load the tenant config

---

### Requirement: Auth context propagation to Lambda handlers
After successful authorization, the Authorizer SHALL inject `tenantId`, `userId`, and `authProvider` into the API Gateway request context so downstream Lambda handlers can access them without re-parsing the JWT.

#### Scenario: Authorized request context
- **WHEN** the Authorizer allows a request
- **THEN** the Lambda handler receives `event.requestContext.authorizer.tenantId`, `.userId`, and `.authProvider`

#### Scenario: Handler accesses tenant ID
- **WHEN** a Lambda handler processes a business operation
- **THEN** it reads `tenantId` from the authorizer context (not from the JWT) to scope all DB queries

---

### Requirement: Authorizer backward compatibility
The refactored Authorizer SHALL remain fully backward compatible with existing Keycloak tokens used by current Comercial Castro tenants, with no changes required to client code.

#### Scenario: Existing Keycloak token continues to work
- **WHEN** a Comercial Castro user makes an API call with an existing Keycloak JWT
- **THEN** the Authorizer validates it successfully and returns an Allow policy, identical to current behavior
