## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `03-frontEnd`, verify which branch actually holds the current, up-to-date app source (check for uncommitted work on the most recent feature branch first, per the precedent from the last 3 changes — do not assume `master`, it has been a scaffold before); create feature branch `feature/frontend-tenant-theming-refresh` from there — `feature/frontend-private-nav-menu`'s changes were already committed/pushed (confirmed with user, who chose to commit first); branched from there. Also discovered the `ui-ux-pro-max` skill IS present in this repo's untracked `.claude/skills/` — corrected in `design.md` D7, left untracked/uncommitted (not part of this change's deliverable)
- [x] 0.2 Verify branch creation and current branch status (`git status`, `git branch --show-current`) — clean except untracked `.claude/`, on `feature/frontend-tenant-theming-refresh`

## 1. `AuthService.getCurrentTenantId()` (TDD)

- [x] 1.1 In `auth.service.spec.ts`, add a test "decodes the current tenant id from the access token" (mirroring the existing `getCurrentUserId`/`getCurrentRole` tests' JWT-payload-building pattern) and "returns null when there is no token" — write first, confirm it fails — confirmed 2 compile errors before implementing
- [x] 1.2 Implement `AuthService.getCurrentTenantId(): string | null` using the existing `getPayload()` helper, reading the `tenantId` claim — also added `tenantId?: string` to `JwtPayload` (`core/models/auth-tokens.model.ts`), which didn't have it yet
- [x] 1.3 Re-run and confirm it passes — 10/10 pass

## 2. Fix `ConfigService.getTheming()`/`saveTheming()` request shape (TDD)

- [x] 2.1 In `config.service.spec.ts`, update the "gets the theming config" and "saves the theming config" tests to pass a `tenantId` argument and assert it lands in the query string (`?tenant=<id>`) / request body (`tenantId`) respectively — write first, confirm failures — confirmed 2 compile errors before implementing
- [x] 2.2 Update `ConfigService.getTheming(tenantId: string)` to call `GET config/theming?tenant=${tenantId}`; update `saveTheming(tenantId: string, input: ThemingConfig)` to include `tenantId` in the PUT body (design.md D2)
- [x] 2.3 Re-run and confirm all `ConfigService` tests pass
- [x] 2.4 Update `BrandingPage` (the only current caller): inject `AuthService`, pass `authService.getCurrentTenantId()!` to both calls; update `branding.page.spec.ts`'s mocks/assertions accordingly — confirm compile passes and existing `BrandingPage` tests still pass — 17/17 pass across both spec files

## 3. `ThemeService` (TDD)

- [x] 3.1 Write `theme.service.spec.ts` first, covering: (a) `applyTheme()` calls `configService.getTheming()` with the tenant id from `AuthService`, (b) on success, sets `--color-primary`/`--color-secondary`/`--color-accent` on `document.documentElement.style` to the response values, (c) on error, does not throw and leaves no custom properties set (falls through to the CSS fallback values) — confirm it fails (service doesn't exist yet) — confirmed compile error before implementing
- [x] 3.2 Implement `core/services/theme.service.ts` per design.md D3 — early-returns (no-op) if `getCurrentTenantId()` is null, matching D3's fire-and-forget safety guarantee
- [x] 3.3 Re-run and confirm all cases pass — 3/3 pass

## 4. Wire `ThemeService` into `LayoutComponent` (TDD)

- [x] 4.1 Update `layout.spec.ts`: add a test "calls ThemeService.applyTheme() on construction" — write first, confirm it fails — also added a mocked `ThemeService` provider to all 8 existing test setups first, since without it the real `ThemeService` would fire actual (unmocked) HTTP calls from `LayoutComponent`'s constructor in every test that sets a token; confirmed 1/9 red before wiring
- [x] 4.2 Inject `ThemeService` in `LayoutComponent` and call `applyTheme()` in the constructor (design.md D3 — not an `APP_INITIALIZER`)
- [x] 4.3 Re-run and confirm all `layout.spec.ts` cases pass (existing sidebar/nav-menu tests included) — 9/9 pass

## 5. Backend: update `DEFAULT_THEMING` constant

- [x] 5.1 Update `services-api-maestra/src/api/config/theming/get.ts`'s `DEFAULT_THEMING` to `{ logoUrl: null, colorPrimary: '#1b4ddb', colorSecondary: '#4bd6fd', colorAccent: '#7c6cf6' }` (design.md D5) — one-line constant change, no logic change
- [x] 5.2 Update/confirm `theming.test.ts` still passes with the new default values (adjust any assertion hardcoding the old `#1a73e8`/`#5f6368`/`#fbbc04` trio) — updated the one hardcoded assertion; 6/6 pass

## 6. `index.html`: CSS-custom-property-backed Tailwind tokens (TDD via visual verification, no unit test applies to inline `<script>` config)

- [x] 6.1 Update `tailwind.config` in `index.html`: add `brand-primary`/`brand-secondary`/`brand-accent` resolving to `var(--color-primary, #1b4ddb)` / `var(--color-secondary, #4bd6fd)` / `var(--color-accent, #7c6cf6)`; keep `brand-blue`/`brand-cyan` as deprecated aliases pointing at the same vars, with a comment noting the deprecation (design.md D4, Risks)
- [x] 6.2 Confirm via `ng build` that no existing `bg-brand-blue`/`text-brand-blue`/etc. usage across the app breaks (Tailwind CDN resolves classes at runtime, but a build/serve pass confirms no console errors and visually matches pre-change screenshots for an untouched screen) — build succeeds cleanly; full visual confirmation deferred to section 11's E2E pass

## 7. Glassmorphism visual refresh: auth screens (TDD via visual verification)

- [x] 7.1 Update `login.page.html`, `forgot-password.page.html`, `reset-password.page.html`: replace the flat `bg-white` card with the glass-surface utility composition (design.md D6: `bg-white/70 backdrop-blur-xl border border-white/40 shadow-lg shadow-brand-primary/5 rounded-2xl`); apply the gradient-text treatment to one emphasized word in each screen's main heading — also changed each `<main>`'s flat `bg-gray-50` to a soft gradient wash (`bg-gradient-to-br from-blue-50 via-white to-cyan-50`) per D6's refinement (a plain flat background gives the blur nothing to visibly soften)
- [x] 7.2 Run each screen's existing `.spec.ts` (`login.page.spec.ts`, `forgot-password.page.spec.ts`, `reset-password.page.spec.ts`) and confirm all still pass unmodified — this is a class-only visual change, no logic/DOM-structure change that existing assertions depend on — 16/16 pass

## 8. Glassmorphism visual refresh: private layout shell (TDD via visual verification)

- [x] 8.1 Update `layout.html`: apply the glass-surface treatment to the `<aside>` sidebar and/or `<nav>` navbar per design.md D6 — differentiated by role: sidebar (no content behind it to blur) got a vibrant `brand-primary`→`brand-secondary` gradient instead, providing the "vibrant backdrop" glass surfaces elsewhere need; navbar (sits above scrolling page content) got the actual translucent+blur glass treatment (`bg-white/70 backdrop-blur-xl border-b border-white/40`), which is the technically correct use case for `backdrop-blur`
- [x] 8.2 Re-run `layout.spec.ts` and confirm all cases still pass (structural `data-testid` elements and nav-link testids are untouched by a class-only change) — 9/9 pass

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [x] 9.1 Run the full Vitest suite for `03-frontEnd` and confirm 0 new failures beyond the one pre-existing, unrelated `app.spec.ts` failure already documented in prior changes' reports — 482/483 pass, same single pre-existing failure
- [x] 9.2 Specifically re-check `branding.page.spec.ts`, `config.service.spec.ts`, `auth.service.spec.ts`, `login.page.spec.ts`, `forgot-password.page.spec.ts`, `reset-password.page.spec.ts`, `layout.spec.ts` — every file touched in sections 1-8 — all pass individually (verified per-section as implemented) and together in the full run

## 10. Run Unit Tests and Verify State (MANDATORY)

- [x] 10.1 Run the full Vitest suite (`npm test -- --watch=false`) and capture pass/fail counts — 482/483 pass
- [x] 10.2 Run `npm run build` (development configuration, per this session's established precedent for the production-config gap) and confirm it completes with no new errors — builds cleanly
- [x] 10.3 Create report `openspec/changes/frontend-tenant-theming-refresh/reports/<date>-step-10-unit-test-verification.md` (no database involved — pure frontend change; note explicitly that no backend code changed per design.md's confirmed finding) — see `reports/2026-07-28-step-10-unit-test-verification.md`; also ran the FULL `services-api-maestra` backend suite (not just `theming.test.ts`), 33/33 pass, confirming the one-line default-constant change is safe

## 11. E2E Verification with browser automation (MANDATORY — AGENT MUST EXECUTE)

- [x] 11.1 Start the `03-frontEnd` dev server — started on port 4303
- [x] 11.2 Navigate to `/login`, `/forgot-password`, and (with a `token` query param) `/reset-password`; screenshot each and confirm the glass-surface card and gradient-accented heading render as designed — confirmed via screenshots for all 3
- [x] 11.3 Seed a token (localStorage, per the precedent from `frontend-private-nav-menu`'s E2E step — no live backend needed for this) and navigate to a `/private` route; screenshot and confirm the sidebar/navbar glass treatment renders and the nav menu (from the prior change) still works correctly on top of it — confirmed via screenshot: gradient sidebar, translucent blurred navbar, all 19 nav links + role-gating + active-highlight still work
- [x] 11.4 Confirm via the browser's dev tools/JS console that `getComputedStyle(document.documentElement).getPropertyValue('--color-primary')` returns the expected default (`#1b4ddb`) when no tenant theming call succeeds (no backend running) — proves the CSS fallback path works end-to-end, not just in isolation — the custom property itself is genuinely unset (confirming the fetch failed silently, per design), so verified the *effective* fallback instead via `getComputedStyle(sidebar).backgroundImage` → exact rgb match to `#1b4ddb`/`#4bd6fd`, proving the full `var(..., fallback)` chain resolves correctly
- [x] 11.5 Document all navigated URLs, screenshots, and outcomes in a report at `openspec/changes/frontend-tenant-theming-refresh/reports/<date>-step-11-e2e-verification.md` — see `reports/2026-07-28-step-11-e2e-verification.md`

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 No living doc currently records `03-frontEnd`'s visual/design-token conventions (confirmed in the proposal phase) — no update needed; note this explicitly in the final report — confirmed, noted here
- [x] 12.2 Note in the final report that the `brand-blue`/`brand-cyan` → `brand-primary`/`brand-secondary` mechanical rename across all remaining screens is a deliberate follow-up, not part of this change (design.md Risks) — captured in `design.md`'s Risks/Trade-offs section and `index.html`'s inline code comment
