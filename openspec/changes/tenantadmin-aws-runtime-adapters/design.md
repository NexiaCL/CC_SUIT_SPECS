## Context

`tenant-provisioning-automation` deploys, per customer, the tenant admin API (stack `<alias>-<env>-tenant-admin-api`), the console and Maestra. The first real run (`dealer`, 2026-12-14) created every stack and failed at the smoke check: `https://api.dealer.nexia.cl/health` answered 500 and the Lambda log held `api: failed (ConfigurationError)` on every call.

Current state of `CC_SUIT_TENANT_ADMIN/backend`:
- `src/handlers/runtime.ts` `assertLocalAdapters` refuses every start unless `ADAPTERS=local` (security design D9: fail closed, no fallback to files). The customer template sets `ADAPTERS=aws`.
- `src/config/tenant-environment.ts` (`loadTenantEnvironment`, `ParameterReader`) and `tenant-environment-spec.ts` (`TENANT_ADMIN_ENVIRONMENT_SPEC`: database parameters, roles `app`, `relay`, `enrol`, customer secrets, platform values `keyset-url` and `k3-service-key`) exist and are tested; nothing calls them, and no adapter implements `ParameterReader`.
- `src/app/compose.ts` builds `createApiContainer` synchronously from `process.env`. Adapters: `HttpKeySetSource` (https, bounded) and `StaticServiceCallerAuthenticator` already fit AWS; `masterFeedOf` returns a JSON-file fake when `MASTER_FEED_URL` is unset; `DevCredentialIssuer` and `DevDeviceCredentialVerifier` need `DEVICE_CREDENTIAL_DEV_KEY`; the relay writes a JSON lines file.
- The customer template (`deploy/release/customer-template.ts`) already gives the role read access to `/ccsuite/<env>/tenants/<alias>/*` and `/ccsuite/<env>/platform/*` with decryption, and enables every schedule rule.
- Maestra solved the same start in `maestra-aws-runtime-adapters` (D1, D2): an SSM adapter, one shared start module and a per-function specification. This change copies that shape.

## Goals / Non-Goals

**Goals:**
- The `api` of a customer starts in a Lambda from SSM parameters only and answers `/health` 200, so the run passes its smoke check and activates the customer.
- `ADAPTERS=aws` never reads a file and never uses a development key; what has no real adapter yet refuses with a defined error instead of faking.
- Each function reads only the roles it needs (least privilege, as in Maestra).
- No parameter value appears in any log or message.

**Non-Goals:**
- Delivery of K3 events to a consumer (OQ-1) and the K1 consumer in a customer stack.
- The real device credential and issuer (K2 extension, OQ-K2, OQ-T2): the endpoints that need them answer 501 here.
- Calling `bootstrapTenant` for the tenant admin (OQ-2).
- A VPC or private database for production, and creating more customers.

## Decisions

### D1. One shared start module, copied from Maestra
`src/handlers/tenant-start.ts` exports `createEnvironmentSource(env, makeReader, spec)` and `customerEnvironmentFor(spec)` (the same names as Maestra): with no `TENANT_ALIAS` the source returns `env` untouched and creates no client; otherwise it is `once(() => loadTenantEnvironment(env, makeReader(), spec))`, and `once` already drops a rejected start. `customerEnvironmentFor` binds `process.env` and `new SsmParameterReader(new SSMClient({}))`; `api` and `enrolmentCleanup` await it before they compose. Rejected: reading SSM from `createApiContainer`, because the composition would become asynchronous and every test and `npm run dev` would change for no gain. `SsmParameterReader` lives in `src/config/` beside the port; the SSM client is a constructor parameter so tests pass a fake; errors are rewrapped with the path and the error type, never the SDK message.

### D2. A specification per function
`api` uses a subset (`app`, `enrol`, secrets, platform values), `enrolmentCleanup` uses `enrol` only, `k3Relay` (deployed but off) uses `relay` only. A test shows the subsets cover the whole specification. This stops a function from holding another function's credentials in its process. `loadConfig` requires a default connection (`DB_USER`, `DB_PASSWORD`) that `createCleanupContainer` and the relay handler never open, so a function without the `app` role gets its own role there: the role gains an optional flag `defaultConnection` in `RoleVariables`, and the loader copies the secret to `DB_USER` and `DB_PASSWORD` as well. Rejected: making `DB_USER` optional in `loadConfig` (every consumer of `config.db` would need a guard) and giving these functions the `app` secret (it defeats the subset).

### D3. `ADAPTERS` is a selection, not a gate
`assertLocalAdapters` becomes `adapterSetOf(env): 'local' | 'aws'`; any other value still fails with `ConfigurationError`, now naming the setting. The compose functions take the set and pick the adapters. Keeping one container builder with a switch (not two builders) keeps the router, routes and domain code identical in both sets, which is what the tests of the domain assume.

### D4. In AWS nothing falls back to a local fake
`masterFeedOf` with `aws` requires the URL and key, else the start fails naming `MASTER_FEED_URL`. The URL is `https://` plus the value of `/ccsuite/<env>/tenants/<alias>/names/maestra` (written by `reserve-names`, readable by the role through `tenants/<alias>/*`), so the customer API calls its own Maestra; the service key is the platform value `/ccsuite/<env>/platform/maestra/feed-service-key` (readable through `platform/*`), the one Maestra checks. Both are read by `loadMasterFeedEnvironment` (`src/config/master-feed-environment.ts`), an extension that `createEnvironmentSource` runs after `loadTenantEnvironment` with the same reader and in the same once-per-start load, not by new template parameters, so the contract between the run and the template does not change. `loadTenantEnvironment` reads only the unit's own paths, so it could not reach `names/` and `platform/maestra/`; the extension keeps its contract untouched. The host must be a bare host name (no scheme, port or path) so the `https://` URL is built from a value that cannot redirect the call. The real platform key is 43 characters, above the 32 that this unit requires (Maestra requires 16). The key set keeps using `HttpKeySetSource` over `KEYSET_URL`.

