## Context

`03-frontEnd` loads Tailwind via the CDN "Play" script (`src/index.html`), with an
inline `tailwind.config` JS object defining `brand-blue`/`brand-cyan` as literal hex and
`heading`/`sans`/`body` font families (Manrope/Inter/Hanken Grotesk, already loaded via
Google Fonts). This is static per build, identical for every tenant.

`ConfigService` (`core/services/config.service.ts`) already calls
`GET/PUT ${environment.apiUrl}/config/theming`, backed by `BrandingPage`
(`private/configuracion/branding`). Reading the actual backend handlers
(`16-CC_SUITE_SERVICES/services-api-maestra/src/api/config/theming/{get,put}.ts`)
confirms both require a tenant identifier the frontend never sends:
- `get.ts:16` — `_event.queryStringParameters?.tenant`, `400` if absent.
- `put.ts:16,18` — `body.tenantId`, `400` if absent.

`ConfigService.getTheming()`/`saveTheming()` send neither. This is a confirmed,
reproducible bug (not a hypothesis) — the Branding screen has never successfully
round-tripped. `get.ts`'s own `DEFAULT_THEMING` fallback (`colorPrimary: '#1a73e8'`,
`colorSecondary: '#5f6368'`, `colorAccent: '#fbbc04'`) is a generic Material-ish trio,
unrelated to this app's actual `brand-blue`/`brand-cyan` identity — and moot today since
nothing consumes the response anyway.

One ambiguity was investigated and resolved during design, not left as a guess: does
`get.ts`/`put.ts`'s hardcoded `dbName: 'ccsuite_maestra'` mean theming still reads/writes
the old, pre-`tenant-users-centralization` schema? Reading
`layers/database/.../models/tenantConfig.model.ts` directly answers this: the Sequelize
model declares `schema: 'ccsuite_tenants'` in its `define()` call, which MySQL/Sequelize
uses to schema-qualify every query (`` `ccsuite_tenants`.`tenant_config` ``) regardless
of which database the raw connection's `dbName` opened against — confirming
`tenant-users-centralization` task 5.11's "no code change needed, transparent per D1"
assessment was correct. **No backend code change is needed for this proposal.**

The JWT already carries `tenantId` (`auth-api/src/lib/jwt.ts#issueTokenPair`'s claims,
per `auth-tenant-alias-login`), and `AuthService` already decodes other claims
(`getCurrentRole()`, `getCurrentUserId()`, etc.) via `decodeJwtPayload()` — the same
pattern extends cleanly to a tenant id getter.

## Goals / Non-Goals

**Goals:**
- Make the existing Branding screen actually work (fix the two request-shape bugs).
- Apply a tenant's saved theming to the actual running app, with a sensible default for
  tenants that haven't configured one.
- Establish a glassmorphism-inspired default visual language (translucent surfaces,
  soft depth, gradient accents, refined type scale) informed by the referenced demo's
  pattern language, adapted for an internal ERP context.
- Keep the existing font families — already a modern, deliberate choice — and instead
  improve their applied hierarchy/scale.

**Non-Goals:**
- No backend code changes (confirmed unnecessary above).
- No full app-wide visual rewrite of every private-module screen (Operaciones,
  Inventario, Mermas, Órdenes de Compra) — this change covers the auth screens and the
  private layout shell as the highest-visibility surfaces and the pattern reference for
  future incremental adoption.
- No literal clone of the reference demo's dark DeFi-trading palette — an internal,
  data-dense operations tool needs a light-first, high-contrast surface for tables and
  forms; the demo informs *pattern* (blur/translucency/radius/gradient/type treatment),
  not *palette* (a permanent dark theme would hurt readability for this app's actual
  content: tables, forms, long lists).
- No dark-mode toggle — out of scope; the "modern default" is light-first with
  glass-surface accents, matching the app's current light theme direction.
- No `logoUrl` rendering work beyond what's needed to prove the pipeline (an `<img>` in
  the sidebar/login header bound to the fetched theming — logo *upload* already works
  server-side per `BrandingPage.onLogoSelected()`, unaffected by this change).

## Decisions

**D1 — `AuthService.getCurrentTenantId()`, decoding the JWT's `tenantId` claim.**
Mirrors the exact existing pattern (`getCurrentUserId()`, `getCurrentRole()` via
`getPayload()`/`decodeJwtPayload()`). No new dependency, no new storage — the tenant id
is already in the token issued at login.

