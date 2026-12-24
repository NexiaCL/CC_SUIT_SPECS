## Why

The console of each customer is served from its own origin (`https://admin.<alias>.nexia.cl`) and signs in and accepts invitations at the identity API of ADMIN, which is another origin. The CORS of that API is a fixed list in API Gateway (`corsAllowedOrigins` of `params.<stage>.yml`), so a browser blocks every call of a console whose origin is not in the list and the screen reads "No hay conexión con el servidor". It happened to the first customer, `dealer` (2026-12-15, the invitation could not be accepted), and was fixed by adding its origin to `params.qa.yml` and running the pipeline of ADMIN. That repeats for every new customer: a manual line, a test edit and an ADMIN deploy, and it fails silently until somebody remembers. It is OQ-17 of `tenant-provisioning-automation`, and the user chose to resolve it in the application.

## What Changes

- **The API answers CORS itself.** The `httpApi.cors` block of `serverless.yml` goes away, a catch-all route `OPTIONS /{proxy+}` sends every preflight to the `api` function, and the function adds the CORS headers to its normal responses. API Gateway no longer decides anything about origins.
- **The allowed origins are computed.** An origin is allowed when it is exactly one of: the static list of the stage (the ADMIN console, still `corsAllowedOrigins`), or `https://admin.<alias>.<base domain>` or `https://catalogue.<alias>.<base domain>` of a tenant whose status is `active` (the second one is the catalogue console of the product master, change `maestra-catalogue-console-customer-deploy`). The host comes from the same `endpointNames` that the run uses, so the origin the run writes into the CSP and the one the API allows cannot drift apart.
- **No wildcard, ever.** Exact match, `https` only, no `*`, no `null`, no prefix or suffix match, no origin of a tenant that is `provisioning`, `suspended` or unknown. The answer carries `Vary: Origin`.
- **A new customer needs no ADMIN deploy.** Its origin is allowed when its run activates the tenant. The line added for `dealer` in `params.qa.yml` is removed once the change is deployed.
- **Failure mode.** The list of active customers is read from the database and cached for a short time per container. When it cannot be read, only the static list is allowed.
- **Not changed**: authentication and authorization (CORS is a browser rule, not an access control), the routes, the console of ADMIN, the CORS of the customer API and of Maestra (their `CorsAllowedOrigin` is a template parameter and already follows the customer).

## Capabilities

### New Capabilities
- `admin-customer-console-cors`: which origins the identity API of ADMIN allows, who computes them, how a preflight and a normal response are answered, and what happens when the list of customers cannot be read.

### Modified Capabilities
<!-- None in openspec/specs: the requirement "The identity API accepts calls from the console of each customer" of tenant-provisioning-automation is still a change delta (not archived). Its sentence "Until the allowed origins follow the customers (OQ-17), the list of the stage SHALL carry the console origin of every customer" is replaced by this change; the last group of tasks updates it. -->

## Impact

- Code (`CC_SUIT_ADMIN/backend`): new `src/http/cors.ts` (the policy), `src/handlers/api.ts` or its adapter (preflight and response headers), a read of active tenants in `src/tenants/`, `serverless.yml` (no `cors`, one route), `serverless/params.qa.yml` (the line of `dealer` goes), `src/handlers/serverless-config.test.ts` (it pins the list and the gateway block).
- AWS: the HTTP API loses its CORS configuration and gains one route; a deploy of the pipeline of ADMIN replaces both. Every browser call to the identity API now passes through the Lambda, so a preflight costs one invocation (cached by the browser for `maxAge`).
- Customers: none to reprovision. Consoles keep calling the same origin.
- Not in this change: the same-origin option through CloudFront (rejected, see the design), and the action that reruns a step for an active customer (its own change).
