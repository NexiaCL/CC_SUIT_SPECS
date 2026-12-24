## Context

The terminal shell (`apps/terminal/src/app/app.ts`) is `<app-status-bar />` and `<main><router-outlet /></main>`. `app.routes.ts` holds the routes of every feature, but only `enrolment`, `operator-login`, `checkout`, `checkout/pay`, `till` and `receipt` have screens; `returns`, `sync-status`, `reports` and `supervisor` are `Routes = []` skeletons. No template in the app uses `routerLink`.

The first real run showed the gap: after the operator login the app opens `/checkout`; with no till open the start gate says "No hay caja abierta. Abra la caja." (`checkout.blocked.NO_TILL.action`, plain text), and `/till` can only be reached by typing the address, which reloads the page and drops the in-memory store (`LOCAL_STORE` is `createInMemoryStore()` in the web build).

Existing patterns this change follows: the status bar renders components registered with the multi token `STATUS_SLOT`; `OperatorContext` (`operator()`, `policy()`) and `TillContext` are read with `inject(..., { optional: true })` and a fail-closed default; `evaluatePermission(policy, roles, request)` of `pos-core` decides permissions; the sale screen has its own key map (`checkout.keymap.ts`) with F4, F6 and F7 reserved and F1, F5, F11, F12 left to the browser.

Process note: CLAUDE.md section 5 asks Opus at high effort for a proposal. This one was written on Sonnet because the user did not choose a model when asked; review it with that in mind.

## Goals / Non-Goals

**Goals:**
- Any signed-in operator can reach the screens that exist, with the keyboard or the pointer, without a reload.
- A lane adds its own entry without editing the shell.
- The no-till banner leads to the till.

**Non-Goals:**
- Entries for returns, reports, sync status and the supervisor: their routes are empty. Each lane registers its entry when its screen exists.
- Persistence of the session across reloads (the web build keeps everything in memory; the native store is a separate subject).
- A responsive drawer, icons or a visual redesign. A plain top bar with text links; the visual pass is a later change.
- Navigation keyboard shortcuts (OQ-NM2).
- A "lock session" button; `Ctrl+L` already does it.

## Decisions

### D1. `NAV_ITEM`, a multi token like `STATUS_SLOT`
`core/nav-item.ts` defines `NavItem { id: string; labelKey: string; path: string; permission?: Permission }` and `NAV_ITEM = new InjectionToken<NavItem[]>('NAV_ITEM')`. Each feature provides its entry in its own `<name>.providers.ts` (`{ provide: NAV_ITEM, multi: true, useValue: {...} }`); `core/providers.ts` already merges them. Alternative: a static list in the shell. Rejected: the shell would name every lane, and `app.routes.ts` and the shell are meant to be wired once.

### D2. `NavMenu` component in `core/`, placed in `app.ts`
`core/nav-menu.component.ts` (`app-nav-menu`, `OnPush`, native `<nav [attr.aria-label]>` with `<a routerLink routerLinkActive>` links). The template of `App` becomes `<app-status-bar /> <app-nav-menu /> <main>…</main>`. This change owns that one edit of `app.ts`. Entry order is registration order, which `core/providers.ts` makes the order of the features (`checkout` before `till`).

### D3. Visibility: operator, route and permission
- Operator: `inject(OperatorContext, { optional: true })`, default `NO_OPERATOR_CONTEXT`; the menu renders only when `operator()()` is not null.
- Route: a signal from `Router.events` (`NavigationEnd`) with the current URL; no menu when the path starts with `/enrolment`, `/operator-login` or `/checkout/pay`. The list is one constant (`FOCUS_ROUTES`).
- Permission: for an entry with `permission`, `evaluatePermission(policy()(), operator.roles, { permission })` must allow it. The exact request shape is the one P01 documents (`PermissionRequest`); the build reads it from `packages/pos-core/src/permissions/evaluate.ts`. The view is a `computed` over the three signals, so a changed policy or operator updates it.
The entry "Caja" names `till.open`; "Venta" names none. Alternative: show every entry disabled with a reason. Rejected for now: three of the four future entries would clutter a cashier's screen.

### D4. The banner link
`BlockedBanner` (`features/checkout`) renders the action text of the reason. A constant `ACTION_LINKS: Partial<Record<StartBlockReason, string>> = { NO_TILL: '/till' }` makes that text a `routerLink` when the reason has a path and the operator holds `till.open` (same evaluation as D3, through the shared helper `allows(policy, operator, permission)` in `core/nav-item.ts`, which `visibleNavItems` uses too). `NO_REPLICA`, `NO_OPERATOR` and the others keep plain text. `pos-terminal-checkout-ui` is not archived, so its spec is not modified here; this change adds the requirement and the build records the cross-reference in that change's design.

### D5. Tests reach the real wiring
The `CHECKOUT_READY` defect of 2026-12-22 (design D6 item 6 of `pos-terminal-checkout-ui`) passed every page spec because they replaced the token with a fake. This change therefore adds a spec that builds the real `providers` of the shell and the two features with `provideRouter(routes)`, signs an operator in through a test `OperatorContext`, and drives the menu with a real `RouterTestingHarness`: entries, permission, focus routes, `aria-current`, no reload (the same `Router` instance and the same store object before and after), and the banner link.

### D6. i18n and accessibility
Keys `nav.label`, `nav.sale` and `nav.till` in `es-CL` and `en` (top-level namespace `nav`, between `fleet` and `operator` so the catalogue stays sorted). The banner link needs no new key: the existing `checkout.blocked.NO_TILL.action` ("Abra la caja." / "Open the till.") is the link text. The menu and the banner read through `CheckoutStrings` (the app has no translation runtime yet); the existing `check:i18n`-style test of the terminal covers parity. The links are native; focus visibility uses the existing shared styles; focus moves to the main heading of the new screen when a link of the menu had focus (`NavMenu`, `afterNextRender`; the browser keeps focus on the old link after a router navigation); no key binding is added (the sale map and the reserved keys are untouched).

## Risks / Trade-offs

- [A signed-in operator with a draft leaves the sale screen] → The draft is stored and the sale screen recovers drafts on load (`recoverDrafts`); a spec scenario proves the lines survive. Payment is protected because the menu is hidden there (D3).
- [A new route is not registered and has no entry] → Expected: the entry arrives with the lane that builds the screen; the spec says the shell never lists features.
- [Hiding "Caja" for an operator without `till.open` strands a cashier without a till] → The banner link is hidden for them too, and the text stays; a supervisor with the permission opens the till. Recorded in OQ-NM1.
- [The edit of `app.ts` collides with another lane] → It is one template line; the build rebases on `qa` first.
- [The web build loses the session on reload] → Unchanged and out of scope; it will still ask to enrol again until the native store is used.

## Migration Plan

No data, no endpoint, no flag. Merge to `qa`; the terminal is not deployed by a pipeline. Rollback: revert the commit; the routes keep working by address.

## Open Questions

- **OQ-NM1** Show an entry the operator may not use as disabled with its reason, or hide it? Default here: hide.
- **OQ-NM2** Navigation shortcuts (for example `Alt+1`, `Alt+2`)? Default here: none, to keep clear of the sale map, the reserved F4, F6, F7 and the browser keys.
- **OQ-NM3** Top bar or side rail? Default here: a top bar under the status bar, no icons.
- **OQ-NM4** Should "Venta" go to `/checkout` or to the last sale screen the operator left (draft recovery already handles the draft)? Default here: `/checkout`.
