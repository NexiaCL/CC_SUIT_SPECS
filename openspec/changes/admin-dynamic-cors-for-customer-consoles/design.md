## Context

The identity API of ADMIN (`CC_SUIT_ADMIN/backend`, function `api`, an HTTP API with one explicit route per endpoint) has its CORS configured in API Gateway: `provider.httpApi.cors` of `serverless.yml` with `allowedOrigins: ${param:corsAllowedOrigins}`. When that block exists, the gateway answers every preflight and adds the CORS headers to the responses, and the function never sees an `OPTIONS` request. The list holds one origin in QA (`https://cc-admin-qa.nexia.cl`, the ADMIN console).

A customer console lives at `https://admin.<alias>.<base domain>` (`endpointNames(alias, baseDomain).admin`) and, per `tenant-provisioning-automation`, signs in and accepts invitations at the identity origin. The first run of a customer (`dealer`, 2026-12-15) showed that the origin of its console has to be in the list: the invitation could not be accepted until `https://admin.dealer.nexia.cl` was added to `params.qa.yml` and the pipeline of ADMIN deployed it. The user chose to fix this in the application (OQ-17).

What already exists: the `api` function receives `PROVISIONING_BASE_DOMAIN` and the database roles; the tenant store (`src/tenants/store.ts`) lists tenants by `status`; `withPlatform` reads across tenants; the local server (`src/http/server.ts`) already answers CORS with `LOCAL_CORS` and `actualResponseHeaders(origin)` of the `utils` layer, which is the shape of the headers this change needs.

## Goals / Non-Goals

**Goals:**
- A customer console can call the identity API as soon as its tenant is `active`, with no change in ADMIN and no deploy.
- Only the ADMIN console and the consoles of active customers are allowed: exact origins, `https`, no wildcard, in every stage.
- The answer to a preflight and to a normal response is the same decision, in one tested module.
- Nothing the browser can do changes what the API authorizes: CORS stays a browser rule on top of the token check.

**Non-Goals:**
- Authorization, tokens, sessions or cookies. The API keeps checking the token on every call.
- The CORS of the customer API and of Maestra (their origin is a template parameter that already follows the customer).
- The same-origin option through CloudFront (see the alternatives of D1).
- Allowing the console of a customer in `provisioning`, `suspended` or any other status.

## Decisions

### D1. The application answers CORS; the gateway block goes
`provider.httpApi.cors` is removed and one route `OPTIONS /{proxy+}` is added to the `api` function. Explicit routes win over the catch-all, so every endpoint keeps its own handler and only a preflight (or an `OPTIONS` to an undefined path) reaches the catch-all. The router answers it with `204`, the allowed origin when there is one, the methods and headers of today (`GET, POST, PUT, OPTIONS`; `authorization, content-type, if-match, x-correlation-id`), `max-age` 600 and `Vary: Origin`. For a disallowed origin it answers `204` with none of the `access-control-*` headers, which is what the gateway does today (the browser then blocks the call). Normal responses get `access-control-allow-origin`, `access-control-expose-headers` (`etag, retry-after, x-correlation-id`) and `Vary: Origin` only when the origin is allowed.

Alternatives rejected. Keeping the gateway block and adding each origin: that is the current problem, one ADMIN deploy per customer, and HTTP API CORS documents no wildcard in the host part, so `https://*.nexia.cl` is not an option we can rely on. Same origin through CloudFront (`/identity/*` on the console domain forwarded to the ADMIN API): no CORS at all, but it changes the web stack of every customer (a behavior, an origin, the `Host` header for the API custom domain) and `issuerBaseUrl`, and it needs the customers that exist to be reprovisioned.

### D2. One policy module, `src/http/cors.ts`
`corsPolicyOf({ staticOrigins, activeConsoleOrigins })` returns `allows(origin)`, `preflightHeaders(origin)` and `responseHeaders(origin)`. The comment of `serverless.yml` already names this file as the one the config test keeps equal to the gateway block; it is created now and the comment is updated. The local server keeps using `LOCAL_CORS`; a test shows the headers of the policy equal those of `actualResponseHeaders` for an allowed local origin, so the two cannot drift.

