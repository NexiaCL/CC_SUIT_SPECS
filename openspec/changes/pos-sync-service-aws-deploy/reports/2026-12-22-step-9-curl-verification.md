# Step 9: curl verification of the deployed service (pos-sync-service-aws-deploy)

Date 2026-12-22, environment QA, customer `dealer`, host `https://pos.dealer.nexia.cl`. No token appears in this report: the checks below need none, and a real device token of the enrolled terminal is exercised from the terminal in step 10.

## State of the deployment before the checks

| Item | Result |
|---|---|
| Release | `pos-sync/latest.json` = `20261222T031248-cba0839` (POS `qa` = `cba0839`), published by the pipeline `ccsuite-possync-qa-release` |
| Update of `dealer` | steps `migrations`, `pos-sync` and `smoke-checks` ran after the retry; the worker log of ADMIN holds no error after the last failure |
| Stack | `dealer-qa-pos-sync` `CREATE_COMPLETE`: API, custom domain and mapping, two DNS records (A and AAAA), three functions `dealer-qa-possync-api`, `-health`, `-k5Relay`, the role, the log groups and 19 routes |
| K5 relay rule | `DISABLED`, `rate(1 minute)` |
| DNS | `pos.dealer.nexia.cl` resolves to two addresses |
| Origins read by the step | `/ccsuite/qa/platform/possync/terminal-origins` = `https://localhost,http://127.0.0.1:4203` (version 2) plus the console of the customer |

## Commands and answers

| Task | Command | Answer |
|---|---|---|
| 9.1 | `curl -i https://pos.dealer.nexia.cl/health` | `HTTP/2 200`, `content-type: application/json`, body `null` (see "Findings") |
| 9.2 | `curl -i https://pos.dealer.nexia.cl/pos/v1/stores/<storeId>/operator-snapshot` without a token | `HTTP/2 401` |
| 9.2 | the same with `Authorization: Bearer <invalid token>` | `HTTP/2 401` |
| 9.3 | `curl -i -X OPTIONS` with `Origin: http://127.0.0.1:4203`, `Access-Control-Request-Method: GET`, `Access-Control-Request-Headers: authorization` on the snapshot route | `HTTP/2 204`, `access-control-allow-origin: http://127.0.0.1:4203`, `access-control-allow-methods: GET,PATCH,POST,PUT`, `access-control-allow-headers: authorization,content-type,if-match,if-none-match,x-correlation-id,x-sync-api-version`, `access-control-max-age: 600` |
| 9.3 | the same with `Origin: https://localhost` | `HTTP/2 204`, `access-control-allow-origin: https://localhost` |
| 9.3 | the same with `Origin: https://evil.example.test` | `HTTP/2 204` with no `access-control-allow-origin`: the browser refuses it |

## What these checks prove, and what they do not

- The function starts: a request with no token answers 401 only after the start has read its configuration from SSM, so the parameters `possync/db/*` and `platform/possync/*` are readable by its role and complete.
- The smoke check of ADMIN (`/health` = 200 and a connection to the `possync` database as its app role) ran after the stack and left no error in the worker log.
- Not exercised here: a request with a valid device token (the 200 of the operator snapshot, the 403 for another store, the validation answer of `POST /sync/v1/uploads`). They need the private key of an enrolled terminal; they are covered in step 10 from the terminal itself and by the local curl run of P05 (`pos-cloud-operator-directory`, step 7 report). Tasks 9.2 and 9.4 stay open for that reason.

## Findings

1. **Health body**: the answer is 200 with body `null`, not `{"status":"ok"}`. The handler `src/handlers/health.ts` is a synchronous function; the Node 22 Lambda runtime ignores the value returned by a handler that is not `async`. Invoking the function directly gives the same. It does not change the status the smoke check needs; making the handler `async` is a small follow-up that needs a new release.
2. **`capacitor://localhost`**: API Gateway refuses a CORS origin that is not `http://` or `https://`. The value was removed from `terminal-origins` of QA; an iOS terminal needs the Lambda to answer CORS (design D8, OQ-PS1).
3. **Three failures on the way to this state**, all fixed and documented in `design.md` (section "Differences found by the build") and in tasks 1.5, 4.6 and 5.10: the API role of ADMIN did not read `pos-sync/*`; the changeset `0301` fixed `search_path = public`; the names of the template collided with `tenant-admin-api`.
