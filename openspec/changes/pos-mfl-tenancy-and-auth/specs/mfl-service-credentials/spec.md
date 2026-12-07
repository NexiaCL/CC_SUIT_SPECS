# Capability: mfl-service-credentials

`packages/cloud-kit/src/service-credential/` (verify) and `services/fiscal-config/src/credentials/` (mint). Detail in `design.md` D5. Answers OQ-AP-5 of E7b and applies S-1 amendment A-23 (two audiences).

## ADDED Requirements

### Requirement: Format and minting
`instanceCredential` SHALL be a compact JWS signed with ES256, header `typ` `mfl-instance+jwt`, with the claims `iss` `mfl-fiscal-config`, `aud`, `sub`, `tenant_id`, `scopes`, `iat`, `exp`, `jti` and one kind claim. `aud` SHALL be exactly one of `mfl-outbox` and `mfl-fiscal-config` (one audience per credential, one credential per target, S-1 amendment A-23). For `mfl-outbox`, `sub` SHALL be the instance id, `instance_kind` SHALL be `cloud` and `scopes` SHALL be a subset of `outbox.relay`, `outbox.registry.read`, `outbox.registry.write`, `outbox.status.read`. For `mfl-fiscal-config` with `instance_kind` `cloud`, `scopes` SHALL be a subset of `fiscal.bundle.read` and `fiscal.bundle.acknowledge`. For `mfl-fiscal-config` with `subject_kind` `outbox` (no `instance_kind`, `sub` equal to `outbox`), `scopes` SHALL be `fiscal.ledger.write`. `mintInstanceCredential` SHALL set `exp` to `iat` plus the configured lifetime (default 2,592,000 seconds) and SHALL reject a scope that does not belong to the audience and kind.

#### Scenario: Mint and verify per audience
- **WHEN** a credential is minted for a tenant and an instance with audience `mfl-outbox`, another with audience `mfl-fiscal-config` and kind `cloud`, and a third with `subject_kind` `outbox`, and each is verified with the public JWK
- **THEN** each principal SHALL carry the tenant, the subject, its kind, its audience and its scopes

#### Scenario: Lifetime
- **WHEN** a credential of either audience is minted at `iat` T with the default lifetime
- **THEN** `exp - iat` SHALL equal 2,592,000 (30 x 86,400)

#### Scenario: Unknown scope
- **WHEN** `mint` receives scope `outbox.admin`, or scope `outbox.relay` for audience `mfl-fiscal-config`
- **THEN** it SHALL reject and nothing SHALL be signed

#### Scenario: Two audiences in one credential
- **WHEN** `mint` is asked for a credential that lists both audiences
- **THEN** it SHALL reject and nothing SHALL be signed

### Requirement: Verification is stateless and strict
`verifyInstanceCredential(token, { audience, requiredScope, instanceKind | subjectKind })` SHALL check signature, `typ`, `iss`, `aud` equal to the expected audience, `exp`, `nbf` skew of 60 seconds, the kind claim (`instance_kind` `cloud` or `subject_kind` `outbox`) and the required scope, SHALL refuse a user token or a device token, and SHALL be refused by the user and device verifiers.

#### Scenario: Cross-use
- **WHEN** a user token, a device token and an instance credential are each presented to the other two verifiers
- **THEN** all 6 combinations SHALL be refused with `UNAUTHENTICATED`

#### Scenario: Audience mismatch
- **WHEN** a credential of audience `mfl-outbox` is verified for audience `mfl-fiscal-config`, and the reverse
- **THEN** both SHALL be refused with `UNAUTHENTICATED`

#### Scenario: Kind mismatch
- **WHEN** a credential of audience `mfl-fiscal-config` with `subject_kind` `outbox` is verified for the cloud bundle operations (`instance_kind` `cloud` expected), and the reverse for `applyLedgerEvents`
- **THEN** both SHALL be refused with 403 `SCOPE_VIOLATION`

#### Scenario: Missing scope
- **WHEN** a credential with scope `outbox.status.read` is verified for `outbox.relay`
- **THEN** the answer SHALL be 403 `SCOPE_VIOLATION`

#### Scenario: Expired and rotated key
- **WHEN** the credential is one second past `exp`, or signed by a key not in `MFL_SERVICE_VERIFY_JWKS`
- **THEN** it SHALL be refused

### Requirement: Key handling
The signing key SHALL be resolved through a port from `MFL_SERVICE_SIGNING_KEY_REF`, SHALL never be logged or returned, and the verification JWK SHALL be public members only. The CLI `credential:mint` SHALL take `--audience` (required), SHALL print the credential once and SHALL not write it to a file.

#### Scenario: No private member
- **WHEN** a private member `d` is present in `MFL_SERVICE_VERIFY_JWKS`
- **THEN** startup SHALL fail

#### Scenario: Log scan
- **WHEN** mint and verify run with a recording logger
- **THEN** no recorded string SHALL contain the token, the key reference value or the `d` member
