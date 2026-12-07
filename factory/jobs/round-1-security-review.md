VERDICT: CHANGES

# Security review, POS platform jobs 004-021, round 1

Scope: `main` of CC_SUIT_ADMIN (37ea1ab), CC_SUIT_TENANT_ADMIN (468c443) and CC_SUIT_MAESTRA (1951050), read only. Checked against the `securityRules` of `factory/config.yaml`, the generic checks and the extra items in the request (RLS, JWT, PIN enrolment, K9 device credentials, CORS, consoles, serverless, dev-only facilities). Specs read: `pos-admin-tenant-lifecycle`, `pos-tenant-admin-terminal-registry` (design D5, D8, D9, OQ-T1/T4/T5/T8), `pos-fleet-status-contract`, `pos-serverless-v3-alignment`, and the architecture document sections on device identity.

Result: no high findings and no breach of the five `securityRules`. Six medium findings concern the unauthenticated PIN endpoint, sign-in throttling, JWKS transport and a missing RLS policy. They should be fixed before any non-local stage is exposed. Nothing is exploitable in a deployed stage today because every Lambda fails closed unless `ADAPTERS=local` (see D-1).

Severity counts: high 0, medium 6, low 9.

## Medium

### M-1 Enrolment rate limit and lockout can be bypassed by concurrent requests
- **Repo:** CC_SUIT_TENANT_ADMIN
- **File:line:** `src/terminals/enrolment/source-limits.ts:32-73` (check), `:117-149` (record); `src/terminals/enrolment/exchange.ts:69-111`
- **Issue:** `checkSource` counts the attempt rows that already exist. The row of a request is written by `recordAttempt` only after the PIN lookup and the exchange. N requests sent in parallel from one source all read the same count and all pass. The limit (10 per minute) and the lockout (5 failures) only take effect after the burst has finished. One source can therefore try roughly as many PINs per lock cycle as it can run concurrent Lambda invocations, instead of 5. Design D9 and OQ-T4 do not cover concurrency.
- **Severity:** medium. The endpoint is unauthenticated and a hit returns a device credential. The PIN space is about 33 bits and design OQ-T1 leaves this residual risk open.
- **Fix:** reserve the attempt before the lookup, atomically. Either insert the attempt row first with outcome `pending` and count it in the same transaction under `pg_advisory_xact_lock(hashtext(source_key))`, or keep a per-source counter row updated with `UPDATE ... RETURNING`. Finish the row after the exchange. Add a test that fires 50 parallel wrong PINs and expects at most the configured limit to reach the lookup. Add an API Gateway throttle (`provider.httpApi.throttle`) or a WAF rate rule on `/device/v1/enrolments` as a second layer.

### M-2 Source key is the full client address, and there is no global ceiling on PIN guesses
- **Repo:** CC_SUIT_TENANT_ADMIN
- **File:line:** `src/terminals/enrolment/handlers.ts:22`; `src/terminals/enrolment/failure-alarm.ts:25-40`; `src/terminals/enrolment/source-limits.ts:49-64`; `src/terminals/terminal-policy.ts:36-48`
- **Issue:** `sourceKeyer.keyOf(request.remoteAddress)` hashes the whole address. An attacker with an IPv6 /64 (or a botnet) gets a fresh source for every request, so per-source limits do not apply. The only global control is `FailureAlarm`, which logs a warning and halves the per-source limit. It never blocks, and its state lives in the process, so each Lambda instance decides alone. The 24 hour lock maximum does not help against many sources. The gate query also runs `count(*)` over all failures of the last minute on every request (`:49-50`), which an attacker can use to load the database.
- **Severity:** medium (same exposure as M-1).
- **Fix:** key IPv6 callers by their /64 (use /56 if the provider hands out larger blocks). Add a global hard cap on failed PIN lookups per minute, kept in the database, that answers 429 for every source once exceeded (the alarm then pages). Make the cap independent of the instance. Consider requiring `expected_store_id` (or a store code) with the PIN, which turns a global 33-bit search into a per-store one and answers OQ-T1. Replace the global `count(*)` with a counter row per minute bucket.

