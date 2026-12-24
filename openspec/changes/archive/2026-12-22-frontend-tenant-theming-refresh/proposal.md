## Why

`03-frontEnd`'s visual identity is currently a static, hardcoded Tailwind config baked
into `index.html` (`brand-blue: #1b4ddb`, `brand-cyan: #4bd6fd`) — the same for every
tenant. A per-tenant branding screen already exists in the portal
(`private/configuracion/branding`, backed by `GET`/`PUT /config/theming`) and the
database already has a place to store it (`ccsuite_tenants.tenant_config`:
`logo_url`, `color_primary`, `color_secondary`, `color_accent`). But two things make this
non-functional today, confirmed by reading the actual source, not assumed:

1. **The theming API calls are broken.** `ConfigService.getTheming()` calls
   `GET /config/theming` with no query string, but the handler requires
   `?tenant=<id>` and returns `400` without it
   (`services-api-maestra/src/api/config/theming/get.ts:16-20`). Symmetrically,
   `ConfigService.saveTheming()` `PUT`s `{ logoUrl, colorPrimary, colorSecondary,
   colorAccent }` with no `tenantId`, but the handler requires it in the body and
   `400`s without it (`put.ts:18-21`). The Branding screen has never successfully
   loaded or saved anything.
2. **Even if it did save, nothing consumes it.** No code anywhere in `03-frontEnd`
   applies `colorPrimary`/`colorSecondary`/`colorAccent`/`logoUrl` to the running app —
   the Tailwind color palette is a static JS object in `index.html`, unrelated to
   whatever a tenant saves.

Separately, the app's current visual language (flat, plain Tailwind defaults, no
elevation/depth system) reads as a bare-bones internal tool. This proposal both fixes
the broken tenant-theming pipeline end-to-end and establishes a modern default visual
language (glassmorphism-inspired surfaces, refined typography scale, gradient accents)
that a tenant without custom branding gets automatically — using the reference
(`https://ui-ux-pro-max-skill.nextlevelbuilder.io/demo/dex-swap`, screenshotted for this
proposal) for its *pattern language* (translucent blurred cards, rounded-2xl surfaces,
bold gradient-accented headings, pill badges), adapted for a data-dense internal ERP
context rather than cloned as a literal dark DeFi-trading palette.

Note: the `/ui-ux-pro-max` skill named in the request is not available in this session
(not found among installed skills) — this proposal instead applies the same design
intent directly, informed by the referenced demo page.

## What Changes

- **Fix the broken theming API contract**: `AuthService` gains `getCurrentTenantId()`
  (decodes the `tenantId` claim already present in the JWT, mirroring the existing
  `getCurrentRole()`/`getCurrentUserId()` pattern). `ConfigService.getTheming()`/
  `saveTheming()` are updated to send it (`?tenant=` query param / `tenantId` body
  field respectively), making the existing Branding screen actually work for the first
  time.
- **New `ThemeService`**: on `LayoutComponent` bootstrap, fetches the current tenant's
  theming and applies `colorPrimary`/`colorSecondary`/`colorAccent` as CSS custom
  properties on `:root`. A tenant with no saved values gets the new default palette
  (returned by the backend's own `DEFAULT_THEMING`, updated to match this app's actual
  brand identity — see `design.md`).
- **`index.html`'s Tailwind config** is updated so `brand-blue`/`brand-cyan`/new
  `brand-accent` resolve through `var(--color-primary, <fallback>)` etc., so first paint
  (before `ThemeService` runs) already shows the correct default, and a tenant override
  applies without a rebuild.
- **Glassmorphism-inspired visual refresh** applied to: `LoginPage`,
  `ForgotPasswordPage`, `ResetPasswordPage`, and the private `LayoutComponent` shell
  (sidebar/navbar) — translucent/blurred surfaces, soft shadows, rounded-2xl corners,
  gradient-accented headings. A shared `.glass-surface`-style utility convention is
  established for other module screens to adopt incrementally afterward (not a full
  app-wide pixel pass in this change — see Non-Goals in `design.md`).
- **Typography**: no new font families — the already-loaded Manrope/Inter/Hanken
  Grotesk trio is kept (already a modern, contemporary choice); this change instead
  establishes a clearer heading/body scale and weight hierarchy.
- **BREAKING**: none — purely additive/visual; existing routes, APIs (beyond the two
  theming-endpoint request-shape fixes, which have never successfully round-tripped),
  and component logic are unaffected.

## Capabilities

### New Capabilities
- `tenant-theming-pipeline`: the end-to-end flow from a tenant's saved
  `colorPrimary`/`colorSecondary`/`colorAccent`/`logoUrl` to the running app's actual
  rendered colors, including the default-palette fallback for tenants with no override.
- `glassmorphism-visual-refresh`: the default visual language (surfaces, typography
  scale, gradient accents) applied to the auth screens and private layout shell.

### Modified Capabilities
(none — no existing spec covers theming or the visual language; `private-nav-menu`'s
spec, if synced, describes the sidebar's structure/links, not its visual styling)

## Impact

- **Affected repos**: `03-frontEnd` (frontend consumption + visual refresh) and
  `16-CC_SUITE_SERVICES/services-api-maestra` (the two theming endpoint request-shape
  fixes are frontend-only — no backend code change is needed there, confirmed by
  reading `get.ts`/`put.ts`: both already correctly require and use `tenant`/`tenantId`,
  the frontend was simply never sending it).
- **No backend code changes**: the backend's request contract is correct as-is per the
  above; only `DEFAULT_THEMING`'s literal hex values in `get.ts` change (design.md
  decision), which is a one-line constant update, not new logic.
- **No database changes**: `tenant_config`'s schema already supports everything this
  change needs.
- **Out of scope**: rewriting every private-module screen's visuals (Operaciones,
  Inventario, Mermas, Órdenes de Compra list/detail pages) — this change establishes the
  design system foundation and applies it to the highest-visibility surfaces (auth +
  shell), matching how `frontend-angular21-consolidation` staged large visual/structural
  work module-by-module rather than all at once.
