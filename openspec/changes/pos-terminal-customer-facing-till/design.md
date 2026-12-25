## Context

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), `apps/terminal`. The till screen is seen by the shopper (user decision 2026-12-22, `PRODUCT.md` Users). Today the checkout page of `pos-terminal-checkout-ui` (P07, not archived) mixes cashier-only content (gate banner with reason texts, key hints, the status bar slot of P03, dialogs) with the cart on one surface. On the first real run the page was blank when no sale was open and showed gate texts such as "prices are older than the limit". The sale state is one signal, `CheckoutService.currentSale` (P07 D2), and amounts come from `formatDecimal` of `@cc-suit/pos-core` (P07 D4).

Dependencies on changes not archived: `pos-terminal-checkout-ui` (page, `cart-grid`, `totals-panel`, `blocked-banner`, `checkout.*` keys, D9 announcements), `pos-terminal-navigation-menu` (the menu is part of the cashier zone), `pos-terminal-tender-and-receipts` (P10, the `checkout/pay` screen, code already built: verify its component names before apply), `pos-terminal-discounts-suspend-recall` (P08, discount lines). Where a dependency is absent at apply time, the matching scenario is skipped and the task says so.

## Goals / Non-Goals

**Goals**
- The shopper can read, from 1 to 2 m, what was just scanned, its quantity and price, and the running total.
- The shopper never sees anything that is the cashier's or the system's: operator data, permissions, approvals, reason codes, offline or stale state.
- With no sale, the screen shows the store logo instead of a blank page or a gate message.
- The cashier keeps every current tool, key and message.

**Non-Goals**
- A second monitor or a `/customer-display` route (hardware Q7 open; a later option, the customer zone is built as a standalone component so it can be mounted elsewhere).
- Advertising, promotions, loyalty or customer identification on screen.
- Changes to the domain, prices, the state machine, the keyboard map, the sync, or the payment flow.
- Hiding the customer zone from the cashier (see open question OQ-CF2).

## Decisions

### D1. Layout: two zones in one page

`checkout-page.component.ts` renders two regions: the **customer zone** (`customer-zone.component.ts`, new) and the **cashier zone** (scan field, key hints, status bar slot, menu, search, quantity editor, banner, dialogs). Landscape (width of 1024 px or more): customer zone on the left, about 60 % of the width; cashier zone on the right. Narrower: customer zone on top with the last line and the total, cashier zone below. Alternatives considered: a toggle between a cashier view and a shopper view (the cashier would forget it, and the shopper would see the wrong one); a separate route (needs a second window or monitor, so deferred).

### D2. The customer view is an allow-list, not a filter

`toCustomerView(sale, format)` (`format` is `{ amount, quantity }`, satisfied by `CheckoutStrings`) is a pure function in `features/checkout/customer/customer-view.ts` that returns a `CustomerView` built field by field: `lines[]` (description, quantity text, unit label, unit price, line total, `voided`), `discounts[]` (name, amount), `itemCount`, `total`. `CustomerZoneComponent` takes only that `CustomerView` as an input and injects nothing else. A field that is not copied into the view cannot reach the shopper, so a new field in `SaleBody` is hidden by default. Alternative considered: render `SaleBody` and hide cashier fields with CSS or `@if`, which fails open whenever a field is added.

### D3. Neutral messages by mapping

`customerMessage(key)` in `customer-messages.ts` maps the key of the cashier-side notice (`ScreenMessage.key`, for example `checkout.scan.UNKNOWN_CODE`, `checkout.scan.NOT_SOLD_HERE`, the other `checkout.scan.*` statuses, `checkout.error.*` and the 33 `checkout.saleError.*` keys) to a key in the `customer.*` catalogue. A notice the shopper can see (the scan produced no line) maps to one neutral text, "One moment, we are checking this item"; a notice that is not about an item (`checkout.error.permissionDenied`, `approvalRequired`, `noPrices`, `notSaved`) maps to `null`, shown to nobody but the cashier. Gate reasons (`StartBlockReason`) are not mapped at all: with the gate closed and an empty cart the customer zone shows the idle screen (D5), and the reason stays in the cashier banner. An unknown key maps to the neutral text. A test enumerates every `checkout.scan.*`, `checkout.error.*` and `checkout.saleError.*` key of the catalogue and fails when one is not in the map, and a second test fails when a neutral text contains a code, a permission name or the words "offline" or "replica".