**D2 — Fix `ConfigService` to send the tenant id, sourced from `AuthService`, not from a
new parameter threaded through every caller.** `getTheming()` becomes
`getTheming(tenantId: string)`; `saveTheming(tenantId: string, input: ThemingConfig)`.
`BrandingPage` and the new `ThemeService` (D3) both already have `AuthService` available
via DI, so they supply it at the call site — keeping `ConfigService` a thin HTTP wrapper
matching its existing style (no service reaching into `AuthService` on its own, per this
app's established layering).

**D3 — New `ThemeService` (`core/services/theme.service.ts`), invoked once from
`LayoutComponent`'s constructor (not an app-wide `APP_INITIALIZER`).** Theming is only
meaningful post-authentication (pre-login, there is no tenant *record* to theme against
— only a typed alias string, and no public, unauthenticated theming-lookup-by-alias
endpoint exists). `LayoutComponent` is the single mount point for every private route
(`app.routes.ts`), so this is the natural, minimal place to trigger it — matches this
component's existing role as "the private shell," not a new architectural layer.
`ThemeService.applyTheme()`:
1. Calls `configService.getTheming(authService.getCurrentTenantId()!)`.
2. On success, sets `--color-primary`/`--color-secondary`/`--color-accent` on
   `document.documentElement.style` from the response.
3. On error (network failure, tenant genuinely has no row yet), does nothing further —
   the CSS custom properties' own hardcoded fallback values (D4) already render the
   default palette, so failure is silently safe, not a broken UI.
Alternative considered: apply theming via an `APP_INITIALIZER`/route resolver blocking
navigation until the fetch completes — rejected: makes every private-route transition
depend on a network call succeeding for a purely cosmetic concern; a fire-and-forget
`ngOnInit`-time call that updates CSS vars whenever it resolves (typically before first
paint completes, imperceptibly) is simpler and has no failure mode that blocks the app.

**D4 — Tailwind config in `index.html` reads CSS custom properties with hardcoded
fallbacks, not the reverse.** `tailwind.config.theme.extend.colors` becomes:
```js
'brand-primary': 'var(--color-primary, #1b4ddb)',
'brand-secondary': 'var(--color-secondary, #4bd6fd)',
'brand-accent': 'var(--color-accent, #7c6cf6)',
```
(`brand-blue`/`brand-cyan` are kept as deprecated aliases pointing at the same vars, so
no existing `bg-brand-blue` usage across the app breaks — a mechanical rename across
every screen is out of scope for this change.) This means: before `ThemeService` ever
runs, the browser already renders the correct default (the `var(..., fallback)` syntax
resolves immediately); after it runs for a tenant with an override, every Tailwind class
using these tokens updates live with zero JS-driven class swapping.

**D5 — New default palette, chosen to match this app's existing identity, not the
reference demo's crypto-exchange colors verbatim.** `colorPrimary = #1b4ddb` (existing
`brand-blue`, unchanged), `colorSecondary = #4bd6fd` (existing `brand-cyan`, unchanged) —
already a blue→teal pair in the same family as the reference demo's gradient headline
treatment, so the "modern" gradient-accent pattern (D6) reuses the *existing* brand
colors rather than inventing new ones. `colorAccent = #7c6cf6` (a violet, new) for
CTA/highlight elements that need to stand apart from primary/secondary — chosen to
harmonize as an analogous hue next to blue/teal, echoing the demo's indigo-to-blue CTA
button gradient. `get.ts`'s `DEFAULT_THEMING` is updated to these same three values, so
the backend's own "no config yet" response matches the frontend's CSS fallback exactly —
one source of truth for "the default," not two independently-chosen palettes that could
drift.

