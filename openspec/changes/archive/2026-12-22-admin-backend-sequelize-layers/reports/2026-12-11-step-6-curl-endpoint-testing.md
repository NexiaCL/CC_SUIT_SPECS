# Step 6 Report - Manual Endpoint Testing with curl

- Date: 2026-12-11
- Change: admin-backend-sequelize-layers
- Agent: Claude (Sonnet 5.5), Node 22.22.3

## Setup
- Local database `cc_admin` (docker compose, migrated by Liquibase), environment of `backend/.env.example`.
- `npm run bootstrap:platform-user` created the first staff user (role `security`); a fresh `ISSUER_KEY_PATH` was used
  because an old `k1` key file from an earlier run existed while `signing_key` was empty.
- `npm run dev` served on `http://127.0.0.1:3100`; every call below went through Sequelize models.

## Results
| Call | Expected | Got |
| --- | --- | --- |
| `GET /.well-known/jwks.json` | 200 | 200 |
| `POST /platform/auth/token` valid / wrong password | 200 / 401 | 200 / 401 `INVALID_CREDENTIALS` |
| `GET /platform/tenants` (empty) | 200, no items | 200 `{"items":[]}` |
| `GET /platform/country-profiles` | CL v1 published | 200, CL v1 published |
| `GET /platform/audit?limit=2` | 200, newest first | 200, `staff.signin_failed` first |
| `POST /platform/tenants` as `security` | 403 | 403 `FORBIDDEN` (permission matrix) |
| `POST /platform/users` (`sales`) | 201 | 201 |
| `POST /platform/tenants` as `sales` | 201, pending, plan snapshot, open request | 201, entitlements copied from the plan, one open request |
| same alias again | 409 | 409 `ALIAS_TAKEN` (unique violation read through Sequelize) |
| `POST /platform/change-requests/:id/decision` approve | tenant active, invitation sent | 200, tenant `active`, profile pinned to 1, `invitation_delivery: sent` |
| `GET /k1/tenants` without key / with key | 401 / the active tenant | 401 / 1 item, `last_event_version: 1` |
| `GET /k1/tenants/:id` | state | 200 |
| `POST /auth/invitations/accept` (token from the mailbox file) | 201 | 201, role `tenant_admin` |
| `POST /auth/token` (tenant) | 200 | 200 |
| `GET /tenant/self`, `/tenant/self/entitlements` | own tenant only | 200, own tenant (row-level security) |
| `POST /auth/refresh` twice with the same token | 200, then 401 | 200, then 401 `INVALID_REFRESH_TOKEN` |
| `PUT /platform/tenants/:id/entitlements` version 1 | 200, version 2 | 200, `max_stores: 9`, version 2 |
| same with stale version | 409 | 409 `VERSION_CONFLICT` |
| `GET /k1/tenants/:id` after the edit | version 2, event 2 | `entitlements_version: 2`, `last_event_version: 2` |

Suspension and reinstatement were not called with curl: their database tests (`tenant-lifecycle.db.test.ts`,
`tenant-auth.db.test.ts`) passed in step 5 and cover the revocation of refresh tokens.

## Cleanup
The data above lives in the local development database; step 7 ends with `npm run e2e:teardown`, which resets the
database and removes `backend/.local`.
