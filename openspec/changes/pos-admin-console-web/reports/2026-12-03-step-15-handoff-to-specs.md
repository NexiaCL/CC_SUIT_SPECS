# Step 15 Report - Handoff to the specs workspace

- Date: 2026-12-03
- Change: pos-admin-console-web (job 020), repository `CC_SUIT_ADMIN`, branch `factory/020-pos-admin-console-web`

## Backend gaps found (not patched)
1. No plan catalogue endpoint (OQ-PA1): the plan is a free text field, `UNKNOWN_PLAN` comes from the server.
2. No cross-tenant list of open change requests (OQ-PA2): the approvals page lists `status=pending` and reads each tenant's detail (N+1 calls, first page of 50).
3. No requester name or email for non-security roles (OQ-PA3): the UI shows the first 8 characters of the id, or "you".
4. No entitlement key catalogue (OQ-PA4): keys are those of the tenant object.
5. The tenant detail has no "invitation accepted" flag: Reissue is offered to every active tenant and the 409 `INVITATION_ALREADY_ACCEPTED` hides it afterwards.
6. `SELF_APPROVAL_FORBIDDEN` is only reachable for requesters that hold `tenant.approve`; sales (the only role that can create a tenant) gets `FORBIDDEN` on its own activation request. Consistent with the matrix, but the spec scenarios assumed otherwise (fixed in the spec text).
7. `VALIDATION_FAILED` messages have two shapes (`Invalid value for: ...` and `<key> must ...`); a stable `fields` member would be easier for clients.

## Open questions and the defaults used
OQ-PA1 free text plan code; OQ-PA2 pending filter plus detail reads; OQ-PA3 short id and "you"; OQ-PA4 keys of the tenant object; OQ-PA5 reject needs a reason in the UI (done); OQ-PA6 no re-authentication dialog, sign-in page with return URL; OQ-PA7 staff user administration and support grants UI left for later; OQ-A2 matrix mirrored as a constant and pinned by a test; OQ-W1 to OQ-W6 same defaults as the tenant console (copy of `core/` and `shared/ui/` guarded by a hash manifest, no shared package yet; bundle budget 500 kB gzip, measured 101 kB for main and styles).

## Differences to report: `core/` and `shared/ui/` versus job 021 (canonical owner)
The canonical core did not exist when this job started, so this app has its own implementation following design W10 and the manifest format (`<sha256>␣␣<path>`, sorted, specs and `core/auth/auth.service.ts` excluded; same `check-core-drift.mjs --write` behaviour). When 021 committed its core (`bb00f07`), `check-core-drift.mjs` against it reported 43 differences: 21 files with the same path but other content and 22 files only in one of the two trees. Main structural differences: 021 has `core/errors/api-error.ts` and `error-text.service.ts` (this app: `core/http/api-error.mapper.ts`), `core/auth/auth.interceptor.ts`, `refresh-coordinator.ts`, `session.service.ts` (this app: `core/http/auth.interceptor.ts`, no refresh), `core/config/config.ts` with two URLs (`issuerBaseUrl`, `apiBaseUrl`, `fleetRefreshSeconds`; this app: `config.model.ts`, one URL), `TranslatePipe` and `format-time.pipe.ts` in templates (this app: `i18n.t()` calls), `button.component.ts`, `dialog.component.ts`, `confirm-dialog.component.ts`, `alert`, `status-dot`, `text-field` (this app: `ui-button.directive`, `ui-dialog`, `ui-badge`, `ui-error-panel`, `ui-loading`, `busy.directive`). The copy is therefore **not** byte for byte. Recommended follow-up: a small change that adopts the 021 core here (task 2.0 as written) and moves the two `Ui*`/`busy` pieces that only this app has into the canonical set or into the app. The only app-specific core file is `core/auth/auth.service.ts` (staff variant, no `refresh` member, `endSession`).

## Other facts for the orchestrator
- Job 021 and this job both default to port 3100. Run 020's backend with `HTTP_PORT=3110` while 021 is running.
- While cleaning up processes I ran `pkill -f dist/scripts/dev-server` twice; that pattern also matches a dev server of another worktree, so job 021's backend on 3200 may have been stopped once (it was running again afterwards). Not repeated.
- `npm install` in `web/` needs npm 11 (`npx npm@11 install`) because npm 10.9 crashes on the Vitest peer set.
