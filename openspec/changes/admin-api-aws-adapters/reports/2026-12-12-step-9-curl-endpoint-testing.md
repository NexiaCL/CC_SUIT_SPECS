# Step 9 Report - Manual Endpoint Testing with curl

- Date: 2026-12-12
- Change: admin-api-aws-adapters
- Agent: Claude (Sonnet 5.5), Node 22

The AWS composition cannot be called here: there are no AWS credentials in the workspace for KMS, SNS, SQS or SES. The calls below run the **local**
composition (`npm run dev`, `ADAPTERS=local`) to show that extracting `assembleRuntime` and the new guard left it unchanged. The AWS mode is covered by the
database tests with a stand-in for KMS (step 8) and by the checks of group 11, which the owner runs after a deploy. A read-only look at the deployed QA API
(2026-12-12, profile `nexiaProd`) showed `GET /.well-known/jwks.json` answering 500 with the log line `ADAPTERS must be "local"`: the failure this change removes.

## Setup
`npm run db:up`, `db:reset`, `.env` copied from `.env.example`, first staff user (`security`), `npm run dev` on `http://127.0.0.1:3100`. Scripts: scratchpad `curl-check.sh`, `curl-part2.sh`, `curl-part3.sh`.

## Results
| Call | Expected | Got |
| --- | --- | --- |
| `GET /.well-known/jwks.json` | 200 | 200 |
| `POST /platform/auth/token` wrong password / valid | 401 / 200 | 401 / 200 |
| `GET /platform/tenants`, `/platform/country-profiles`, `/platform/audit?limit=2` | 200 | 200 each |
| `POST /platform/tenants` as `security` | 403 | 403 |
| `POST /platform/users` (`sales`) and its token | 201 / 200 | 201 / 200 |
| `POST /platform/tenants` as `sales`, then the same alias | 201 / 409 | 201 / 409 |
| `POST /platform/change-requests/:id/decision` approve | tenant `active`, invitation sent | 200, `active`, `sent` |
| `GET /k1/tenants` without key / with the service key | 401 / 200 | 401 / 200 |
| `POST /auth/invitations/accept` (token from the mailbox file) | 201 | 201 |
| `POST /auth/token` (tenant), `GET /tenant/self`, `/tenant/self/entitlements` | 200 | 200 each |
| `POST /auth/refresh` twice with the same token | 200, then 401 | 200, then 401 |
| `PUT /platform/tenants/:id/entitlements` as `security` | 403 | 403 (the role lacks `entitlement.edit`) |
| same as `sales`, then with the stale version | 200 / 409 | 200 / 409 |

## Notes
- The first attempt failed with 500 because an old development server (started 15:40) still held port 3100 over a database that had been reset. It was stopped and the run repeated from a clean state; the results above are from that run.
- `curl-part2.sh` reads the mailbox with a relative path: run it from `backend/`.
- Part 3 ran twice, so the entitlement version of the second pass starts at 2.

## Cleanup
Backend stopped, `npm run e2e:teardown` reset the database, `backend/.env` and `backend/.local` removed.