### M-3 Device credential is a bearer string with no generation check and no key binding
- **Repo:** CC_SUIT_TENANT_ADMIN
- **File:line:** `src/adapters/dev-device-credential.ts:9-18,64-92`; `src/fleet/ingest.ts:44-66`; `src/adapters/dev-credential-issuer.ts:21-30`; `src/terminals/enrolment/exchange.ts:245-295`; `src/terminals/reissue-pin.ts:79-90`
- **Issue:** the claims carry tenant, store, node and expiry but no `credential_generation`. `identityProblem` checks only that the terminal is `enrolled`. A reissue sets the terminal to `pending_enrolment` (so heartbeats stop), but the next enrolment makes the terminal `enrolled` again, and the old, supposedly revoked credential verifies again until it expires. The issuer also ignores `device_public_key`, so a stolen credential works from any machine. A credential issued by `issuer.issue` is not revoked if the commit fails afterwards (orphan credential). `revoke()` is a no-op in the dev adapter, so nothing in the repo proves revocation works. The architecture says device identity uses a key pair and certificate (section 8), and the implementation does not yet match.
- **Severity:** medium for the contract the real K2 extension must meet. The dev adapter itself is unreachable outside local (D-1).
- **Fix:** add the generation to the credential claims and have `ingestHeartbeat` reject when it differs from `terminal.credential_generation`. Bind the credential to the device key (`cnf` thumbprint) and require proof of possession on the K9 channel. Revoke the issued credential when the surrounding transaction fails to commit. Record these as acceptance criteria of the real issuer change (OQ-21 / OQ-K2).

### M-4 No rate limit or lockout on sign-in; scrypt runs on every unauthenticated attempt
- **Repo:** CC_SUIT_ADMIN
- **File:line:** `src/staff/staff-handlers.ts:95-126` (`POST /platform/auth/token`); `src/issuer/tenant-auth.ts:157-190` (`POST /auth/token`); `serverless.yml:13-30` (no throttle)
- **Issue:** nothing counts failures per account or per source (`rg -i "rate|lockout|throttl"` finds no implementation). The staff endpoint guards vendor-wide privileges (tenant approval, support grants). Unknown users still pay for a decoy scrypt hash, which prevents enumeration by timing but lets anyone burn CPU at 512 MB Lambda cost. Failed staff sign-ins are audited (`staff.signin_failed`) but not acted on.
- **Severity:** medium.
- **Fix:** per-account and per-source failure counters in the database with exponential lockout and a uniform 429 (reuse the enrolment design). Add `provider.httpApi.throttle` or a WAF rate rule for `/platform/auth/token`, `/auth/token`, `/auth/refresh` and `/auth/invitations/accept`. Alert on `staff.signin_failed` bursts. Require MFA for staff before production (architecture ADR-005 already expects it).

### M-5 `terminal_pin_lookup` has no row-level security and the tenant role can write it
- **Repo:** CC_SUIT_TENANT_ADMIN
- **File:line:** `db/changelog/changes/0011-terminal-pin-lookup.sql:30-32` (`GRANT INSERT, DELETE ... TO tadmin_app`); `src/terminals/pin-lookup.ts:42-44`
- **Issue:** the table is deliberately outside RLS (documented, allowlisted in the harness) so that `tadmin_enrol` can look up a PIN before the tenant is known. The side effect is that the tenant-scoped role `tadmin_app` can `DELETE` the lookup rows of any tenant and `INSERT` rows with an arbitrary `target_tenant_id`/`terminal_id`. `deleteLookupRows` filters by `terminal_id` only. Today the callers lock the terminal under RLS first, so the code is safe, but isolation of this table depends on every present and future caller and on no SQL injection. The same pattern applies to `enrolment_attempt` and `source_lockout`, which are limited to the enrol role and are fine.
- **Severity:** medium (defence in depth, the rule "RLS forced" does not hold for this table).
- **Fix:** enable and force RLS on `terminal_pin_lookup` with two policies: `tadmin_app` limited to `target_tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid` for INSERT/DELETE/SELECT, and `tadmin_enrol` limited to SELECT `USING (true)`. Register the table in the isolation harness as platform-scoped for `tadmin_enrol` and tenant-scoped for `tadmin_app`, and add a probe that a tenant A session cannot delete a tenant B lookup row.

