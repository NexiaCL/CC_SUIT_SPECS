# Tasks: POS terminal navigation menu

Requirements live in `specs/terminal-navigation-menu/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, base `qa` (`.githooks/DISABLED` exists there, so commits and pushes run without the checks). Reports go to `openspec/changes/pos-terminal-navigation-menu/reports/` of the specs workspace.
No Docker. The terminal uses Vitest through `ng test` with Node 22 (`/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`); the web build keeps its store in memory.
Page specs that replace a token with a fake cannot see a broken factory: group 6 builds the real providers and the real routes.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/pos-terminal-navigation-menu` from `origin/qa` in `CC_SUIT_POS`; do not work on `qa` directly (build note: branch is `par6/nav` (run 6 worktree), not `feature/...`)
- [x] 0.2 Verify branch and clean status (the local `index.html` of the user is not part of this change); run `npm run terminal:test` and confirm it is green before any change (build note: baseline 53 files, 508 tests green)
- [x] 0.3 Confirm the inputs: the shape of `PermissionRequest` in `packages/pos-core/src/permissions/evaluate.ts`, `OperatorContext` and `NO_OPERATOR_CONTEXT`, `BlockedBanner` in `features/checkout`, `STATUS_SLOT` as the pattern of the token. If the permission request needs more than a permission name, update design D3 first (build note: `PermissionRequest` needs only `{ permission }`; design D3 unchanged)

## 1. Entries and the rules without screen (specs: entries, permissions, focus screens)

- [x] 1.1 Write failing tests for `visibleNavItems(items, operator, policy, url)`: no operator gives none, order kept, an entry without permission always shown, an entry with `till.open` shown for `cashier` of `DEFAULT_POLICY_TABLE` and hidden for a role without it, the three focus routes and their sub-paths give none, `/checkout` and `/till` give the list
- [x] 1.2 Implement `core/nav-item.ts` (`NavItem`, `NAV_ITEM`, `FOCUS_ROUTES`) and the pure function; make 1.1 pass

## 2. The menu component (specs: menu while signed in, accessibility)

- [x] 2.1 Write failing component tests: renders a labelled `nav` with native links in order, `aria-current="page"` only on the link of the current route, nothing without an operator, nothing on the focus routes and back again, re-evaluates when the operator signal or the policy signal changes
- [x] 2.2 Implement `core/nav-menu.component.ts` (`OnPush`, signals, `RouterLink` and `RouterLinkActive`), with the optional `OperatorContext` and its fail-closed default and the focus move to the main heading after a followed link (spec scenario Keyboard); make 2.1 pass
- [x] 2.3 Test that the component binds no key (no `keydown` listener on the document) and that the keys of the sale map and the reserved keys are untouched (`checkout-static.spec.ts` style check)

## 3. Wiring (specs: new lane adds an entry, session kept)

- [x] 3.1 Write a failing test that a provider of `NAV_ITEM` outside the shell appears in the menu with the shell code unchanged
- [x] 3.2 Add `<app-nav-menu />` to the template of `app.ts`; register `Venta` (`/checkout`) in `checkout.providers.ts` and `Caja` (`/till`, `till.open`) in `till.providers.ts`; make 3.1 pass and keep `app.spec.ts` and `app.routes.spec.ts` green

## 4. The banner link (spec: the no-till banner leads to the till)

- [x] 4.1 Write failing tests for `BlockedBanner`: reason `NO_TILL` with `till.open` renders a link to `/till`; without the permission it renders the plain text; `NO_REPLICA` and `NO_OPERATOR` render no link
- [x] 4.2 Implement `ACTION_LINKS` and the shared `allows(policy, operator, permission)` helper of design D4; make 4.1 pass

## 5. Texts (spec: both languages)

- [x] 5.1 Write the failing parity test for the new keys (`nav.label`, `nav.sale`, `nav.till`; the banner link reuses `checkout.blocked.NO_TILL.action`, so no `actionLink` key) in `es-CL` and `en`; add the keys and make it pass

## 6. Real wiring spec (design D5)

- [x] 6.1 Write `core/nav-menu.wiring.spec.ts`: the real `providers` of the shell and of the `checkout` and `till` features, `provideRouter(routes)`, a test `OperatorContext`, a `RouterTestingHarness`. Scenarios: signed in lists Venta and Caja; nobody signed in lists none; `/checkout/pay` hides the menu; a role without `till.open` hides Caja; the same `Router` and the same store object before and after following Caja; the draft with two lines is offered by `recoverDrafts` after Caja and back; the banner link opens `/till`
- [x] 6.2 Make 6.1 pass; if it fails for a reason of the wiring, fix the wiring (documents first when the cause is a requirement)

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the tests of the terminal; fix any test that fails only because the shell template or a provider list gained an entry (documents first when the cause is a requirement)
- [x] 7.2 Map every scenario of `specs/terminal-navigation-menu/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 7.3 Mutation spot check by hand: drop the operator check, drop the permission check, remove `/checkout/pay` from `FOCUS_ROUTES`, render the banner link for every reason; the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: record `git status` of `CC_SUIT_POS` (only the user's `index.html` modified) and the test count of the terminal before the change
- [x] 8.2 Run targeted tests: the specs of `core/` and `features/checkout` and `features/till`; record passed, failed, skipped (0 skipped expected)
- [x] 8.3 Run `npm run terminal:test` and the typecheck and lint of the terminal; record totals
- [x] 8.4 Verify the state after the tests equals the baseline (no leftover file, nothing under `vendor/**` changed); restore if not
- [x] 8.5 Create `openspec/changes/pos-terminal-navigation-menu/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [x] 8.6 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in the report: this change adds no endpoint or server; the menu and the banner link are local screens

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 10.1 List in the report the Playwright scenarios this change needs, one per scenario of the spec; write them under `apps/terminal/e2e/` only if that folder exists and belongs to this work; the PIN is never typed into a recorded step (build note: scenarios listed in the report scenario map)
- [ ] 10.2 With the dev server of the terminal (`npm start`, port 4203) check by hand, without a reload: enrol, sign in, follow "Caja", open the till with a float, follow "Venta"; record screenshots of the menu on `/checkout`, on `/till` and the banner link, in the report (NOT RUN: no browser or dev server in this lane; left for P23 or the user)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `apps/terminal/src/app/core/README.md` (or extend it): how a lane registers a `NAV_ITEM`, the permission field, `FOCUS_ROUTES`, and why the shell lists no feature
- [x] 11.2 Add the cross-reference to `pos-terminal-checkout-ui` design (the banner link, D4), documents first
- [x] 11.3 Update `design.md` of this change if the build found a difference (a signature, a key, an order), documents first (CLAUDE.md section 7), and name the change in the report

## 12. Lane gate

- [x] 12.1 If `node scripts/check-lane-ownership.mjs` applies to the branch, run it and paste its output; otherwise record why it does not apply (work outside a factory lane) (build note: no lane `nav` in `scripts/ownership.json`; as `orchestrator` only the i18n key `nav` is outside (see report))
- [x] 12.2 List in the report any contract, port or path this change needed that no earlier contract provides, and the open questions OQ-NM1 to OQ-NM4 with the choice the build kept (build note: no new contract; OQ-NM1 to NM4 kept at their defaults (hide, no shortcuts, top bar, `/checkout`))
