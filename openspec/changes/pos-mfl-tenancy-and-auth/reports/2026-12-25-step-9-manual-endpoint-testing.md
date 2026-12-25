# M03 step 9: manual endpoint testing (MFL run 1, lane l4)

The dev server was started from a tsc build of the service in a scratch folder (the repository has no TypeScript runner), on `127.0.0.1:3400`, against the `mfl_fiscal` database of the slot (port 55440) as `mfl_fiscal_app`, with a local JWKS server on `127.0.0.1:3999` and run-time tokens (never recorded here). Two tenants were inserted (`...0a0` active, `...0a1` suspended) and removed afterwards.

| Request | Status | Notes |
|---|---|---|
| `GET /health` | 200 `{"status":"ok"}` | `cache-control: no-store`, `x-correlation-id` generated |
| `GET /v1/ping` with no token | 401 `UNAUTHENTICATED` | envelope with `correlationId`, `x-correlation-id` header |
| `GET /v1/ping`, valid token, suspended tenant | 403 `TENANT_SUSPENDED` | |
| `GET /v1/ping`, valid token, active tenant | 200 `{"status":"ok","tenantId":"...0a0"}` | |
| `GET /nope` with `X-Correlation-Id: abc-1` | 404 `NOT_FOUND` | id echoed in header and body |
| `POST /v1/ping`, 1,048,577 bytes | 413 `PAYLOAD_TOO_LARGE` | answered before authentication |

State restored: the stub tenant rows were emptied after the run and the server process was stopped. The stub is `/v1/ping` (GET and POST).
