# Tasks — The identity API of ADMIN allows the console of each active customer

Requirements: `specs/admin-customer-console-cors/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_ADMIN` (agent `cc-admin-agent`), folder `backend/`, Node 22 (`~/.nvm/versions/node/v22*/bin`). Every group starts with a failing test. The unit suite is `npm run test:unit`; `tests/scaffold/package-contents.test.ts` needs a fresh local package (`npm run build` and `npx serverless package --stage local`).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Create `feature/admin-dynamic-cors` in `CC_SUIT_ADMIN` from `qa`; the pipeline of ADMIN deploys from `qa`, so the work is merged to `qa` when green
- [ ] 0.2 Run the unit suite before any change and record the counts (last known 2026-12-15: 107 suites, 1267 tests, with the package test green after a fresh local package)

## 1. The policy (red first)

- [ ] 1.1 Failing tests in `src/http/cors.test.ts`: `allows` accepts an entry of the static list and `https://admin.<alias>.<base>` and `https://catalogue.<alias>.<base>` of each active alias, and refuses every look-alike of the spec (suffix, prefix, `http`, port, case, trailing slash, `null`, empty, `*`), a `provisioning` or `suspended` alias and an alias that `endpointNames` rejects (skipped, never allowed)
- [ ] 1.2 Failing tests: `preflightHeaders` and `responseHeaders` carry exactly the headers of the spec for an allowed origin and none for any other; both add `Vary: Origin`; for an allowed local origin the headers equal those of `actualResponseHeaders` of the `utils` layer
- [ ] 1.3 Implement `corsPolicyOf` in `src/http/cors.ts` (design D2, D3); exact string equality, no regular expression built from input

## 2. The static list (red first)

- [ ] 2.1 Failing tests: the list is read from `CORS_ALLOWED_ORIGINS` (a JSON array of strings); a `*`, a non-origin, an `http` origin outside the local stage and a value that is not JSON stop the start with a message that names `CORS_ALLOWED_ORIGINS` and no value
- [ ] 2.2 Implement the reader next to the policy

## 3. The active customers (red first)

- [ ] 3.1 Failing tests (database project) in `src/tenants/active-aliases.db.test.ts`: the read returns the aliases of tenants with status `active` only, across tenants, paged by `afterId` over more rows than one page
- [ ] 3.2 Failing tests with a fake clock: the result is cached for 60 seconds per container, concurrent callers share one load, an expired cache reloads, and a failed load falls back to the static list, logs the error type only and does not reuse the previous list past its expiry (design D4)
- [ ] 3.3 Implement the read in `src/tenants/` (with `withPlatform`) and the cache, with the base domain from `PROVISIONING_BASE_DOMAIN`

## 4. The answers of the API (red first)

- [ ] 4.1 Failing tests in `src/handlers/api.test.ts` and `http-api-adapter.test.ts`: an `OPTIONS` for any path answers `204` with the preflight headers for an allowed origin and without `access-control-*` for any other; a normal response carries the CORS headers only for an allowed origin; a protected route called with an allowed origin and no token answers `401` with the CORS headers; a request with no `Origin` is unchanged
- [ ] 4.2 Implement it in the handler and its adapter, so the router and the routes are untouched; the local server keeps its own path

## 5. Configuration (red first)

- [ ] 5.1 Failing tests in `serverless-config.test.ts`: `provider.httpApi.cors` is absent, the `api` function has the route `OPTIONS /{proxy+}` and the environment variable `CORS_ALLOWED_ORIGINS` taken from `corsAllowedOrigins`, and the route events still equal the router table (`print:http-api-events`)
- [ ] 5.2 Update `serverless.yml` and the comment that names `src/http/cors.ts`; run the unit suite, `tsc`, `eslint` and `prettier --check` on the files touched, and the database suite for 3.1

## 6. Deploy and verify (each write to AWS needs the authorization of the user)

- [ ] 6.1 Merge to `qa`, push, and follow the pipeline of ADMIN to the end
- [ ] 6.2 Verify with preflights: the ADMIN console, `https://admin.dealer.nexia.cl` and `https://catalogue.dealer.nexia.cl` get their origin back; `https://evil.example.com`, `http://admin.dealer.nexia.cl` and `https://admin.dealer.nexia.cl.evil.example` get no `access-control-*`; a real `POST /auth/invitations/accept` from the origin of `dealer` reaches the validation; the cold and warm time of a preflight is recorded
- [ ] 6.3 Remove the line of `dealer` from `corsAllowedOrigins` of `params.qa.yml`, change the test that pins the list to the ADMIN console only, deploy and repeat 6.2

## 7. Documentation and the parent change

- [ ] 7.1 In `tenant-provisioning-automation`: replace the sentence of the requirement "The identity API accepts calls from the console of each customer" that says the list carries each customer (it now follows the customers), close OQ-17, and annotate task 10.19 as interim
- [ ] 7.2 Replace the paragraph "The console of a customer cannot sign in or accept an invitation" of section 8.5 of `docs/aws-deployment-and-liquibase.md`: a new customer needs no CORS step, and the check is the preflight of 6.2
- [ ] 7.3 Run `openspec status --change admin-dynamic-cors-for-customer-consoles` and `openspec validate`, and keep the artifacts equal to what was built