**D6 — Glassmorphism implementation: Tailwind utility composition, not a new CSS file or
component library.** Cross-checked against the `ui-ux-pro-max` skill's `style`/`color`
domain data (now confirmed present in `03-frontEnd/.claude/skills/`, contrary to this
proposal's original note that it wasn't available — see D7): its Glassmorphism entry
specifies `backdrop-filter: blur(10-20px)`, translucent surfaces at
`rgba(255,255,255,0.15-0.3)`, and explicitly requires a "vibrant background" for the
translucency to actually read — a plain flat `bg-gray-50` page background behind a
15-30%-opacity white card would look washed out, not glassy, since there's no color/
tonal variation for the blur to visibly soften. Adapting this for a light, data-dense
context (not the skill's dark-mode-biased default output for this query, rejected per
Non-Goals): page backgrounds for the 4 touched screens change from flat `bg-gray-50` to
a soft, low-saturation gradient wash (`bg-gradient-to-br from-blue-50 via-white to-
cyan-50`) using the app's own brand hues at very low intensity — enough tonal variation
for blur to be visible, not enough to compete with content. Card surfaces use
`bg-white/70 backdrop-blur-xl border border-white/40 shadow-lg
shadow-brand-primary/5 rounded-2xl` — opacity kept higher than the skill's literal
15-30% (which targets vibrant/dark backdrops) since a light gradient wash needs more
card contrast to stay legible; blur and border still supply the "glass" cue. Applied
directly as utility classes on the login/forgot-password/reset-password cards and the
sidebar/navbar, matching this codebase's established "Tailwind utilities only, no
per-component stylesheets, no external UI library" convention (confirmed in
`.claude/doc/auth-screens-migration/frontend.md` and every existing `.page.html`).
Headings on these screens gain a gradient-text treatment for one emphasized word
(`bg-gradient-to-r from-brand-primary to-brand-secondary bg-clip-text
text-transparent`), directly mirroring the reference demo's "Swap Tokens
**Instantly**" pattern, applied to e.g. "Iniciar sesión" → plain + one word, or the
private shell's page-title convention if one exists. Alternative considered: introduce
a component library (e.g. a `GlassCardComponent`) — rejected as premature abstraction
for 4 screens; matches this codebase's repeatedly-stated preference (see
`reset-password-frontend-flow`'s design notes) for reusing existing utility-class
conventions over introducing new component abstractions for a small, finite set of
usages.

**D7 — `ui-ux-pro-max` skill is present in `03-frontEnd`, not absent as this proposal
originally stated.** Correction found during `/opsx:apply`: the skill exists at
`03-frontEnd/.claude/skills/ui-ux-pro-max/` (untracked in git), just outside this
session's own skill list (scoped to the `CC_SUIT_SPECS` planning repo, not the target
code repo). Its `--design-system`/`--domain` search was run directly (Python 3, no
network) to validate this design's choices before implementing: `color` domain results
for "SaaS"/"Analytics Dashboard" product types are light-mode blue palettes in the same
family as this app's existing `brand-blue`/`brand-cyan` (confirming D5's decision to
keep them rather than invent a new palette); `typography` domain results (Poppins/Open
Sans, Plus Jakarta Sans) are geometric-sans SaaS pairings in the same genre as the
already-loaded Manrope — confirming the existing font choice doesn't need to change,
not contradicting it. The one output that needed adaptation (D6's background/opacity
values) is documented above, not silently followed verbatim.

## Risks / Trade-offs

- **[`brand-blue`/`brand-cyan` kept as aliases could read as redundant with new
  `brand-primary`/`brand-secondary`]** → **Mitigation**: comment in `index.html`
  explicitly marks them deprecated-but-kept, so a future cleanup change can do the
  mechanical rename across every `.html` file as its own focused change, not bundled
  into this visual-refresh change's scope.
- **[Glass surfaces (`backdrop-blur`) have real rendering cost on low-end devices]** →
  **Mitigation**: applied only to 4 screens with a handful of surfaces each (login,
  forgot-password, reset-password cards; sidebar/navbar), not list/table-heavy screens
  where many blurred surfaces stacked could compound — those are explicitly out of
  scope (Non-Goals).
- **[`ThemeService` firing from every `LayoutComponent` instantiation could re-fetch
  theming on every private-route navigation if `LayoutComponent` re-mounts]** →
  **Mitigation**: `LayoutComponent` is the top-level shell wrapping all `/private`
  children (`app.routes.ts`), mounted once per session (Angular Router keeps it alive
  across child-route navigation, only child `router-outlet` content changes) — verified
  against the existing route tree, not assumed.
- **[Tenants who already saved theming before this fix (impossible today, since save
  always 400'd) could have stale/partial data]** → **Mitigation**: not applicable — the
  save path has never once succeeded, confirmed by the bug itself; no real data exists
  to migrate or reconcile.

## Migration Plan

Purely additive: new service, new CSS custom properties with safe fallbacks, existing
`brand-blue`/`brand-cyan` usages keep working unchanged via the alias mapping (D4). No
data migration. Rollback is reverting the frontend commit(s) — no backend or database
state to unwind (design confirmed no backend changes are needed).