### D3b. Differences found reading the code (2026-12-22, task 0.3)

- **Voided lines.** `SaleLine.status` is `ACTIVE | VOIDED` and voided lines stay in the sale body, but the cashier grid lists active lines through `activeLines()` and prints a count. The customer list needs the voided ones too; `CheckoutService.sale` (the public `SaleBody` signal) already carries all lines, so `toCustomerView` takes `sale().lines` and the service is not changed. The discount amount uses `Decimal` from `@cc-suit/pos-domain`, as `tender-page` does.
- **Discounts.** A discount is the `manualDiscount` of a line (`PERCENT_OFF` or `AMOUNT_OFF`, with `reasonCode` and `approvalId`), not a separate line. The customer view derives one discount row per discounted line: label `customer.discount` plus the percent when the type is `PERCENT_OFF`, amount = base price times quantity minus the line amount (the rule of `discountOf` in `document-draft.ts`). `reasonCode` and `approvalId` never enter the view.
- **Messages.** Notices are `ScreenMessage` keys, not a union of codes (see D3).
- **Page.** The page is one `main.max-w-5xl` column that also prints the operator name in its header; the name moves to the cashier zone and the page is split in two regions (D1).

### D4. No access to system state

`CustomerZoneComponent` and `IdleScreenComponent` do not inject `OperatorContext`, `ReplicaStatusService`, `TillContext` or the status bar slot. A test reads the injector tokens of both components and fails when any of these is resolvable from their constructors or `inject()` calls (checked by a source scan of the two files for those identifiers). The offline and stale-replica indicators therefore stay in the status bar slot of the cashier zone, where the cashier already reads them.

### D5. Idle screen and transitions

`IdleScreenComponent` is shown in the customer zone when `currentSale()` is null and no draft is being recovered. It shows the logo from the `BRAND_LOGO` token (`{ url: string | null; alt: string }`, default `url: null`) and the welcome text `customer.idle.welcome`. With `url` null or an image load error it shows the welcome text alone; it never shows a broken image or an error. At a sale start the first line replaces it at once. The closing result is already shown by the pay and receipt screens of P10, so the checkout page needs no hold: when the cashier returns to it after a sale closes, it shows idle at once (the hold of `CUSTOMER_RESULT_HOLD_MS` of the first draft is dropped, 2026-12-22). The idle screen does not lock or disable anything: the scan field of the cashier zone stays active.

### D6. Legibility floor

Initial values, labelled placeholders to be checked on the real screen and distance at the first run with a shopper in view (they are Tailwind tokens, not new colours): total at 4 rem or more, last-line description and its line total at 2 rem or more, list rows at 1.25 rem or more, amounts with `tabular-nums`, contrast of 7:1 or more in the customer zone in the light theme (the terminal has no dark theme yet; `pos-terminal-visual-redesign` adds it and its check), touch targets of 48 px or more. No text depends on colour alone: voided lines have a strike-through and the word "Voided", the newest line has an outline and a "New" marker for assistive technology.

### D7. Payment screens

The pay screen belongs to P10 (`checkout/pay`) and is already on `qa`. It is a separate page of the cashier (method buttons, an amount field, a signing-service banner with its reason), so it has no customer zone. This change touches it only for legibility: the total, the remaining amount and the change at the sizes of D6, and a test that no card data is shown. Everything else the shopper can see there is OQ-CF4.

### D8. Dialogs and announcements