### M-6 JWKS can be fetched over plain HTTP, without timeout or size limit
- **Repos:** CC_SUIT_TENANT_ADMIN, CC_SUIT_MAESTRA
- **File:line:** TENANT_ADMIN `src/config/index.ts:110`, `src/adapters/key-set-sources.ts:26-33`, `src/auth/verify-tenant-token.ts:49-58,60-78`; MAESTRA `src/config/index.ts:26`, `src/auth/jwks-key-set.ts:48-56`
- **Issue:** `KEYSET_URL` is any non-empty string and `K2_JWKS_URL` is any `z.url()`, so `http://` is accepted in every stage. A network attacker who can alter that response replaces the trust anchor and can sign tokens for any tenant (full authentication bypass). `fetch` has no timeout, so a hung issuer holds Lambdas until the 15 s function timeout. In TENANT_ADMIN, while `keys` is undefined (first fetch failed), every request refetches (`:62-65`), which is an unbounded call rate to the issuer. The response size is not capped, and keys are not filtered by `alg`/`use`/`kty`.
- **Severity:** medium.
- **Fix:** accept `https:` only, with `http://localhost` and `127.0.0.1` allowed when the stage is `local`. Use `AbortSignal.timeout(2000)` and a response size cap. Apply the same refetch backoff for a missing key set as for a missing kid. Keep only keys with `kty=RSA`, `alg=RS256`, `use=sig` and a modulus of at least 2048 bits. Pin the issuer host in the stage params.

## Low

### L-1 Token verifiers do not check `iss`, header `typ`, `nbf` or `iat`
- **Repos:** CC_SUIT_TENANT_ADMIN `src/auth/verify-tenant-token.ts:80-113`; CC_SUIT_MAESTRA `src/auth/token-verifier.ts:65-102`; CC_SUIT_ADMIN `src/tokens/token-service.ts:144-184`
- **Issue:** `alg` is pinned to RS256, `kid` is only a map key, `aud` and `exp` are enforced. The issuer signs support-grant tokens (`typ: support-grant+jwt`) with the same key as access tokens, so separation relies on the `aud` claim alone. It holds today because grants carry no `aud`, but a future claim change could make a grant usable as an access token. No clock-skew policy exists (`exp` is strict, no leeway).
- **Severity:** low.
- **Fix:** require header `typ === 'JWT'` and `iss ===` the configured issuer in consumers. Use a separate key (distinct `kid` and `use`) for support grants. Decide a skew of at most 60 s and test it.

### L-2 Tenant console keeps the 30 day refresh token in `sessionStorage`; no CSP in either console
- **Repos:** CC_SUIT_TENANT_ADMIN `web/src/app/core/auth/token-store.ts:9,53-59`; both `web/src/index.html`
- **Issue:** the refresh token is readable by any script on the page (accepted as OQ-W6). The source has no `innerHTML`, `bypassSecurityTrust*` or `eval`, so the XSS surface is small, but no Content-Security-Policy is defined in the repo and hosting is not specified. On the server, a reused (already revoked) refresh token is rejected but does not revoke the rotation chain (`CC_SUIT_ADMIN/src/issuer/tenant-auth.ts:239`), so a stolen token is not detected.
- **Severity:** low.
- **Fix:** define CSP (`default-src 'self'; connect-src 'self' <api> <issuer>; frame-ancestors 'none'`) and the other headers at the static host. Add refresh-token reuse detection that revokes all tokens of the user. Consider a shorter refresh TTL for tenant administrators.
- **Positive:** the staff console keeps its access token in memory only and has no refresh token. Both interceptors attach the bearer to the configured API origin only. `returnUrl` is restricted to local paths. The PIN dialog keeps the PIN in a component input only.

