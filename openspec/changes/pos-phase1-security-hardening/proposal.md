# Phase 1 security hardening, leftovers (E2): public endpoint throttling, throttle retention, refresh-token reuse, support-grant key, edge notes

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E2 of `architecture.md`. Gate change before Phase 2 ships anything to a non-local stage.

- **Target repos**: `../CC_SUIT_ADMIN` (all code), `../CC_SUIT_TENANT_ADMIN` (one documentation file). Domain agents: `cc-admin-agent`, `cc-tenant-admin-agent`. `../CC_SUIT_MAESTRA` is not touched (see "Leftover inventory").
- **Roadmap increment**: gate before 2.1 (`architecture.md` row E2; round 1 security review `factory/jobs/round-1-security-review.md`).
- **Wave**: 0, lane 0C, after E0 and E1 (E1 and E2 edit the same ADMIN token and config files, so they are strictly sequential). **Depends on**: E1. **Depended on by**: nothing in Phase 2 waits for it, but `architecture.md` Placement says shared cloud plumbing is copied from TENANT_ADMIN "after E2"; this change does not change that plumbing (no TENANT_ADMIN code), so the copy may start from E1.
- **Frozen inputs** (read only): `openspec/changes/pos-device-credential-k2-extension/` (E1: device routes `POST /device/v1/tokens`, tables `device_credential` and `device_proof_seen`, changesets 0019 and 0020, `src/tokens/token-service.ts` additions, K2 contract files `contracts/k2/**`); `openspec/changes/pos-admin-tenant-lifecycle/` (design D9, D10, D11, D14, spec `sign-in-protection`, tasks group 17, report `reports/2026-12-03-step-17-security-hardening.md`); `openspec/changes/pos-tenant-admin-terminal-registry/reports/2026-12-03-step-19-security-hardening.md`; `openspec/changes/pos-serverless-v3-alignment/` (task group M14, spec `maestra-auth-hardening`); `factory/jobs/round-1-security-review.md`.
- **Owned paths** (amends `parallel-plan.md` section 6 row E2, which says "files named in M-1 to M-6 and L-1, L-4, L-8"; those findings are closed, the real list is below): ADMIN `src/auth/{signin-throttle,signin-throttle-retention,enforce-signin-limit}.ts` and tests, `src/issuer/refresh-family.ts` (new) and test, `scripts/throttle-cleanup.ts` (new), `package.json` (script `throttle:cleanup` only), `tests/docs/**` (new), `src/issuer/{tenant-auth,key-service,jwks-handler}.ts` and tests, `src/tokens/token-service.ts` and test, `src/support-grants/{handlers,verify-support-grant}.ts` and tests, `src/tenants/lifecycle.ts` and test, `src/handlers/{cleanup.ts,cleanup.test.ts,serverless-config.test.ts,runtime.ts}`, `src/config/index.ts` and `load-config.test.ts`, `src/app/{compose,deps}.ts`, `serverless.yml`, `serverless/params.*.yml`, `db/changelog/changes/0021-*.sql` to `0023-*.sql`, `tests/isolation/admin-registry.ts`, `tests/db/roles.db.test.ts`, `docs/{api.md,security-infra.md}`, `CLAUDE.md`, `.env.example`; TENANT_ADMIN `docs/security-pin.md`. Several of these are also in the E1 list; E2 runs after E1 is merged, so the edits are sequential, never concurrent.

## Why

Jobs 023 (TENANT_ADMIN) and 024 (ADMIN) closed the round 1 findings M-1 to M-6 and L-1, L-2, L-5 to L-9 and part of L-3, L-4 and L-7. Their own notes list what they left: design D14 of `pos-admin-tenant-lifecycle` says "Not done here: API Gateway throttling and WAF rules, MFA for staff, throttling of `/auth/refresh` and `/auth/invitations/accept`, cleanup of old throttle rows, refresh-token reuse detection, separate key for support grants". The review text asked for each of them:

- M-4 asked for a throttle on `/auth/refresh` and `/auth/invitations/accept` and an API Gateway throttle or a WAF rule on the sign-in routes.
- L-2 asked for refresh-token reuse detection ("a reused, already revoked refresh token is rejected but does not revoke the rotation chain, `tenant-auth.ts:239`").
- L-1 asked for a separate key (distinct `kid` and `use`) for support grants.
- The throttle table of M-4 grows by one row per unknown account key and source key and nothing removes them, and the keys are attacker-chosen (random emails).

Phase 2 adds device endpoints on the same Lambdas and a gateway in front of terminals (E1 adds `POST /device/v1/tokens`). Shipping those on top of an unthrottled refresh endpoint, an unbounded table and a grant key that is also published in the JWKS repeats the exposure the review flagged.

## What Changes