Modal dialogs of P07 and P08 (search, void confirmation, quantity editor, draft recovery, discount, suspend, recall and its two confirmations) are `absolute inset-0` inside the cashier zone (a `relative` region, with the existing `uiTrapFocus` directive unchanged); a static test fails when a dialog of `features/checkout` uses `fixed`. The supervisor approval dialog (`operator-login`, which holds the PIN prompt) is mounted by `createApprovalRequester` outside the page: when the checkout cashier zone exists it is attached inside that zone and uses `absolute`, otherwise (till, returns) it stays a `fixed` overlay on the body. So the customer zone stays readable behind an approval and never shows an approval dialog. The live regions of P07 D9 stay on the cashier zone; the customer zone has `aria-live="off"` and is not announced a second time. The grid semantics of the cashier cart are unchanged; the customer list is `role="list"`.

### D8b. Shell status bar and menu stay out of the shopper's sight (review of 2026-12-24)

`app.ts` renders the status bar (replica age, offline, pending counts) and the navigation menu above every route. On `/checkout` they would sit above the customer zone and the shopper would read "offline", "no prices" and pending counts, against the requirement that those stay cashier-only. Decision (user, 2026-12-24): on `/checkout` the shell does not render them and the checkout page renders `app-status-bar` and `app-nav-menu` inside the cashier zone; on `/checkout/pay` (D7: no cashier zone, the page is shopper-visible) the shell renders neither (the menu was already hidden there as a focus route). Every other route keeps the shell as it is. `app.ts` is outside the checkout feature: the change is the smallest one, a route check by URL. Tests: the customer zone subtree and everything outside the cashier zone contain no status or menu text on `/checkout` and `/checkout/pay`.

### D9. Strings

New `customer.*` keys in `es-CL.json` and `en.json` (neutral messages, idle welcome, "New", "Voided", "Total", "Items", "Change"). The `check:i18n` rule of P07 D9 covers them. The shopper-facing text is es-CL by default.

## Risks / Trade-offs

- [The cashier zone loses width on a small till screen] → stacked layout under 1024 px, and the cashier zone keeps only scan field, banner and tools; checked at 1366 x 768 and 1024 x 768 in the E2E run.
- [A future field leaks through a new component] → D2 allow-list and the D4 source-scan test; a review rule in `apply` notes for any component placed inside the customer zone.
- [The neutral text hides a real problem from the shopper, who then waits] → the cashier banner and the status bar keep the detail and the action; the shopper text says the item is being checked, not that nothing is wrong.
- [Glare, distance and sun on the till make the sizes of D6 wrong] → they are placeholders, measured at the first real run; the values live in one Tailwind layer so they change in one place.
- [Another customer in the queue reads the previous sale] → the view is rebuilt from `currentSale`; the checkout shows idle when it opens after a close, and the draft recovery dialog (previous lines) is cashier-only and hidden behind idle.

## Migration Plan

No data or API migration. Ship with the terminal build. Rollback is the previous build; no stored state changes.

## Open Questions

- **OQ-CF1. Logo source. Resolved 2026-12-22 (user).** The logo is **uploaded in TENANT_ADMIN and belongs to each store** (an image the tenant administrator uploads per store, kept in managed storage and served to the terminal). That is a feature of its own across TENANT_ADMIN (storage, upload API, store screen), infrastructure and the terminal read, so it is NOT built here: it goes in a separate change (`tenantadmin-store-logo`, to be proposed). This change builds only the consumer: the `BRAND_LOGO` token with `url: null` by default, and the idle screen of D5, which works with no logo. When the logo change is built, it provides `BRAND_LOGO` for the enrolled store; this change needs no edit for that. The store-level choice means the token value is per store, not per tenant and not a build asset.
- **OQ-CF2. Cashier toggle to hide the customer zone** (for example during a supervisor approval). Not built; D8 keeps dialogs inside the cashier zone instead.
- **OQ-CF3. Welcome text per tenant.** Default: one fixed string per language.
- **OQ-CF5. Dark theme.** The terminal has only the light theme (`styles.css`), so the 7:1 contrast is tested there and the run of group 12 takes light screenshots only; the dark theme and its 7:1 check arrive with the change `pos-terminal-visual-redesign`.
- **OQ-CF4. The pay screen for the shopper.** The pay screen shows cashier-only content to the shopper (the signing-service banner with its reason, the method buttons, the document step). A shopper-safe pay screen (a customer zone there too, with neutral texts for the signing banner) is a change of its own, to be proposed after the first real run.
