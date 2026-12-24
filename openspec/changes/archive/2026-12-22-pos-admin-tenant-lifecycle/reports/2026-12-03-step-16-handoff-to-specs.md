# Step 16.3 Handoff - roadmap tests and open questions

- Date: 2026-12-03
- Change: pos-admin-tenant-lifecycle
- Agent: cc-admin-agent (factory job 005-pos-admin-tenant-lifecycle)

The specs workspace (`docs/pos-platform/`, roadmap, `answers.md`) was not edited by this change. This note says what to update there.

## Roadmap tests of increment 1.0 (design table)

All six are green on a local PostgreSQL 16.16 (full `npm run verify`, see the step 13 report).

| # | Roadmap test | Test that proves it |
|---|---|---|
| 1 | A tenant created by one staff member stays pending until a second approver activates it | `CC_SUIT_ADMIN/src/tenants/tenant-lifecycle.db.test.ts` "keeps the tenant pending while nobody decides", "lets ben approve", "SELF_APPROVAL_FORBIDDEN" |
| 2 | Activation emits one tenant-activated event with the country profile version | `src/events/lifecycle-events.db.test.ts` "writes exactly one tenant-activated event with profile version 1 ..."; the curl run shows the event with `country_profile_version` 1 |
| 3 | Replaying the event creates no second partition (idempotent on event id) | Producer side: `src/events/relay.db.test.ts` (same `event_id` and content after a failed mark) and `test-support/k1/replay-kit.test.ts`. The consumer side belongs to the master, increment 1.1, which uses the replay kit |
| 4 | A suspended tenant's token is rejected at the issuer | `src/issuer/tenant-auth.db.test.ts` "answers 403 TENANT_SUSPENDED after suspension", "answers 403 TENANT_SUSPENDED for a suspended tenant with valid credentials", "revokes all 3 live refresh tokens ..." |
| 5 | Two tenants cannot read each other's records in the admin API | `src/tenant-self/tenant-self.db.test.ts`, `tests/isolation/admin-harness.isolation.test.ts`, `tests/isolation/admin-tenant-read-path.isolation.test.ts` (200 concurrent requests, zero foreign rows; result file `CC_SUIT_ADMIN/reports/poc-2-admin-tenant-read-path-2026-12-03.json`) |
| 6 | A user without the sales role cannot create a tenant | `tenant-lifecycle.db.test.ts` "answers 403 FORBIDDEN for ben/carla/dora and writes no tenant or audit" |

## Open questions OQ-A1 to OQ-A11

| OQ | Status after this change |
|---|---|
| A1 issuer implementation and algorithm | Default taken: in-process issuer, RS256, `KeyStore` port with a local file adapter. K2 consumers see only claims and the key set. Still open as a question for the managed service |
| A2 staff roles and permission matrix | Matrix of design D4 implemented unchanged (`src/auth/permissions.ts`, table-driven test). Confirmation still needed from the business |
| A3 how a consumer gets profile content from a pinned version | Unchanged, open. The unit stores code, version, status and an unused `content_hash` only |
| A4 multi-factor authentication | Unchanged, open. Not implemented; must close before staging |
| A5 service authentication of K1 pull and K6 | Dev adapter only (`X-Service-Key`, `ServiceCallerAuthenticator` port). IAM adapter open |
| A6 deployment shape | Handlers are plain functions over ports plus a `node:http` dev server; the packaging question is open. The pool lifecycle per container is open |
| A7 reading of roadmap test 5 | Reading of design D3 implemented: vendor staff see all tenants, isolation applies to `/tenant/*` and tenant-user data. Confirmation open |
| A9 reinstatement by two people, abandoning a pending tenant | Two people for reinstatement implemented. No cancel endpoint for a pending tenant: a rejected request can be reopened. Open |
| A10 invitation channel | `InvitationSender` port, local file mailbox adapter, failed send is audited and the invitation can be reissued. Channel and retry policy open |
| A11 plans and entitlement keys | `standard-example` seed stays an example; keys are data (a changeset adds one, tested with `module.reports`). Open until Q10 |

## New open questions found while building

- **OQ-A12** The audit table belongs to the platform role, so actions done in a tenant transaction (invitation acceptance) write their audit record in a second transaction right after the tenant transaction commits. The audit and the change are therefore not atomic for that one action. Options: grant the tenant role INSERT on a separate tenant-visible audit table, or accept a transactional outbox for audit.
- **OQ-A13** Token verification reads the public key from `signing_key` on every call (one platform-role query). A short in-memory cache keyed by `kid` with the key-set max-age would remove it; it needs a rule for rotation and retirement.
- **OQ-A14** Staff tokens are not checked against `platform_user.status` after issue (lifetime 900 s) and there is no staff refresh or revocation. Disabling a staff user takes effect at the next sign-in.
- **OQ-A15** The outbox relay assumes one instance (no lock); a second instance would publish duplicates, which is allowed by at-least-once but loses the strict order guarantee across instances.
- **OQ-A16** Reissuing an invitation for a tenant whose first administrator already accepted creates a pending invitation whose acceptance fails with `USER_ALREADY_EXISTS`. Whether reissue should be refused or should reset the password is not specified.
- The brief for this job named a device-credential port with a fake; this change has no device-credential task (the POS unit owns device identity), so none was built.

## Spec text corrected (AGENTS.md section 7)

Three scenario sentences in this change were made consistent with the tested behaviour; see the step 13 report.