1. **Public endpoint throttling**: `POST /auth/refresh` and `POST /auth/invitations/accept` use the existing `signin_throttle` mechanism with two new source-only scopes (`refresh_source`, `invitation_source`), counted before any hashing or database read of the token, failures only (a success gives its attempt back), answering the same `429 TOO_MANY_ATTEMPTS` with `Retry-After`. New config `REFRESH_MAX_FAILURES_SOURCE` (default 20) and `INVITATION_MAX_FAILURES_SOURCE` (default 10), same window and lock steps as sign-in. Changeset 0021.
2. **Throttle retention**: a scheduled Lambda `throttleCleanup` (once a day) deletes `signin_throttle` rows that are unlocked and untouched for `SIGNIN_THROTTLE_RETENTION_SECONDS` (default 604,800), in bounded batches, with its own minimal environment (platform database only).
3. **Refresh-token reuse detection**: refresh tokens get a `family_id` and a `revoked_reason`. Presenting a token that was revoked by rotation, outside a short grace, revokes every live token of its family, writes the audit row `auth.refresh_reuse_detected`, and answers the same generic 401. The revocation survives the refusal (it commits before the error is raised). Changeset 0023.
4. **Separate support-grant signing key**: `signing_key.purpose` (`access` or `support_grant`), one active key per purpose, grant tokens signed and verified only with the grant key, the JWKS publishes only access keys, so a consumer that trusts the K2 key set can never validate a grant. Changeset 0022.
5. **Edge throttling notes** (infra items, no AWS resource is created): `docs/security-infra.md` in ADMIN with the routes, the application limits now in force, what an edge limit should add and the open facts to verify (AWS WAF protects API Gateway REST APIs and CloudFront but not HTTP APIs, [AWS WAF developer guide, "AWS WAF" page, accessed 2026-12-04, https://docs.aws.amazon.com/waf/latest/developerguide/waf-chapter.html], so the `httpApi` events of the three repos need CloudFront in front or a route-level throttle; both UNCONFIRMED for this stack). One pointer paragraph in TENANT_ADMIN `docs/security-pin.md` for `POST /device/v1/enrolments`.

## Leftover inventory (what is done, what this change does, what stays)

| Finding | State before E2 | E2 |
|---|---|---|
| M-1, M-2, M-3, M-5, M-6 (TENANT_ADMIN, MAESTRA) | Closed by job 023 (report step 19) and `pos-serverless-v3-alignment` M14 | Nothing |
| M-4 sign-in throttle (ADMIN) | Closed for `POST /platform/auth/token` and `POST /auth/token` (job 024) | Extended to refresh and invitation accept; cleanup added |
| M-4 "API Gateway throttle or WAF rule" | Not done (no `provider.httpApi.throttle` in Serverless 3, outside the repos) | Notes only (item 5) |
| M-4 "alert on `staff.signin_failed` bursts", "MFA for staff" | Not done (MFA is OQ-A4 of `pos-admin-tenant-lifecycle`) | Not in E2. Alert threshold goes into the infra notes. MFA stays OQ-A4 |
| M-1 second layer (gateway throttle on `/device/v1/enrolments`) | Not done | Notes only |
| L-1 separate support-grant key | Not done | Item 4 |
| L-2 refresh-token reuse detection | Not done (the console part, memory-only token and CSP, is closed) | Item 3 |
| L-3 secrets read at run time, per-function IAM (TENANT_ADMIN, MAESTRA; ADMIN has per-function environment) | Not done outside ADMIN | Not in E2: IAM roles and parameter ARNs depend on the infrastructure owner (OQ-SA1 of `pos-serverless-v3-alignment`). Listed in the infra notes with the review's fix text |
| L-4 TENANT_ADMIN adapter factory and `deviceCredentialDevKey` | Dev credential removed by E1 (task T5.2); factory guard exists in `runtime.ts` | Nothing |
| L-7 trace and screenshot settings | Closed for the three consoles (jobs 023, 024; MAESTRA M14) | Nothing |

MAESTRA: its findings M-6, L-1, L-4, L-5, L-8 are closed by M14 (all tasks ticked) and it has no leftover in the list above, so E2 has no MAESTRA path.

## Capabilities

### New Capabilities

- `public-endpoint-throttling`: source throttle for refresh and invitation accept.
- `throttle-retention`: the cleanup Lambda and its rules.
- `refresh-token-reuse-detection`: families, reasons, detection, grace, audit, concurrency.
- `support-grant-signing-key`: key purpose, JWKS filter, rotation per purpose.
- `edge-throttling-notes`: the infra notes document and the checks that keep it true.

### Modified Capabilities

None as a delta against another change. These requirements extend `pos-admin-tenant-lifecycle` specs `sign-in-protection`, `issuer-and-first-administrator`, `support-access-grant-stub` and `token-contract-k2` without editing them; this change is archived after that one (no delta files are written, the folders are new capabilities).

## Impact

- ADMIN: 3 changesets, 1 new Lambda, new config variables (all with defaults), one new 429 on two routes that could answer 401 or 200 before, one column set on `refresh_token`, one column on `signing_key`, JWKS content unchanged for access keys. `contracts/k2/` is not changed (the key set content is the same; claims are the same).
- K2 consumers (TENANT_ADMIN, MAESTRA, MFL, POS): none changes. The JWKS keeps listing the same access keys.
- Console behaviour: a console that refreshes with a token already used by another tab inside the grace gets 401, as before; outside the grace it also loses the whole session family (intended).
- Risk: reuse detection can sign out a legitimate user after a lost response (the client retries with the old token). The grace and the client's single-flight refresh (`pos-tenant-admin-console-web`) bound it; see design D3 and OQ-E2-2.
