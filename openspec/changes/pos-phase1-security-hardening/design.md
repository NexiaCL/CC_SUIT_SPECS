# Design: Phase 1 security hardening, leftovers (E2)

Sources: `factory/jobs/round-1-security-review.md` (M-1, M-4, L-1, L-2, L-3), `openspec/changes/pos-admin-tenant-lifecycle/design.md` (D8 audit rule, D9 refresh and suspension, D10 key rotation, D11 support grants, D14), ADMIN code read on `main` (`8b1f406`): `src/auth/signin-throttle.ts`, `src/auth/enforce-signin-limit.ts`, `src/issuer/tenant-auth.ts` (`refresh`, `acceptInvitation`, `createRefreshToken`), `src/issuer/key-service.ts`, `src/tokens/token-service.ts`, `src/issuer/jwks-handler.ts`, `src/support-grants/handlers.ts` (line 149) and `verify-support-grant.ts`, `src/tenants/lifecycle.ts` (line 75), `db/changelog/changes/0012`, `0015`, `0018`, `serverless.yml` (`k1Relay`). E1 design D5, D12, OQ-E1-10. No tax or SII statement is made.

## Context

ADMIN has 18 changesets (0001 to 0018). E1 adds 0019 and 0020. E2 uses 0021, 0022 and 0023 (same numbering rule as E1: next free number at build time; if E1 used more, shift and update this file first).
The existing throttle (`SigninThrottle`) keeps one row per key in `signin_throttle`: scope, `key_hash` (HMAC with `SIGNIN_THROTTLE_KEY`), window, attempts, lock level, `locked_until`, `updated_at`. `reserve` upserts the row of each key in one transaction before the password hash, locking keys in scope order. `recordSuccess` deletes the account row and gives back one source attempt.
`refresh` runs everything inside `withTenant`; every refusal is a thrown `ApiError`, which rolls the transaction back. That is why today a reused token cannot change state: any write is undone by the refusal.

## Goals / Non-goals

Goals: close the four code leftovers with tests that fail before the change, write the edge items down so they are not lost, add no new contract or claim, keep every default configurable.
Non-goals: MFA (OQ-A4), an IAM or WAF resource, a new sign-in method, a logout route, a cleanup of `refresh_token` rows (not in the review; revoked rows are the evidence reuse detection needs until expiry), TENANT_ADMIN or MAESTRA code, any K2 claim.

## D1. Source-only throttle for `/auth/refresh` and `/auth/invitations/accept`

Why source only: a refresh token is 256 random bits (`newTenantToken`) and an invitation token likewise, so guessing is not the threat. The threats are unauthenticated CPU and database load (the accept route runs scrypt before it looks at the token: `acceptInvitation` hashes the password first) and replay of stolen or revoked tokens. A per-token key would let an attacker create one row per random token (unbounded growth), so there is none. A per-tenant key (the tenant id is inside the token) would let one source lock a tenant's refresh traffic. Source only is the smallest control that bounds load.

Design:
- `SigninKind` gains `'refresh' | 'invitation'`; their scopes are `refresh_source` and `invitation_source`. `SigninThrottle.reserveSource(kind, sourceAddress)` touches one key (same upsert, same lock steps, same `newlyLocked` result) and `recordSuccess` for these kinds gives back one source attempt (it never deletes a source row).
- Order in each handler: parse the body (cheap schema check, 422 on a malformed body as today), `reserveSource`, then the existing work. For `acceptInvitation` the `parseTenantToken` shape check and the `assertStrong` check stay before the hash; the throttle sits before `passwordHasher.hash`.
- Counting is of failures: the attempt is reserved first, and a success returns it, exactly as sign-in does. A burst of legitimate refreshes behind one NAT therefore does not use the budget; only refusals do. A refusal means any `ApiError` thrown after the reservation (unknown token, expired, revoked, reuse, suspended tenant).
- Defaults (assumptions, no open question blocks): refresh 20 failures per source per 900 s, invitation accept 10 per source per 900 s, same lock steps as sign-in (60 s doubling to 86,400 s). Variables `REFRESH_MAX_FAILURES_SOURCE` and `INVITATION_MAX_FAILURES_SOURCE`, positive integers. The window and lock variables are shared with sign-in (`SIGNIN_WINDOW_SECONDS`, `SIGNIN_LOCK_BASE_SECONDS`, `SIGNIN_LOCK_MAX_SECONDS`). The numbers are working values, not measured.
- Answer: `429 TOO_MANY_ATTEMPTS`, message `Too many attempts, try again later`, header `retry-after`, the same body and CORS exposure as sign-in. No audit row for the lock of these scopes (the staff lock is audited once because staff is the highest privilege population; these scopes are public and noisy).
- Key: `sourceKeyOf(request.sourceIp)` (IPv6 reduced to /64, never `x-forwarded-for`), unchanged.
- Changeset 0021 replaces the check constraint on `signin_throttle.scope` (name `signin_throttle_scope_check`, the PostgreSQL default) with the six values; rollback restores the four. The table has no tenant column and no grant to the tenant role, so no RLS change; the isolation harness entry `signin_throttle` stays platform-scoped.

