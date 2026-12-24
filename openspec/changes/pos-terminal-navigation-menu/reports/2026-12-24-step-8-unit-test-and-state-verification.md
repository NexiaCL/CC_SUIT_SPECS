# Step 8 Report - Unit Tests and State Verification

- Date: 2026-12-24
- Change: pos-terminal-navigation-menu
- Agent: cc-pos-agent (run 6, lane nav, worktree `.factory-worktrees/par6/nav/CC_SUIT_POS`, branch `par6/nav`, base `qa` 19e76d6)

## Commands Executed
- `npm run terminal:test` (baseline and final), `npm run typecheck`, `npm run lint`, `npm run terminal:build`, `node scripts/check-i18n.mjs`
- `node scripts/check-lane-ownership.mjs orchestrator --base 19e76d6`

## Unit Test Results
- Baseline (before): 53 files, 508 passed, 0 failed, 0 skipped.
- Final: 58 files, 535 passed, 0 failed, 0 skipped (+27 tests: nav-item 6, nav-menu.component 7, nav-menu.wiring 8, nav-strings 2, blocked-banner 4).
- Typecheck: exit 0. Lint: exit 0 (one pre-existing warning in `replica-status-slot.component.spec.ts`). Build: exit 0. `check-i18n`: consistent.
- Mutation spot check (7.3), each caught by the suite and restored: drop the operator check (4 fail), drop the permission check (3 fail), remove `/checkout/pay` from `FOCUS_ROUTES` (3 fail), banner link for every reason (1 fail), drop the focus move (1 fail).

## Scenario map (7.2)
| Scenario | Test file | Test |
|---|---|---|
| Signed in | `core/nav-menu.wiring.spec.ts` | a signed-in operator sees Venta and Caja as links |
| Nobody signed in | `core/nav-menu.wiring.spec.ts`, `core/nav-menu.component.spec.ts` | lists nothing when nobody is signed in; renders nothing without an operator |
| A new lane adds an entry | `core/nav-menu.wiring.spec.ts` | a provider of NAV_ITEM outside the shell appears after the others |
| Operator may open a till | `core/nav-item.spec.ts` | shows till.open to a cashier of the default table |
| Operator may not | `core/nav-item.spec.ts`, wiring | hides an entry whose permission the roles lack; hides Caja from a role without till.open |
| Policy table changes | `core/nav-menu.component.spec.ts` | re-evaluates when the operator or the policy changes |
| Paying | `core/nav-item.spec.ts`, wiring | gives none on the focus routes; hides the menu on /checkout/pay |
| Back on the sale | `core/nav-menu.component.spec.ts` | hides on the focus routes and comes back |
| Sale, till, sale | `core/nav-menu.wiring.spec.ts` | follows Caja and Venta on the same Router and store, and the two-line draft is offered again |
| Keyboard | `core/nav-menu.wiring.spec.ts` | after a link is followed with the keyboard, focus moves to the main heading (Tab and Enter are native link behaviour; not simulated by jsdom) |
| Current place | `core/nav-menu.component.spec.ts` | marks only the link of the current route with aria-current |
| No-till banner link | `features/checkout/blocked-banner.component.spec.ts`, wiring | NO_TILL with till.open links to /till; the NO_TILL banner link opens /till |
| Another reason | `blocked-banner.component.spec.ts` | every other reason renders no link |
| English | `core/nav-menu.component.spec.ts`, `blocked-banner.component.spec.ts` | reads the texts of the active language |

## State verification
- `git status` of the worktree: only the files of this change (see handoff); nothing under `vendor/**`; no probe files; no Docker used.

## Differences between artifacts and build (fixed in the artifacts first)
1. Design D6 and task 5.1 named a key `checkout.banner.NO_TILL.actionLink`; the existing key is `checkout.blocked.NO_TILL.action` and its text is already the link text. No new banner key.
2. Design D4 named a helper `canNavigate(permission)`; built as `allows(policy, operator, permission)` in `core/nav-item.ts`, also used by `visibleNavItems`.
3. Scenario Keyboard needs focus on the new heading: the browser leaves focus on the old link after a router navigation and `autofocus` does not fire on route changes. `NavMenu` moves focus to `main h1` after a followed link (design D6, task 2.2 amended).
4. `checkout/testing/page-harness.ts` gained `provideRouter([])` (the banner now needs a router).

## Outcome
- Step 8 status: PASS
- Blocking issues: none. Open: 10.2 (manual dev-server check and screenshots) not run, no browser in this lane.
- Ownership: `check-lane-ownership.mjs` has no lane `nav`; run as `orchestrator` it reports only the i18n key `nav` in both catalogues as outside (16 paths checked, 2 outside). The integration must allow the `nav` key (orchestrator or the owning lane `jsonKeys`).
- No MFL dependency; nothing blocked by MFL.

## Step 9 (curl): N/A
This change adds no endpoint or server; the menu and the banner link are local screens.

## Step 10.1 Playwright scenarios (for P23)
One per scenario of the spec (the map above); the PIN is never typed into a recorded step. No `apps/terminal/e2e/` file written here.