### L-3 Secrets are written into Lambda environment variables, and functions share more than they need
- **Repos:** CC_SUIT_ADMIN `serverless.yml:31-42`, `serverless/params.dev.yml`; CC_SUIT_TENANT_ADMIN `serverless.yml:44-110`; CC_SUIT_MAESTRA `serverless.yml:28,274`
- **Issue:** `${ssm:...}` is resolved when the package is built, so DB passwords, `K1_SERVICE_KEY`, `PIN_HASH_KEY`, `SOURCE_KEY_SECRET` and `K3_SERVICE_KEY` end up in plain text in the CloudFormation template and in the Lambda configuration. This meets the rule (secrets come from SSM, nothing is committed) but is weaker than fetching at run time. In ADMIN every secret is set at `provider.environment`, so the `k1Relay` function also receives the tenant and platform DB passwords and the service key it does not use. No `iam` block exists in any `serverless.yml`, so each service gets the default role and no least privilege is documented.
- **Severity:** low.
- **Fix:** read secrets at run time (SSM `GetParameter` with decryption, cached for the container lifetime) and give each function only its own parameters. Add a per-function `iam.role.statements` block with exact SSM parameter ARNs, the SQS queue ARN and the KMS key. Document it in the `serverless.yml` header.

### L-4 Dev-only adapters are wired unconditionally; the only guard is one runtime check
- **Repos:** CC_SUIT_TENANT_ADMIN `src/app/compose.ts:81-93`, `src/handlers/runtime.ts:26-32`; CC_SUIT_ADMIN `src/app/compose.ts:36-63`, `src/handlers/runtime.ts:22-30`; CC_SUIT_MAESTRA `tsconfig.build.json:4`, `serverless.yml:19-21`
- **Issue:** the guard works. Every Lambda handler (api, relay, k1-consumer, cleanup) calls `assertLocalAdapters`/`composeLambdaRuntime`, and the default stage value is `adapters: aws`, so a deployed stage fails closed with a log line that names no value. But `createApiRuntime` always builds `DevCredentialIssuer`, `DevDeviceCredentialVerifier`, `FileKeySetSource`; `createRuntime` (ADMIN) always builds the file key store, file mailbox and static service key. A new entry point that skips the runtime wrapper would run them. The dev stage already provisions an SSM secret named `deviceCredentialDevKey`, which normalises a dev credential key in a real stage. In MAESTRA the build includes `scripts/**` and `test-support/k2/**`, and `package.patterns` is `dist/**`, so `dist/scripts/dev-server.js` and `dist/test-support/k2/test-issuer.js` (the fake issuer that signs tokens for any tenant) are shipped in the Lambda zip. They are not imported by any handler. ADMIN and TENANT_ADMIN use the safer allow list `dist/src/**`.
- **Severity:** low.
- **Fix:** move the adapter choice into one factory keyed by `ADAPTERS` that throws for anything but `local` and let `createApiRuntime` call it. Remove `deviceCredentialDevKey` from the dev stage params. In MAESTRA, package `dist/src/**` only and drop `scripts` and `test-support` from `tsconfig.build.json` (build the dev server with a separate config). Keep the existing serverless-config tests and add one that asserts the zip has no `test-issuer`.

