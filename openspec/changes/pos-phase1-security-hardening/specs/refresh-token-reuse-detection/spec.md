# Capability: refresh-token-reuse-detection

Families of refresh tokens, a recorded reason for every revocation, and revocation of the family when a rotated token is replayed. Rationale in `design.md` D3. Extends `pos-admin-tenant-lifecycle` spec `issuer-and-first-administrator` (refresh behaviour) without changing its answers.

## ADDED Requirements

### Requirement: Every refresh token belongs to a family and records why it was revoked
`refresh_token` SHALL have `family_id uuid NOT NULL` and `revoked_reason text` (null, `rotated`, `suspended` or `reuse_detected`), with a check that a reason implies `revoked_at`. Sign-in SHALL create a new family; rotation SHALL keep the family and set `revoked_reason = 'rotated'` on the presented row; the suspension transaction SHALL set `revoked_reason = 'suspended'` on every live row of the tenant. Rows that existed before changeset `0023-refresh-token-family.sql` SHALL each have their own family and keep a null reason.

#### Scenario: Sign-in starts a family
- **WHEN** a user signs in twice
- **THEN** the two refresh rows SHALL have different `family_id` values

#### Scenario: Rotation keeps the family
- **WHEN** a token is rotated three times
- **THEN** the four rows SHALL share one `family_id`, the first three SHALL have `revoked_reason = 'rotated'` and the last SHALL have `revoked_at` null

#### Scenario: Suspension records its reason
- **WHEN** a tenant with 3 live refresh tokens is suspended
- **THEN** the 3 rows SHALL have `revoked_reason = 'suspended'`

#### Scenario: Existing rows are migrated without an UPDATE
- **WHEN** the DB test inserts 10,000 `refresh_token` rows with the pre-0023 schema, applies 0023, and reads them
- **THEN** every row SHALL have a non-null `family_id`, all 10,000 SHALL be distinct, and `revoked_reason` SHALL be null for all

#### Scenario: Reason without revocation is refused
- **WHEN** a row is updated with `revoked_reason = 'rotated'` and `revoked_at` null
- **THEN** the database SHALL reject it with a check violation

#### Scenario: Isolation harness
- **WHEN** the isolation harness runs
- **THEN** `refresh_token` SHALL still be tenant-scoped with forced RLS, a tenant A session SHALL NOT read or update a family of tenant B, and the role privilege matrix SHALL show `admin_app_platform` with `UPDATE` on `revoked_at` and `revoked_reason` only

### Requirement: Replaying a rotated token revokes its family
When a refresh request presents a row whose `revoked_reason` is `rotated` and whose `revoked_at` is at least `REFRESH_REUSE_GRACE_SECONDS` (default 10) before now, and the tenant is active, the system SHALL in one committed transaction set `revoked_at` and `revoked_reason = 'reuse_detected'` on every row of the family that is still live, and write one audit row `auth.refresh_reuse_detected` (actor type `system`, target type `identity_user`, target id the user id, change `revoked_tokens` with the count), and SHALL then answer `401 INVALID_REFRESH_TOKEN` with the same body as any invalid token. The audit row SHALL hold no token, hash or family id.

#### Scenario: Replay after 30 s kills the family
- **WHEN** token T1 is rotated to T2, T2 to T3, 30 s pass, and T1 is presented
- **THEN** the answer SHALL be 401 `INVALID_REFRESH_TOKEN`, T3 SHALL have `revoked_reason = 'reuse_detected'`, presenting T3 SHALL answer 401, and one audit row `auth.refresh_reuse_detected` with `revoked_tokens` 1 SHALL exist

#### Scenario: The revocation survives the refusal
- **WHEN** the replay above is answered
- **THEN** a separate connection SHALL read T3 as revoked (the change committed before the 401 was raised)

#### Scenario: Retry inside the grace is not reuse
- **WHEN** T1 is rotated to T2 and T1 is presented again 5 s later
- **THEN** the answer SHALL be 401 `INVALID_REFRESH_TOKEN`, T2 SHALL remain live, and no audit row SHALL be written

#### Scenario: Other families of the same user are untouched
- **WHEN** a user has two families A and B and a rotated token of A is replayed after 30 s
- **THEN** every live row of A SHALL be revoked and every live row of B SHALL remain live (default, OQ-E2-1)

#### Scenario: Other tenants are untouched
- **WHEN** a rotated token of tenant A is replayed
- **THEN** no row of tenant B SHALL change (checked by counting live rows of tenant B before and after)

#### Scenario: Unknown token is not reuse
- **WHEN** a token with a valid shape that matches no row is presented
- **THEN** the answer SHALL be 401, no audit row SHALL be written, and no row SHALL change

#### Scenario: Legacy revoked rows never trigger detection
- **WHEN** a row has `revoked_at` set and `revoked_reason` null and is presented
- **THEN** the answer SHALL be 401 and no family SHALL be revoked

#### Scenario: A token revoked by suspension never triggers detection
- **WHEN** a tenant is suspended, reinstated, and a token revoked by the suspension is presented
- **THEN** the answer SHALL be 401, the user's other live tokens (issued after reinstatement) SHALL remain live, and no audit row SHALL be written

#### Scenario: Status checks keep their order
- **WHEN** a rotated token of a suspended tenant is replayed
- **THEN** the answer SHALL be the existing suspended-tenant refusal and no family SHALL be revoked

#### Scenario: Response does not reveal reuse
- **WHEN** the body of a reuse refusal is compared byte for byte with the body of a refusal for an unknown token
- **THEN** they SHALL be equal except for the correlation id header

#### Scenario: Grace is configurable and validated
- **WHEN** `REFRESH_REUSE_GRACE_SECONDS` is 0
- **THEN** config loading SHALL fail naming the variable (a zero grace would turn every retry into a revocation); a value of 30 SHALL be accepted and SHALL move the boundary of the scenarios above

### Requirement: Rotation and replay are serialised per family
Both the rotation path and the reuse path SHALL read the presented row without a lock to learn its family, take `pg_advisory_xact_lock` on a key derived from the family id, and only then lock and re-check the presented row, so that the two cannot deadlock and no live row of a family remains after a detected reuse commits.

#### Scenario: Parallel rotation and replay never deadlock and never leave a live row
- **WHEN** a test repeats 50 times: rotate the head of a family and replay an old token (older than the grace) of that family in parallel
- **THEN** no run SHALL fail with a deadlock or serialization error, and in every run either the replay revoked the family and the rotation was refused or the rotation completed first and the replay then revoked the new head; no live row of the family SHALL remain once both have finished

#### Scenario: Two parallel rotations of the same live token
- **WHEN** two refresh requests with the same live token run at once
- **THEN** exactly one SHALL answer 200 and the other SHALL answer 401 without revoking the family (the second sees a row rotated less than the grace ago)

#### Scenario: Lock order is fixed
- **WHEN** the code of `refresh` is read by a test that records query order with a spy pool
- **THEN** the advisory lock statement SHALL come before any `FOR UPDATE` on `refresh_token`
