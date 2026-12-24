## Why

The till screen is visible to the store customer, who watches each scan to check product, quantity, price and total from 1 to 2 m (user decision, 2026-12-22). The checkout screen of `pos-terminal-checkout-ui` is designed for one reader, the cashier: it shows operator state, internal reason codes (`NO_TAX_CATEGORY`, `REPLICA_TOO_OLD`), the offline state and key hints on the same surface the shopper sees. On the first real run (2026-12-22) the screen showed raw gate texts and a blank page when no sale was open. A shopper who reads "prices are older than the limit" loses trust in the till, and a shopper who cannot read the last line cannot verify it.

## What Changes

- **One screen, two readers.** The checkout page gets a **customer zone**: the last scanned line (description, quantity with unit, unit price, line total) in large type, the tax-included total, the item count, discounts as their own labelled lines, voided lines struck through (never silently removed), and a cart list that scrolls so the newest line is always in view. The cashier zone keeps the scan field, key hints, the status bar and the search, quantity and void tools.
- **New-line cue for the shopper**: the newest line is highlighted briefly and announced; the cue never relies on colour alone and respects reduced motion.
- **Shopper-safe content rule**: nothing in the customer zone shows operator name, PIN or session, permissions, approvals, costs, margins, reason codes, the offline or stale-replica state, or amounts from another sale. Anything a shopper may read comes from a neutral message catalogue (for example "One moment, we are checking this item"), while the cashier keeps the detailed text and action in the cashier zone.
- **Idle screen**: with no sale in progress and no draft, the customer zone shows the store logo and a welcome text. On sale start it gives way to the cart; when the cashier returns to the checkout after a sale closes it shows the idle screen at once (the closing result stays on the pay and receipt screens).
- **Payment and close**: the total, the remaining amount and the change on the pay screen of `pos-terminal-tender-and-receipts` use the legibility floor, and no card data is shown (the POS keeps none). The rest of the pay screen for the shopper is left open (OQ-CF4 in the design).
- **Legibility floor**: type sizes and contrast for reading at 2 m, tabular figures for amounts, touch targets of at least 48 px, es-CL and en strings.
- **Not changed**: the domain, prices, the sale state machine, the keyboard map and the sync. No second monitor and no `/customer-display` route in this change (hardware Q7 is open; kept as a documented later option).

## Capabilities

### New Capabilities

- `checkout-customer-zone`: the customer zone of the checkout screen, the last-line and total display, discounts, voids, scroll behaviour, the new-line cue, the legibility floor and the payment display requirement.
- `checkout-shopper-safe-messages`: the rule of what the shopper may see, the neutral message catalogue, the mapping from each cashier-side gate reason and error to its neutral text, and the offline and stale states that stay cashier-only.
- `till-idle-brand-screen`: the idle screen with the store logo and welcome text, its transitions at sale start and close, and the fallback when no logo is configured.

### Modified Capabilities

None. The spec folders of `pos-terminal-checkout-ui` (`checkout-scan-and-lines`, `checkout-start-gate-and-wiring`, `checkout-accessibility-and-i18n`), of `pos-terminal-navigation-menu` and of `pos-terminal-tender-and-receipts` are not archived yet, so the added behaviour is written here as its own requirements and the design names each dependency, as `pos-terminal-navigation-menu` did.

## Impact

- `../CC_SUIT_POS/apps/terminal`: the checkout page layout and the `totals-panel`, `cart-grid` and `blocked-banner` components of `features/checkout`, a new customer-zone component and a message-mapping function, the idle screen, and the `checkout.*` and new `customer.*` keys of `es-CL.json` and `en.json`.
- The store logo is uploaded in TENANT_ADMIN per store (user decision, 2026-12-22). That upload, its storage and its delivery to the terminal are a separate change, `tenantadmin-store-logo` (to be proposed). This change adds only the `BRAND_LOGO` token, null by default, so the idle screen works with no logo until that change ships.
- No endpoint, no database, no change in `packages/*`, no new dependency.
- No effect on the ADMIN, TENANT_ADMIN or Maestra units in this change.
