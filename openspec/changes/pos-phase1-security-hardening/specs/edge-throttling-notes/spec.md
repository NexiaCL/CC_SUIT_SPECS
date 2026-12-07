# Capability: edge-throttling-notes

Infra items recorded as documentation, no AWS resource is created. Rationale in `design.md` D5.

## ADDED Requirements

### Requirement: One document lists the public routes, their limits and the edge facts to verify
`CC_SUIT_ADMIN/docs/security-infra.md` SHALL contain: a table of every public or unauthenticated route of ADMIN (`POST /platform/auth/token`, `POST /auth/token`, `POST /auth/refresh`, `POST /auth/invitations/accept`, `GET /.well-known/jwks.json`, and the E1 routes `POST /device/v1/tokens`), each with the application control and its variable and default; the review's edge fix text; the facts to verify with the marker UNCONFIRMED and the source to add to `docs/pos-platform/sources.md`; the alert list without invented thresholds; and the leftover infra items (L-3 IAM and run-time secrets for TENANT_ADMIN and MAESTRA, a separate KMS key for grants, `POST /device/v1/enrolments`, MFA for staff OQ-A4). It SHALL state that AWS WAF does not protect API Gateway HTTP APIs according to the AWS WAF developer guide page of 2026-12-04, and that all three repos use `httpApi`.

#### Scenario: Every listed route exists and the public set is complete
- **WHEN** a test reads `ALL_ROUTES` of `src/app/routes.ts` and the table of the document
- **THEN** each of the six named methods and paths SHALL exist in `ALL_ROUTES` and in the table, and the table SHALL list no route that is absent from `ALL_ROUTES`.

#### Scenario: Variable names and defaults match the code
- **WHEN** the test extracts the variable names and defaults in the table
- **THEN** each SHALL exist in `src/config/index.ts` with the same default

#### Scenario: Unconfirmed facts are marked
- **WHEN** the document is searched for the three edge facts (WAF scope, route-level throttle in Serverless 3.40, stage throttling sufficiency)
- **THEN** each SHALL carry the word `UNCONFIRMED` and the document SHALL name no threshold it did not derive from a variable of the code

#### Scenario: No secret or account id
- **WHEN** `check:secrets` and a test search the document for AWS account ids (12 digits), ARNs and key material markers
- **THEN** none SHALL be found

### Requirement: The enrolment route points to the same notes
`CC_SUIT_TENANT_ADMIN/docs/security-pin.md` SHALL gain one paragraph naming `POST /device/v1/enrolments`, its application limits (the caps of job 023, quoted from that file), and the pointer to `CC_SUIT_ADMIN/docs/security-infra.md` for the edge control. It SHALL change no behaviour.

#### Scenario: Paragraph present and no code change
- **WHEN** the E2 diff of TENANT_ADMIN is listed
- **THEN** it SHALL contain `docs/security-pin.md` only
