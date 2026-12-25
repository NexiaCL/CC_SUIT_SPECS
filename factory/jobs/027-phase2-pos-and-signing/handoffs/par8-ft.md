# Handoff par8 lane ft (2026-12-24)

Worktree `.factory-worktrees/par8/ft/CC_SUIT_POS`, branch `par8/ft`, one commit on top of b8f294d (hash: see `git log -1`). Change `pos-terminal-customer-facing-till`. Not pushed.

Done (artifacts first: design D8 and new D8b, safe-messages spec scenarios, tasks group 5b ticked, OQ-CF5 and 12.2 dark note, customer-zone spec contrast line; `openspec status` 4/4):
1. discount, suspend, recall (4 classes) now `absolute`; static test in `checkout-static.spec.ts`; README fixed. Approval dialog (PIN) can appear over the till: now mounted inside `main[data-zone=cashier]` with `contained` input (absolute), fixed body overlay elsewhere; two tests in `operator-login.providers.spec.ts`.
2. `app.ts` hides status bar and menu on `/checkout*`; the checkout page renders both inside the cashier zone. Tests: `app.spec.ts` (shell per route), page spec (probe status slot and nav item only inside cashier zone).
3. `customer-view.ts`: `quantityText` was wrong for `UN`/`UNIT` (showed `3,000 un`), now `3 x UNIT`; exported and reused by `cart-grid.component.ts`. Tests: CLP percent discount (rounded gross, no SCALE_EXCEEDED) and count vs weight.
4. Tasks 12.1 to 12.5 left open (need the user's enrolment code and operator PIN); light screenshots only until `pos-terminal-visual-redesign`.

Verified: `terminal:test` 95 files, 827 tests passed; typecheck ok; lint 0 errors (1 old warning in replica-status spec); `terminal:build` ok; `check:i18n` ok; `check:terminal-build` ok; check:secrets, vendor, ownership, no-key-deps ok. Full `verify:fast` chain not run end to end (unit tests of other workspaces not run; no change there).
Ownership gap (L7 --base b8f294d: 6 outside): `app.ts`, `app.spec.ts`, `core/nav-menu.component.ts` and `operator-login/approval-dialog.component.ts`, `operator-login.providers.ts` and its spec. Smallest changes, named here.
Extra: `NavFocusRequest` (nav-menu) keeps the focus-to-heading move now that the page owns its menu instance (existing wiring test caught it). `index.html` CSP untouched.
Risks: `manual-payment-dialog` of the pay screen is still `fixed` (the pay screen has no customer zone, so the whole page is shopper-visible; OQ-CF4). `NavFocusRequest.pending` stays set if a link click does not navigate. Cashier loses the status bar on `/checkout/pay` (hidden by decision D8b).
Glossary: `build.py` ran in the specs repo; nothing committed there.
