# Step 8 Report - Manual Endpoint Testing with curl

- Date: 2026-12-12
- Change: admin-backend-serverless-deploy
- Agent: Claude (Sonnet 5.5), Node 22.22.3

No route changed in this change; the calls prove that the application still answers over the migrated database and that the functions
file (now with the VPC and the domain mapping) did not touch the handlers. Nothing ran in AWS.

## Setup
`npm run db:up`, `db:reset`, `.env` copied from `.env.example`, `npm run bootstrap:platform-user` (role `security`), `npm run dev` on
`http://127.0.0.1:3100`. Scripts: scratchpad `curl-check.sh`, `curl-part2.sh`, `curl-part3.sh`.

## Results
| Call | Expected | Got |
| --- | --- | --- |
| `GET /.well-known/jwks.json` | 200 | 200 |
| `POST /platform/auth/token` wrong password / valid | 401 / 200 | 401 / 200 |
| `GET /platform/tenants`, `/platform/country-profiles`, `/platform/audit?limit=2` | 200 | 200 each |
| `POST /platform/tenants` as `security` | 403 | 403 |
| `POST /platform/users` (`sales`) and its token | 201 / 200 | 201 / 200 |
| `POST /platform/tenants` as `sales` | 201 | 201 |
| same alias again | 409 | 409 |
| `POST /platform/change-requests/:id/decision` approve | tenant `active`, invitation sent | 200, `active`, `sent` |
| `GET /k1/tenants` without key | 401 | 401 |
| `GET /k1/tenants`, `/k1/tenants/:id` with `X-Service-Key` | 200, one item | 200, 1 item |
| `POST /auth/invitations/accept` (token from the mailbox file) | 201 | 201 |
| `POST /auth/token` (tenant), `GET /tenant/self`, `/tenant/self/entitlements` | 200 | 200 each |
| `POST /auth/refresh` twice with the same token | 200, then 401 | 200, then 401 |
| `PUT /platform/tenants/:id/entitlements` as `security` | 403 | 403 (the role lacks `entitlement.edit`: correct by the matrix) |
| same as `sales`, version 1 | 200, version 2 | 200, version 2 |
| same again with the stale version | 409 | 409 |

## Cleanup
Backend stopped, `npm run e2e:teardown` reset the database (counts equal to the baseline), `backend/.env` and `backend/.local` removed.
