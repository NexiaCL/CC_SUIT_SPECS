# Step 7 Report - E2E Testing with Playwright

- Date: 2026-12-11
- Change: admin-backend-sequelize-layers
- Agent: Claude (Sonnet 5.5), Node 22.22.3

## Setup
- `npm run e2e:teardown` reset the local database and removed `backend/.local` (this also cleaned the data of step 6).
- Backend: `npm run bootstrap:platform-user`, then `PROVISIONING_ENABLED=false npm run dev` (Sequelize models, layers
  resolved by name) on `http://127.0.0.1:3100`.
- Frontend: `npm start` (Angular dev server) on `http://localhost:4201`; `npm run e2e:seed` created the four staff users.
- Command: `npm run e2e` in `frontend/` (Playwright, Chromium, 1 worker).

## Result
22 passed, 0 failed (42.2 s): accessibility (3), error states (6), lifecycle with a second approver (2), main flow
(2), provisioning screens (4), session handling (5).

## Fix found on the way
`frontend/e2e/support/teardown.mjs` still looked for the database script and `.local` at the repository root, but
they live in `backend/` since the restructure. It now uses `backend/`; the teardown ran successfully after the fix.

## Cleanup
Both servers were stopped, `npm run e2e:teardown` reset the database (no tenants, no platform users left).
