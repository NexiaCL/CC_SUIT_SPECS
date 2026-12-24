## Why

The terminal has routes for the sale, the till and more, but nothing links them. On the first real run (2026-12-22) an operator signed in, landed on `/checkout`, read "No hay caja abierta. Abra la caja." and had no way to reach `/till`: the shell is `<app-status-bar />` and a `router-outlet`, and the banner is plain text. Typing the address reloads the page, and the in-memory store (enrolment, operator session, replica) is lost. A cashier cannot open the till, so no sale can start.

## What Changes

- A navigation menu in the shell, shown only while an operator is signed in. Its entries come from a multi token (`NAV_ITEM`, the same pattern as `STATUS_SLOT`), so each lane adds its own entry without editing the shell again.
- Two entries now: **Venta** (`/checkout`) and **Caja** (`/till`). The routes of returns, reports, sync status and the supervisor are empty skeletons; each registers its entry when it is built.
- An entry may name a permission; it is shown only when the signed-in operator holds it (`evaluatePermission` over the stored policy table).
- The menu is hidden on the screens that need the whole attention: enrolment, operator login and payment (`/checkout/pay`).
- The start-gate banner of the sale screen: when the reason is `NO_TILL` and the operator may open a till, "Abra la caja" becomes a link to `/till`.
- Spanish and English texts; the menu is a labelled `nav`, with native links, `aria-current` and a visible focus.

## Capabilities

### New Capabilities

- `terminal-navigation-menu`: the menu in the shell, its entry registration, the permission and route visibility rules, accessibility and the link of the no-till banner.

### Modified Capabilities

None. The banner of `pos-terminal-checkout-ui` (spec `checkout-start-gate-and-wiring`) is not archived yet, so the added behaviour is written here as its own requirement and the design names the dependency.

## Impact

- `CC_SUIT_POS/apps/terminal`: `src/app/app.ts` (template), a new `core/nav-menu` component and token, the banner of `features/checkout`, the i18n catalogues, the providers of `checkout` and `till` (one entry each).
- No endpoint, no database, no change in `packages/*`, no new dependency.
- No effect on the ADMIN, TENANT_ADMIN or Maestra units.