### D3. The allowed set: the static list plus the consoles of active tenants
`staticOrigins` is `corsAllowedOrigins` of the stage (an environment variable of the function, `CORS_ALLOWED_ORIGINS`, JSON list; the ADMIN console). `activeConsoleOrigins` is `https://` plus `endpointNames(alias, PROVISIONING_BASE_DOMAIN).admin` and `.catalogue` for every tenant with `status = 'active'`. Matching is by string equality of the whole origin as the browser sends it: not by prefix, suffix or substring, so `https://admin.dealer.nexia.cl.evil.example`, `http://admin.dealer.nexia.cl`, `https://admin.dealer.nexia.cl:8443` and `https://ADMIN.dealer.nexia.cl` are refused. The static list is validated at start: every entry must be `https` (or `http` to loopback in the local stage), and `*` fails the start, in every stage. The existing config test that forbids `*` with an `authorization` header stays.

An alias that does not satisfy `endpointNames` (it would throw) is skipped, never allowed, and logged by type only.

### D4. The list of customers comes from the database, cached
A read of the aliases of active tenants through `withPlatform` (no tenant context is needed: the console origins are not tenant data of anybody) with a limit and paging by `afterId` like the existing store. The result is cached in the container for 60 seconds. A request that needs the list and finds the cache expired reloads it; concurrent requests share one load. This costs at most one small query per container per minute, and `max-age` 600 makes the browser ask for a preflight rarely.

When the read fails the policy falls back to the static list alone and the failure is logged by type. The ADMIN console keeps working and a customer console is refused until the database answers; nothing is allowed that was not proven allowed. The previous successful list is not reused past its expiry: a tenant that is suspended stops being allowed within one minute.

### D5. Only `active`
A tenant is `provisioning` while its run goes; its console is deployed at step 8 but its first invitation is sent by `activate`, in the same transaction that makes it `active`, so no legitimate call from a console precedes `active`. A `suspended` tenant is not allowed, so its console cannot reach the identity API (a suspended customer cannot sign in anyway). Anything else is refused.

### D6. What CORS does not do
CORS is not an access control. The routes keep their token check, rate limit and permission checks, and a request from a tool that is not a browser ignores CORS entirely. This change widens nothing the API accepts; it stops the browser from blocking calls the API already accepts. The spec says so, and a test calls a protected route from an allowed origin without a token and expects `401`.

### D7. Rollout and the line of `dealer`
The change is deployed by the pipeline of ADMIN (it replaces the gateway CORS and the route set together). Before the deploy `dealer` keeps working with its line in `params.qa.yml`; after, the same preflight is allowed by the policy, and the line is removed in the next commit (a test then pins the static list to the ADMIN console only). Rollback is the previous release of ADMIN, which has the gateway block.

## Risks / Trade-offs

- [A preflight now costs a Lambda invocation, and a cold one is slower than the gateway] → the browser caches the preflight for 600 s and the function is already warm for the calls around it; measured on the first deploy.
- [The catch-all `OPTIONS` route also answers `OPTIONS` for paths that do not exist] → it answers the same `204` without CORS headers for an unknown origin; an unknown path with an allowed origin gets the preflight headers, which reveals nothing.
- [A mistake in the matcher would allow a hostile origin] → exact equality only, no regex built from input, and a test table of look-alike origins (suffix, prefix, port, scheme, case, trailing slash, `null`, empty).
- [Reading customers on a hot path] → cached 60 s per container; the read is one indexed query (`status`).
- [The ADMIN console breaks if the policy has a defect] → its origin comes from the static list, which does not depend on the database, and the config test pins it.
- [An environment variable that is not JSON stops every start] → validated at start with a message that names the variable and never its value.

## Migration Plan

1. Branch from `qa` in `CC_SUIT_ADMIN`; tests first, one task at a time (see `tasks.md`).
2. Deploy through the pipeline of ADMIN. While it runs the old release still answers with the gateway CORS.
3. Verify with preflights: the ADMIN console, `https://admin.dealer.nexia.cl` (allowed), `https://evil.example.com` and `http://admin.dealer.nexia.cl` (no headers), and a normal call from the console of `dealer`.
4. Remove the line of `dealer` from `params.qa.yml` and deploy again; verify the same preflights.
5. Rollback: the previous release of ADMIN, which restores the gateway CORS with the line of `dealer` still in the list of that release.

## Open Questions

- **OQ-1**: Should a console that has a custom domain of its own (a later feature) also be allowed? The tenant store has no such field today; recommendation: no, and add it to the allowed set when the field exists.
- **OQ-2**: Is 60 seconds the right freshness for a suspended customer? Recommendation: yes for QA; a shorter value costs a query per container per request burst.