### D5. The device credential fails closed with 501
`DevCredentialIssuer` and `DevDeviceCredentialVerifier` are development adapters and a customer does not get the key (`TENANT_ADMIN_ENVIRONMENT_SPEC` says so). With `aws`, closed adapters implement the same ports and refuse every call with `501 NOT_IMPLEMENTED` and no detail. The API starts and serves everything else. `callIssuer` turned every issuer failure into `503 ISSUER_UNAVAILABLE`, which would have hidden the 501, so it now lets an `ApiError` through unchanged (a fault is still a 503). `revoke` is closed too: it is only called for a terminal that was enrolled, and none can be enrolled in the AWS set, so a refused revoke rolling back the retire or the PIN reissue is the safe outcome. The verifier throws from `verify`, so a request that presents any credential reaches the router as a 501, while a request with no credential keeps its 401. The development key, if present in the environment, is ignored in the AWS set. Rejected: giving each customer a `device-credential-key` secret and keeping the HMAC adapters (it would ship a development design as production and widen the `database` step); and failing the start (it would make `/health` 500 for a feature that has no real implementation yet).

### D6. The relay stays deployed and its rule is disabled
The K3 relay needs a transport to a consumer that is not designed yet (OQ-1). The customer template sets the `K3RelayEventsRuleSchedule1` rule to `DISABLED` (it already rewrites rule states: the packaged `local` stage has them disabled and the template enables them), so no Lambda fails every minute. Enabling it is a one-line change in the change that decides the delivery. Its container also refuses to build with `ADAPTERS=aws` (its publisher and replay source are JSON lines files), so a manual invocation fails with a defined error. The K1 consumer container holds only the tenant database and no file, so it builds in both sets.

### D7. `@aws-sdk/client-ssm` ships in the package
The SDK v3 client is in the Node 22 runtime but not guaranteed at a version; the tenant admin adds it as a production dependency of `backend/` like Maestra did (task 1.1 there), and a test checks the packaged function still fits the allow list of `package` and the size limits.

### D8. The tenant admin gets its own bootstrap function (answer to OQ-2)
Found 2026-12-15 on the first real request of `dealer`: `GET https://api.dealer.nexia.cl/v1/stores` answered `TENANT_NOT_PROVISIONED` (`src/stores/tenant-guard.ts`). The event was in SSM (`tenantadmin/tenant/bootstrap`, written by the step `migrations`), `bootstrapTenant` existed in `src/k1/bootstrap-tenant.ts`, and nothing called it: the run invokes a bootstrap only for Maestra (`stack-steps.ts`), and the K1 consumer is not part of a customer stack. The fix copies the shape of Maestra: a function `tenantAdminBootstrap` (`src/handlers/tenant-bootstrap.ts`) that resolves its environment with the `app` role only (`defaultConnection`, as the cleanup and the relay) and calls `bootstrapTenant`; and the step `tenant-admin-api` of ADMIN invokes it after the stack is deployed, with the same failure rules as Maestra's. The suffix is `tenantAdminBootstrap` because the physical name `<alias>-<env>-tenantBootstrap` already belongs to the function of Maestra, and the executor may invoke only `*-<env>-tenantBootstrap` today, so its policy gains `*-<env>-tenantAdminBootstrap`. Rejected: seeding the row from the `api` function on first request (a data endpoint must not write the tenant), and reusing the K1 consumer (it is removed from a customer stack, and an SQS source with no producer would never fire).

## Risks / Trade-offs

- [Cold start slower: three SSM reads in parallel before the pool opens] → one read per container, reused; measured on the real customer, not guessed.
- [A customer with a half-working API: node enrolment answers 501] → the answer is explicit and documented in the health spec; the run activates the customer because the smoke check only needs `/health`; the console does not call those endpoints.
- [The master feed key and the Maestra key differ by mistake] → one platform value read by both; a test names it; the first call from the customer is the check.
- [Two adapter sets in one builder can drift] → a test builds both and compares the set of ports each fills.
- [`api.dealer` stack already exists with the old package] → the release pinned by the run is replaced for `dealer` the same way as in the previous fixes (new manifest, one SSM write, authorized by the user each time).

## Migration Plan

1. Branch from `qa` in `CC_SUIT_TENANT_ADMIN`; tests first, one task at a time.
2. Push to `qa` when the unit suite is green; the release pipeline publishes a new version of the unit.
3. Repin the `dealer` release (new manifest, authorized SSM write) and press retry in ADMIN; the step `tenant-admin-api` redeploys the code, then `smoke-checks` and `activate` run.
4. Rollback: repin to the previous manifest; the stack is replaced by the old package.

## Open Questions

- **OQ-1**: Where do K3 events go in a customer stack (a queue, an event bus, a direct call to the consumer)? Recommendation: decide with the POS sync work; until then the relay rule is off.
- **OQ-2 (answered 2026-12-15: yes, see D8)**: Does the tenant admin need `bootstrapTenant` (the `tenant_ref` row) before its first request, as Maestra does? `bootstrapTenant` exists (task 9.11.2) and is not called. Recommendation: check on the first real request of the console; if needed add a `tenantBootstrap` function like Maestra's in its own task.
- **OQ-3**: Should the 501 of the device credential be reported by the smoke check as a warning? Recommendation: no; `/health` is the contract of `smoke-checks`.
