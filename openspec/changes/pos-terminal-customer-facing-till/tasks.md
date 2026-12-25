# Tasks: POS terminal customer-facing till

Requirements live in `specs/checkout-customer-zone`, `specs/checkout-shopper-safe-messages` and `specs/till-idle-brand-screen`; rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, base `qa` (`.githooks/DISABLED` exists there, so commits and pushes run without the checks). Reports go to `openspec/changes/pos-terminal-customer-facing-till/reports/` of the specs workspace.
No Docker. The terminal uses Vitest through `ng test` with Node 22 (`/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`); the web build keeps its store in memory. The user has a local uncommitted `index.html` CSP edit in `CC_SUIT_POS`; it is not part of this change.
Page specs that replace a token with a fake cannot see a broken factory: group 8 builds the real providers and the real routes.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/pos-terminal-customer-facing-till` from `origin/qa` in `CC_SUIT_POS`; do not work on `qa` directly
- [x] 0.2 Verify branch and clean status; run `npm run terminal:test` and confirm it is green before any change
- [x] 0.3 Confirm the inputs against the code: whether `pos-terminal-checkout-ui` and `pos-terminal-navigation-menu` are on `qa`; the names and inputs of `cart-grid`, `totals-panel`, `blocked-banner` and the checkout page; the shape of `SaleBody` lines and discounts (P08); the component and result data of the `checkout/pay` screen (P10); the dialog components and how they trap focus. If a name or shape differs from `design.md`, update the design first
- [x] 0.4 OQ-CF1 is resolved in `design.md` (logo uploaded in TENANT_ADMIN per store, built in the separate change `tenantadmin-store-logo`). Open that change with `/opsx:propose` before the logo reaches a real terminal; nothing in this change waits on it, because `BRAND_LOGO` defaults to `url: null`

## 1. The customer view, an allow-list (spec: checkout-shopper-safe-messages)

- [x] 1.1 Write failing tests for `toCustomerView(sale, format)`: lines carry only description, quantity text, unit label, unit price, line total and voided flag; a `manualDiscount` becomes a discount row with the generic label (and the percent for `PERCENT_OFF`) and the amount of `discountOf`, never the `reasonCode` or `approvalId`; total and item count; a voided line stays and is excluded from the count; weighted quantity text (`1,500 kg` es-CL, `1.500 kg` en); amounts through `formatDecimal` with no `Number`
- [x] 1.2 Write the allow-list test: the keys of the view equal the allowed list, and a sale body with an extra field produces no extra key in the view
- [x] 1.3 Implement `features/checkout/customer/customer-view.ts`; make 1.1 and 1.2 pass

## 2. Neutral messages (spec: checkout-shopper-safe-messages)

- [x] 2.1 Write failing tests for `customerMessage(key)`: every `checkout.scan.*`, `checkout.error.*` and `checkout.saleError.*` key of the catalogue (not `checkout.scan.label`) is in the map, as a `customer.*` key present in both catalogues or as `null`; an unknown key maps to the generic key; a leak scan over both languages finds no code, permission name, "offline" or "replica"
- [x] 2.2 Implement `customer-messages.ts` and add the `customer.*` message keys to `es-CL.json` and `en.json`; make 2.1 pass

## 3. The customer zone component (spec: checkout-customer-zone)

- [x] 3.1 Write failing component tests: the last line in large type, the total and item count, discount lines, a voided line struck through and marked "Voided", the list scrolls the newest line into view, the new-line cue is an outline plus a text marker and static under reduced motion, `aria-live="off"`, `role="list"`, no announcement of its own
- [x] 3.2 Write the dependency test: the source of the customer zone and idle components names no operator, replica, till or status service (design D4)
- [x] 3.3 Implement `customer-zone.component.ts` (`OnPush`, signals, Tailwind v4 tokens, input `CustomerView` only); make 3.1 and 3.2 pass
- [x] 3.4 Write and pass the legibility test: the size classes map to rem at or above the floor (total 4 rem, last line 2 rem, rows 1.25 rem), `tabular-nums` on amounts, contrast 7:1 over the palette tokens (light theme, the only one the terminal has)

## 4. Idle screen (spec: till-idle-brand-screen)

- [x] 4.1 Write failing tests: idle shows logo and welcome text; `url` null and an image error show the welcome text alone; the first line replaces idle at once; a page opened with no draft shows idle and no line of a closed sale; idle does not disable or take focus from the scan field
- [x] 4.2 Implement the `BRAND_LOGO` token (default `url: null`) and `idle-screen.component.ts`; make 4.1 pass

## 5. Page layout and cashier-zone scoping (specs: customer zone, safe messages)

- [x] 5.1 Write failing page tests: side by side at 1024 px or more and stacked below; at 1024 x 768 the last line, total and scan field are all visible; a closed gate with an empty cart shows the idle screen in the customer zone and the banner in the cashier zone; a recovered draft shows idle until resumed; an unknown scan shows the neutral text in the customer zone and the detailed text in the cashier zone, and the neutral text clears on the next line; selling offline looks the same in the customer zone
- [x] 5.2 Update `checkout-page.component.ts` to render the two zones, move the status slot, key hints, banner, search and dialogs into the cashier zone, and trap dialog focus in that region; make 5.1 pass without changing the keyboard map or the operation queue
- [x] 5.3 Keep the existing checkout page specs green; where a spec asserts a layout detail that this change moved, update it with the reason (documents first when the cause is a requirement)

## 5b. Review fixes of 2026-12-24 (specs: safe messages, customer zone; design D8, D8b)

- [x] 5b.1 Write failing tests: a static test that no dialog source of `features/checkout` uses the `fixed` class; the approval dialog stays inside the cashier zone when it exists (and is a `fixed` body overlay otherwise); on `/checkout` the status bar and menu text is inside the cashier zone only; on `/checkout/pay` nowhere; other routes keep the shell
- [x] 5b.2 Make discount, suspend and recall dialogs `absolute`; mount the approval dialog inside the cashier zone; hide the shell status bar and menu on `/checkout` and `/checkout/pay` and render them in the cashier zone of the page; fix the README claim; make 5b.1 pass
- [x] 5b.3 (build note 2026-12-24: countable base units `UN` and `UNIT` show as `3 x UNIT`; the cashier grid now shares `quantityText` with the customer view; `NavFocusRequest` keeps the focus move after a link now that the checkout page owns its own menu instance) Write the test of `discountOf` with CLP rounding and a manual percent discount, and of `quantityText` for a base-unit countable item (`3 x UNIT`, not `3,000 un`); fix `quantityText` in `customer-view.ts` if wrong

## 6. Payment and closing screens (spec: checkout-customer-zone)

- [x] 6.1 Write failing tests on the `checkout/pay` screen of P10: total, remaining and change use the size classes of the floor; no card number, brand or authorisation code is rendered (OQ-CF4 covers the rest of the screen)
- [x] 6.2 Adjust the P10 template classes minimally; make 6.1 pass

## 7. Texts (specs: strings, idle texts)

- [x] 7.1 Write the failing parity test for every new `customer.*` key (neutral messages, idle welcome, logo alt, "New", "Voided", "Total", "Items", "Change") in `es-CL` and `en`; add the keys and make it pass; `check:i18n` stays green

## 8. Real wiring spec (design D2, D4)

- [x] 8.1 Real wiring (design D2, D4): this change adds no provider, only a root-provided token with a plain default and a component, so there is no late `inject()` to expose as in `CHECKOUT_READY`. The page specs of group 5 mount the real `CheckoutPageComponent` with its real child components and the real `CheckoutStrings`; the default `BRAND_LOGO` is resolved from the root injector by its own test; `checkout.providers.spec.ts` still covers the real factories. No separate wiring spec was written
- [x] 8.2 Record in the report that the end-to-end run of group 12 is the real-browser check of the same wiring

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [x] 9.1 Run the tests of the terminal; fix any test that fails only because the checkout layout moved
- [x] 9.2 Map every scenario of the three specs to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 9.3 Mutation spot check by hand: add a field to the customer view, inject the replica service in the customer zone, map a gate reason to its code text, drop `aria-live="off"`, show the banner in the customer zone; the suite must fail each time; restore

## 10. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 Prepare: record `git status` of `CC_SUIT_POS` (only the user's `index.html` modified) and the test count of the terminal before the change
- [x] 10.2 Run targeted tests: the specs of `features/checkout`, `features/till` and `core/`; record passed, failed, skipped (0 skipped expected)
- [x] 10.3 Run `npm run terminal:test` and the typecheck and lint of the terminal; record totals
- [x] 10.4 Verify the state after the tests equals the baseline (no leftover file, nothing under `vendor/**` changed); there is no database in this change, so state means the working tree and the in-memory store; restore if not
- [x] 10.5 Create `openspec/changes/pos-terminal-customer-facing-till/reports/YYYY-MM-DD-step-10-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 9.2
- [x] 10.6 Mark this step complete only after the tests pass and the report exists

## 11. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 11.1 Record N/A in the report: this change adds no endpoint or server; the customer zone and the idle screen are local screens

## 12. E2E Testing with Playwright MCP (MANDATORY - AGENT MUST EXECUTE)

BLOCKED (2026-12-22, still open 2026-12-24: 12.1 to 12.5 need the user's enrolment code and operator PIN; light screenshots only until `pos-terminal-visual-redesign` adds the dark theme): the web build keeps its store in memory, so every run starts at enrolment and needs a real enrolment code from the `dealer` tenant (QA) and an operator PIN, which the agent does not have. Waiting for the user to provide them, or for a decision to run against a seeded local stack.

- [ ] 12.1 Start the terminal dev server (`npm start`, port 4203) with the Chrome or Playwright tools that are available in the session; if neither can connect, record it and use the Chrome browser tools instead
- [ ] 12.2 Without a reload, enrol, sign in, open the till, and run the flow: idle screen with logo, first scan, a quantity prefix, a weighted item, a void, an unknown code, a product without tax category, pay, hold and return to idle. Screenshot each step at 1366 x 768 and at 1024 x 768, in light (the terminal has no dark theme yet; `pos-terminal-visual-redesign` adds it)
- [ ] 12.3 Measure the computed font sizes and contrast on the real page and compare them with the floor; record the numbers. Reading at 2 m is a human check: write the placeholder values and ask the user to confirm them at the next real run with a shopper in view, and do not mark the floor final
- [ ] 12.4 Confirm that nothing of the operator name, PIN, reason codes or the offline state is visible in the customer zone in any screenshot; the PIN is never typed into a recorded step
- [ ] 12.5 Restore the environment: stop the dev server and close the browser sessions; the web build keeps its store in memory, so nothing persists

## 13. Update Technical Documentation (MANDATORY)

- [x] 13.1 Document in `apps/terminal` (README of `features/checkout` or `core/`): the two zones, the allow-list rule for the customer view, how to add a field to it, the neutral message catalogue and its exhaustive test, `BRAND_LOGO`
- [x] 13.2 Add the cross-reference to the `pos-terminal-checkout-ui` design (D1 components, D5 banner, D9 announcements) and to `pos-terminal-tender-and-receipts`, documents first
- [x] 13.3 Update `design.md` of this change if the build found a difference (a name, a size, a signature), documents first (CLAUDE.md section 7), and name the change in the report

## 14. Lane gate

- [x] 14.1 If `node scripts/check-lane-ownership.mjs` applies to the branch, run it and paste its output; otherwise record why it does not apply (work outside a factory lane)
- [x] 14.2 List in the report any contract, port or path this change needed that no earlier contract provides, and the open questions OQ-CF1 to OQ-CF5 with the choice the build kept
