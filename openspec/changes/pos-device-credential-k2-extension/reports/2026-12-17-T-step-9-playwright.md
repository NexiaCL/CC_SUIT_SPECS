# Step T9 Report - E2E with Playwright (CC_SUIT_TENANT_ADMIN)

Date: 2026-12-17. Worktree `.factory-worktrees/e1-k2-device/CC_SUIT_TENANT_ADMIN`, branch `feature/tenantadmin-device-credential-k2`.
Command: `npm run e2e` in `frontend/` (it builds the backend and the console, tears down and seeds the local database, then
runs Playwright against the fake identity unit, the harness of the backend on 3200 and the production build of the console on
4200). The `node_modules` of the frontend is a link to the one of the primary checkout. Trace, screenshot and video are off
(security review L-7), so no credential is stored.

## Result

**39 passed in 2.1 minutes, 0 failed, 0 skipped**, exit 0. They include the specs this change had to keep green:

- `e2e/fleet.spec.ts` (the fleet dashboard against the K9 simulator, five scenarios): the driver now signs K2 device tokens with
  the development key (`src/dev/dev-token`, shared with the fake issuer and the harness), the enrolment sends the JSON text of a
  JWK, and the harness composes the stand-in issuer; the ingestion verifies the tokens through `K2DeviceCredentialVerifier`.
- `e2e/zz-resilience.spec.ts`: the harness restarts with the same environment, with no development credential variable.
- The session, accept-invitation, stores, terminals and accessibility specs run unchanged.

## What was changed to keep them green (smallest edit, OQ-E1-8)

`playwright.config.ts` and the two specs no longer set `DEVICE_CREDENTIAL_DEV_KEY`; `e2e/support/k9-driver.ts` passes the folder of the
development key and the key set file instead of the HMAC key; `e2e/support/api.ts` enrols with the JSON text of a P-256 public
JWK of the shape the issuer checks (the stand-in refuses anything else, as ADMIN does); `test-support/k9-http/http-driver.ts` signs
device tokens. P21 owns the later replacement by real nodes.

## Restore

`npm run e2e:teardown` reset the database and removed the E2E files; the database was compared with the baseline of the T7 report:
identical, and no server was left running.