## D2. Retention of throttle rows

A row is useless when it is unlocked and its window has long expired. A row that is deleted too early resets `lock_level`, so the retention must exceed the longest lock.
- Rule: delete rows where `updated_at < now() - retention` and (`locked_until IS NULL` or `locked_until < now()`). Default retention 604,800 s (7 days), minimum accepted by config: `SIGNIN_LOCK_MAX_SECONDS + SIGNIN_WINDOW_SECONDS` (86,400 + 900 = 87,300 with defaults); a lower value fails at start-up with the variable name. The lock-level memory therefore lasts at least a full maximum lock after the last touch.
- Mechanism: `DELETE FROM signin_throttle WHERE ctid IN (SELECT ctid FROM signin_throttle WHERE <rule> ORDER BY updated_at LIMIT $n)` in a loop of batches of 1,000 (`$n` is a parameter) until a batch deletes fewer rows than the limit or `maxBatches` (default 100) is reached; the index `signin_throttle_updated_at_idx` supports it. Role `admin_app_platform` already holds `DELETE`.
- Lambda `throttleCleanup`: handler `dist/src/handlers/cleanup.handler`, schedule `rate(1 day)` with `enabled: ${param:schedulesEnabled}` (off on `local`, like `k1Relay`), environment limited to `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_PLATFORM_USER`, `DB_PLATFORM_PASSWORD`, `ADAPTERS`, `SIGNIN_THROTTLE_RETENTION_SECONDS`, `SIGNIN_WINDOW_SECONDS`, `SIGNIN_LOCK_MAX_SECONDS`. No tenant password, no service key, no `SIGNIN_THROTTLE_KEY` (the cleanup never needs the HMAC). `loadCleanupConfig` mirrors `loadRelayConfig`. The handler returns `{ deleted }`, logs the count and no key hash, and raises a run error when the database is unreachable so the scheduler records a failure. The `ADAPTERS` guard of `runtime.ts` applies (fails closed outside `local` for unfinished adapters, as for the relay).
- Also a script `npm run throttle:cleanup` (same function, for the local stage), like `relay:once`.
- Not in scope: `refresh_token`, `invitation`, `platform_audit` retention.

## D3. Refresh-token reuse detection

Tokens rotate on every use (`refresh` marks the presented row revoked and inserts a successor). A revoked token presented again is either a retry after a lost response, a race between two tabs, or a stolen copy being replayed (or the thief having already rotated and the owner now presenting the old one). The first two are benign.

Data (changeset 0023, `refresh_token`):
- `family_id uuid NOT NULL`: one family per sign-in; a rotation keeps it. Added with `DEFAULT gen_random_uuid()` and then the default is dropped, so every existing row gets its own family without an UPDATE (the migrator policy of `refresh_token` needs `app.tenant_id`, so a bulk UPDATE would touch zero rows). Index `(tenant_id, family_id)`.
- `revoked_reason text` with check `revoked_reason IN ('rotated', 'suspended', 'reuse_detected')` and check `revoked_reason IS NULL OR revoked_at IS NOT NULL`. Existing revoked rows keep a null reason ("legacy"): they never trigger reuse detection (we cannot tell why they were revoked).
- Grants: `admin_app_platform` gets `UPDATE (revoked_reason)` next to `UPDATE (revoked_at)` so the suspension transaction (`src/tenants/lifecycle.ts:75`) sets `revoked_reason = 'suspended'`. The tenant role keeps `SELECT, INSERT, UPDATE`.

