# terminal-access-and-audit Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-terminal-registry. Update Purpose after archive.
## Requirements
### Requirement: Token verification and key set transport (shared by every route of the unit)
The unit SHALL verify `iss`, header `typ` and `nbf` of tenant tokens, SHALL fetch the key set only over `https` (plain
`http` only to `localhost` or `127.0.0.1` in the `local` stage) with a timeout and a size cap, and SHALL require a service key of at least 32 characters.

#### Scenario: Wrong issuer, type or not-before
- **WHEN** a correctly signed token has another `iss`, a header `typ` other than `JWT`, or an `nbf` in the future beyond 60 seconds
- **THEN** the response SHALL be 401 `TOKEN_INVALID`

#### Scenario: Key set URL
- **WHEN** `KEYSET_URL` is `http://issuer.example` outside local, or the response is larger than the cap, or the issuer does not answer within the timeout
- **THEN** the configuration SHALL be refused at load, or the fetch SHALL fail closed with 401, and a failed first fetch SHALL not be retried on every request

#### Scenario: Short service key
- **WHEN** `K3_SERVICE_KEY` has fewer than 32 characters
- **THEN** the configuration SHALL be refused naming the variable and never its value

#### Scenario: Malformed percent-encoding
- **WHEN** a path contains `%zz`
- **THEN** the response SHALL be 400 `BAD_REQUEST`, not 500

