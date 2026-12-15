# Step 14 Report - E2E Testing with Playwright

- Date: 2026-12-11
- Change: tenant-provisioning-automation
- Agent: Claude Code
- Chromium headless, `es-CL`, one worker

## Console of the platform (`CC_SUIT_ADMIN/web`): screen of the provisioning run (group 8)

Backend `npm run dev` (port 3100, local adapters, **`PROVISIONING_ENABLED=false`**), console `npm start` (port 4201),
staff seeded with `npm run e2e:seed`, `npx playwright test`.

Result: **22 passed**, among them the 4 specs of `e2e/provisioning.spec.ts` (the run followed step by step from
`provisioning` to `active`, the error of a failed run and no Retry for staff that may only read, Retry from the failed
step, no serious accessibility violation with axe). The other 18 are the existing specs (sign-in, tenants, approvals,
audit, session, errors, accessibility); none broke.

A first run against a backend with `PROVISIONING_ENABLED=true` failed 2 of the 4 provisioning specs: they script the
progress of the run in the browser and expect the real tenant to be `active` at the end, which is the behaviour with
the flag off (the local backend has no worker). With the flag on the tenant stays `provisioning`. The specs were not
changed; they were run in the setup their README describes.

## Console of the tenant admin (`CC_SUIT_TENANT_ADMIN/web`): task 9.7

`npm run e2e` with the local variables of `.env.example` exported (without a `.env` the seed's `k1:consume` cannot read
its configuration and stops before the specs): it builds the unit and the console, resets the database, seeds it and
starts the fake issuer, the API and the console itself.

Result: **27 passed**, among them the 4 specs of `e2e/accept-invitation.spec.ts`: the invitation link leaves no token in
the address bar and ends at the sign-in page with its notice; a password shorter than 12 characters is refused before
any request; an expired invitation is explained and the person stays on the page with the field empty; a link without a
token shows a message and no form. The fake issuer got the route `POST /auth/invitations/accept` for them.

## Data restored

ADMIN: servers stopped and `npm run db:reset` (tenant 0, platform_user 0, reference data only). Tenant admin: the teardown
of the harness (`npm run e2e:teardown`: database reset and the generated E2E files removed); `tenant_ref` 0, `store` 0.
No process was left listening on the ports 3100, 3200, 4200 and 4201.