### L-5 Local database ports bind to all interfaces with default superuser passwords
- **Repos:** all three, `compose.yaml` (`ports: '55432:5432'`, `'56432:6432'`); `docker/pgbouncer/pgbouncer.ini` (`listen_addr = 0.0.0.0`); `docker/pgbouncer/userlist.txt`
- **Issue:** on a developer machine on a shared network, Postgres and PgBouncer are reachable from the LAN with `postgres / postgres_dev_only` and the `*_dev_only` role passwords. The values are documented as development only and not valid elsewhere.
- **Severity:** low.
- **Fix:** publish as `127.0.0.1:55432:5432` (and the same for PgBouncer).

### L-6 Static service keys are short and unscoped
- **Repos:** CC_SUIT_TENANT_ADMIN `src/config/index.ts:107` (`K3_SERVICE_KEY` min 8), `src/adapters/static-service-caller.ts`; CC_SUIT_ADMIN `src/config/index.ts:254`
- **Issue:** one shared key reads every tenant's `/k3/...` feed and `/k1/...` states. Comparison is constant time (SHA-256 digests with `timingSafeEqual`) and the value is never logged, which is correct. The 8 character minimum for K3 is weak, and the design already marks the key as a local stand-in for IAM.
- **Severity:** low.
- **Fix:** raise the minimum to 32 characters, and make the IAM-signed caller (SigV4) the only adapter outside `local`.

### L-7 Test artefacts may hold credentials
- **Repos:** CC_SUIT_ADMIN `web/playwright.config.ts:21` (`trace: 'retain-on-failure'`); CC_SUIT_TENANT_ADMIN `web/playwright.config.ts:29` (`screenshot: 'only-on-failure'`)
- **Issue:** a failed run can store a trace with the staff password in a request body, or a screenshot of the PIN dialog. Output folders are git-ignored, and tenant `trace` is `off`.
- **Severity:** low.
- **Fix:** set staff `trace: 'off'` (or scrub), and do not upload `playwright-report` or `test-results` from CI.

### L-8 Malformed percent-encoding in a path raises an exception outside the route `try`
- **Repos:** CC_SUIT_ADMIN `src/http/router.ts:30,67`; CC_SUIT_TENANT_ADMIN `src/http/router.ts:31`; CC_SUIT_MAESTRA `src/http/router.ts:27`
- **Issue:** `decodeURIComponent` throws `URIError` for `%zz`. The Lambda wrapper catches it and returns 500 with a log line naming the error type, so nothing leaks, but the answer should be 400.
- **Severity:** low.
- **Fix:** catch `URIError` in `matchPath` and treat the route as not matched (404) or answer 400.

### L-9 Enrolment timing differs between unknown PINs and valid-but-refused PINs
- **Repo:** CC_SUIT_TENANT_ADMIN `src/terminals/enrolment/exchange.ts:81-110,221-311`
- **Issue:** an unknown PIN returns after two short statements. A valid PIN that is then refused (locked terminal, suspended tenant, store mismatch, rejected key) also runs the tenant transaction and, for a rejected key, an issuer call of up to 5 s. The response body and status are uniform, but the duration shows that the guessed PIN exists. The attacker learns this only for a PIN that they hit, so the gain is small, and the lookup itself is keyed and indexed (no byte-wise comparison on the PIN).
- **Severity:** low.
- **Fix:** accept as a residual risk, or pad the refusal path to a fixed minimum duration.

## Checked and found correct