Rules:
1. Sign-in creates a new family. Rotation inserts the successor with the same `family_id` and sets `revoked_reason = 'rotated'` on the presented row.
2. Presenting a row with `revoked_reason = 'rotated'` and `revoked_at <= now - REFRESH_REUSE_GRACE_SECONDS` is **reuse**. Default grace 10 s (an assumption: two tabs or a retry after a lost response arrive within seconds; UNCONFIRMED against the console's retry behaviour, OQ-E2-2). Inside the grace the request is an ordinary 401 `INVALID_REFRESH_TOKEN` with no side effect.
3. On reuse: every row of the family with `revoked_at IS NULL` gets `revoked_at = now` and `revoked_reason = 'reuse_detected'`, one audit row `auth.refresh_reuse_detected` is written (`actor_type` `system`, target `identity_user` with the user id, changes `{ revoked_tokens: <count> }`, no token, no hash, no family id of another tenant), and the answer is the same generic 401 as any invalid token (the body must not tell reuse from unknown).
4. The order of checks stays: unknown token, tenant status (suspended and not active are refused first, with their own codes, and cause no reuse action), then token state. A token revoked by `suspended` is refused as before and never triggers reuse.
5. **The revocation must commit although the request is refused.** `refresh` returns a result object from the transaction (`{ kind: 'rotated', ... }` or `{ kind: 'reuse' }`) and throws `invalidRefreshToken()` only after `withTenant` has committed. The same applies to the audit row.
6. **Concurrency.** The rotation of a live head and a replay of an older token of the same family can run at once. To make "no live row survives a detected reuse" hold in every interleaving without a deadlock, both paths use one order: (a) read the presented row without a lock to get `family_id`, (b) `pg_advisory_xact_lock(hashtextextended('refresh-family:' || family_id, 0))`, (c) `SELECT ... FOR UPDATE` the presented row and re-check its state (READ COMMITTED re-reads after waiting), (d) act. Locking the family before any row lock avoids the cycle (reuse holds the old row and waits for the head row; rotation holds the head row and waits for the family lock). After the lock, the reuse path's `UPDATE ... WHERE family_id = $1 AND revoked_at IS NULL` is a new statement and sees a head inserted by a rotation that committed first.
7. Bound on exposure: the thief's last access token lives at most `ACCESS_TOKEN_TTL_SECONDS` (default 900 s) after detection. This is the same bound the issuer already states for suspension (D9).
8. Whether detection revokes the family (default) or every refresh token of the user: the review text says "all tokens of the user". Family-only avoids signing the user out of other devices because one session leaked, and is the usual rotation-chain rule; OQ-E2-1 asks. Switching is one `WHERE` clause (`user_id` instead of `family_id`) and one scenario.

## D4. Separate key for support grants

Today `TokenService.signDocument(typ, payload)` signs access tokens (`typ` `JWT`) and grant tokens (`typ` `support-grant+jwt`) with the one active key, and `GET /.well-known/jwks.json` publishes it. Separation relies on `typ` and `aud` only (review L-1). A grant token carries no `aud`, so a consumer that checked only the signature and `exp` could accept it.

Design:
- Changeset 0022: `signing_key.purpose text NOT NULL DEFAULT 'access' CHECK (purpose IN ('access', 'support_grant'))`; drop `signing_key_one_active` and create `signing_key_one_active_per_purpose ON signing_key (purpose) WHERE status = 'active'`. Existing rows are `access`. `kid` prefix: `k<n>` for access (as today), `g<n>` for grants, numbered per purpose.
- `KeyService`: `activeSigningKey(purpose)`, `findPublicKey(kid)` returns `{ jwk, purpose }`, `rotateKeys(purpose = 'access')`, `retireKeys()` retires per purpose (access: token lifetime plus key-set max-age, as today; grant: `SUPPORT_GRANT_MAX_SECONDS`, because a grant signed by a retiring key stays valid until its `exp`), `ensureActiveKey()` creates the first key of each purpose that has none (at start-up on an existing database this creates the first grant key), `publishedKeys()` returns **access keys only**.
- `TokenService.signDocument(typ, payload)` picks the purpose from `typ`: `JWT` gives `access`, `support-grant+jwt` gives `support_grant`; any other `typ` throws (a programming error, no key is chosen by default). `verifyDocument(token, typ)` finds the key by `kid`, verifies the signature, then requires the key purpose to equal the purpose of the expected `typ`, otherwise `TOKEN_WRONG_TYPE` (same code as a `typ` mismatch today, so `verifySupportGrant` keeps its reasons).
- The grant private key lives in the same `KeyStore` as the access key with its own `kid` and reference (local: another file under the key folder; the AWS adapter, not built, should use a separate KMS key; noted in the infra notes).
- The grant public key is **not published** anywhere in this change. No unit verifies grants outside ADMIN yet (K6 stub, "enforcement in other units comes later"). When one does, it needs its own key-set route; that is a new contract (OQ-E2-3), not a JWKS addition.
- Transition: grants signed before the change used an access key. `verifySupportGrant` will refuse them (wrong purpose). No stage with live grants exists (deployed stages fail closed, `ADAPTERS=aws` is not built, review "nothing is exploitable in a deployed stage today"), and a grant lives at most 14,400 s, so no legacy path is written. UNCONFIRMED: if a stage with live grants exists, they must be re-approved.

## D5. Edge throttling notes (infra items)

`docs/security-infra.md` in ADMIN. It is documentation with tests that keep it consistent with the code (the route list and the variable names are read from `src/app/routes.ts` and `src/config/index.ts`). Contents:
1. The routes and the application control now in force (per route: limit variable and default, 429 answer).
2. What an edge control adds (many sources, volume before Lambda is invoked) with the review's fix text.
3. **Facts to verify, all UNCONFIRMED here**: (a) AWS WAF protects CloudFront, API Gateway REST APIs and others but not HTTP APIs (AWS WAF developer guide, "AWS WAF" page, accessed 2026-12-04). All three repos use `httpApi` events, so a WAF rule needs CloudFront in front of the HTTP API or a switch to REST API events. (b) Whether a route-level throttle can be set on an HTTP API stage through Serverless 3.40 `resources` or `provider.httpApi` (design D14 of `pos-admin-tenant-lifecycle` says no `provider.httpApi.throttle` in Serverless 3). (c) Whether stage-level throttling is enough for the sign-in routes. Each is a task for the infrastructure owner (OQ-SA1 of `pos-serverless-v3-alignment`), with a source id to add to `docs/pos-platform/sources.md` before the decision.
4. A table of alerts to define at the edge or in logs: bursts of `staff.signin_failed` and `staff.signin_locked`, 429 rate per route, `auth.refresh_reuse_detected` count. Thresholds are not invented here.
5. The leftover items that need infrastructure: L-3 per-function IAM and run-time secrets for TENANT_ADMIN and MAESTRA (ADMIN has per-function environment), a separate KMS key for grants, `POST /device/v1/tokens` (E1, OQ-E1-10) and `POST /device/v1/enrolments` (M-1 second layer), and MFA for staff (OQ-A4).
TENANT_ADMIN `docs/security-pin.md` gets one paragraph pointing to item 3 and 5 for the enrolment route.

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| Reuse detection signs out a legitimate user after a lost response | Grace (10 s), family scope, audit row for support, client single-flight (OQ-E2-2) |
| Failure-only counting lets an attacker with valid tokens refresh freely | That is allowed by definition (valid token). Volume of valid refreshes is an edge concern (notes) |
| Source limit locks a shared NAT after 20 refusals | Refusals only; lock starts at 60 s; limits are variables; the attacker gains only a denial of service on refresh for that source, and the access token still works for its remaining life |
| Cleanup deletes a row that holds a lock level | Retention above the maximum lock plus window; the delete rule excludes locked rows; test |
| Family lock hashing collisions | `hashtextextended` 64-bit; a collision only serialises two families |
| Backfill of `family_id` on a large table rewrites it | The table is small in Phase 1; the migration is one `ALTER TABLE`; measured in the DB test with 10,000 rows (UNCONFIRMED for production sizes) |
| Dropping the one-active-key index briefly allows two active keys | One changeset (transaction) drops and recreates; test inserts two active access keys and expects the unique error |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-E2-1 | On reuse, revoke the family or all refresh tokens of the user | Family. The review says all tokens of the user; the family rule is narrower |
| OQ-E2-2 | Reuse grace length and the console's retry behaviour | 10 s; UNCONFIRMED against `pos-tenant-admin-console-web` (check that its refresh is single-flight) |
| OQ-E2-3 | How a future K6 consumer gets the grant public key | Not published now. A new contract when the first consumer exists |
| OQ-E2-4 | Limits for refresh and invitation accept | 20 and 10 failures per source per 900 s (working values) |
| OQ-E2-5 | Cleanup of `refresh_token` and `invitation` rows | Not in E2. Revoked rows stay until a retention rule is decided, because reuse detection needs them until `expires_at` |
| OQ-E2-6 | Edge control choice (CloudFront and WAF, REST API, route throttle) | Infrastructure owner decides (OQ-SA1). Notes only |