- **SQL:** every `tx.query` passes values as parameters. The only interpolations are fixed column lists (`*_COLUMNS`), the K3 table name from the `EVENT_TABLE` map (`src/events/feed.ts:51`, `replay.ts:46`), and `LIMIT` values that are validated integers (MAESTRA `src/audit/audit-query.ts:165`, `src/cost/events.ts:514`, catalogue and price lists). No finding.
- **Hardcoded credentials:** `git grep` for AKIA/ASIA keys, PEM private keys, `aws_secret`, Slack/GitHub tokens finds nothing in the three repos. `.env`, `*.pem`, `*.key` and `.local/` are git-ignored. `scripts/check-secrets.sh` runs in the pre-commit hook. The `*_dev_only` passwords exist only in `.env.example`, `serverless/params.local.yml`, `docker/initdb/*` and compose files, labelled as development placeholders. Real stages resolve from SSM.
- **Logging:** the routers log the error type and the correlation id only. The enrolment, K9 and sign-in handlers never log bodies. K9 rejections log codes and ids. Terminal audit rejects keys containing `pin`, `hash`, `credential`, `publickey`. `enrolment_attempt` holds an HMAC of the address, not the address or the PIN. The PIN appears once, in the create/reissue response with `cache-control: no-store`. The API adapters set `no-store` and `nosniff` on every response.
- **Tenant isolation:** all tenant tables in ADMIN, TENANT_ADMIN and MAESTRA use `ENABLE` and `FORCE ROW LEVEL SECURITY` (exceptions are the documented platform and operations tables; M-5 covers the one with a tenant write path). Roles are `NOSUPERUSER NOBYPASSRLS`, the application never connects as the migrator. `withTenant` sets `set_config('app.tenant_id', $1, true)` inside `BEGIN`, so the value is transaction-local and safe with PgBouncer transaction pooling, and a connection that fails `ROLLBACK` is destroyed. The tenant id always comes from the verified token or the PIN lookup, never from the body. `platform_audit` is append-only with a trigger and the tenant role may only insert its own tenant's rows.
- **JWT:** RS256 pinned, `kid` used only as a lookup key, `aud` (`platform-admin` vs `cc-suite`), `exp`, `ver` and the claim types are enforced, an unknown `kid` refetch is rate limited, errors map to one generic 401. ADMIN re-reads the staff status on every request, so disabling a user takes effect immediately.
- **PIN:** 10 digits drawn with `crypto.randomInt` and rejection sampling (uniform, no modulo bias), HMAC-SHA-256 under a server key with key ids and rotation, a global unique constraint, single use (`FOR UPDATE` on the terminal, lookup rows deleted in the same transaction), a uniform 401 for every refusal reason, the source from `requestContext.http.sourceIp` and never from `x-forwarded-for`, no PIN in audit, logs or the attempt table. The remaining weaknesses are in M-1, M-2 and L-9.
- **CORS:** explicit origin lists per stage, no wildcard, `allowCredentials` unset, empty list by default for deployed stages, and a test keeps `serverless.yml` equal to `src/http/cors.ts`.
- **Serverless:** no secret literal in any `serverless.yml` or `params.*.yml` of a real stage. The `local` stage holds only the documented placeholders and uses no SSM. The default `adapters: aws` makes unfinished stages fail closed. The package allow lists exclude tests, docs, `.env` and sources in ADMIN and TENANT_ADMIN (MAESTRA: L-4). MAESTRA is on Serverless framework `4` while the other two are on `3`, and its `params` block is absent, so `${param:...}` values come from the CLI. This is not a security issue but it conflicts with the alignment change `pos-serverless-v3-alignment`.
- **Dev-only facilities:** the fake issuer, `dev-token`, `dev-server` and the e2e fake issuer listen on `127.0.0.1`, are not imported by any handler and refuse to run against non-local hosts (`web/e2e/support/safety.mjs`). The file key store enforces mode 0600 and a key folder outside git. `bootstrap-platform-user` reads credentials from the environment and prints neither.

## Open points for the owner
1. M-3 needs a decision on the credential format (generation claim and key binding) before the real issuer change (OQ-21) starts, otherwise the dev adapter's behaviour becomes the de facto contract.
2. OQ-T1 (PIN alone, 33 bits) is still open. With M-1 and M-2 fixed the residual risk is a distributed guess campaign against a small number of live PINs. Requiring the store code with the PIN removes most of it.
3. Not reviewed: AWS adapters (not built yet), IAM and WAF configuration (outside the repos), the K1/K3 queue permissions, and the `CC_SUIT_MAESTRA` catalogue web console (`pos-master-catalogue-web`), which is not in the repo tree reviewed here.
