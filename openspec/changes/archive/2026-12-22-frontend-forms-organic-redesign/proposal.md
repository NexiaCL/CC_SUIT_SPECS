## Why

Every form in `03-frontEnd` — 11 page-level forms plus roughly 10 modal-based CRUD
forms that are the actual create/edit entry points for Áreas, Usuarios, Products,
Tenant-Users, Inventario, and several sub-entities (contactos, expertos) — still uses the
original, minimal styling from the initial Angular 21 port: plain `border
border-gray-300` inputs with small padding, `rounded-lg border border-gray-200 bg-white`
containers, and (for modals specifically) 100% single-column `space-y-3` field stacking
regardless of how many fields exist or how naturally they'd pair up. None of them picked
up the glass-surface treatment introduced in `frontend-tenant-theming-refresh` (confirmed
by survey: only the 3 public auth screens have it). A full audit (documented in
`design.md`) found 21 form surfaces total across every module — this proposal addresses
all of them, per the explicit request, not a partial subset.

The reference
(`https://materialm-react-tailwind-main.netlify.app/forms/form-examples`, screenshotted
for this proposal) demonstrates the target quality bar: generously-padded rounded
inputs with clear labels, related fields paired in a 2-column grid instead of stacked
one-per-row, and long forms broken into visually distinct labeled sub-sections (bordered
sub-cards) instead of one undifferentiated field list.

## What Changes

- Establish a shared, reusable **form styling convention** (Tailwind utility classes,
  not a new component — see `design.md` for why) covering: input/select/textarea style
  (larger padding, `rounded-lg` corners, softer border color, focus ring), label style,
  a 2-column responsive grid convention for naturally-paired short fields (e.g. Nombre +
  Apellido, City + ZIP), and a bordered "sub-section" wrapper for grouping related fields
  within a longer form (e.g. a provider's repeatable contact block).
- Apply the glass-surface page container (already established for auth screens) to
  every form page and every form modal, so the whole app — not just the login flow —
  shares one visual language.
- Redistribute field layout on every form surveyed in `design.md`'s audit from
  single-column stacking to the new grid convention wherever fields naturally pair
  (2-3 short fields per row on desktop), while keeping genuinely long fields
  (textareas, descriptions) full-width.
- Apply the sub-section grouping to the two forms with the most internal structure
  (`nuevo-proveedor`/`editar-proveedor`'s repeatable contacts block, `nueva-solicitud`'s
  conditional fields) as the reference implementation other forms can follow later if
  they grow similarly complex.
- **Not a component library**: no new Angular form component is introduced. Every
  change is Tailwind utility classes on existing templates, matching this codebase's
  established, repeatedly-confirmed convention (see `reset-password-frontend-flow` and
  `frontend-tenant-theming-refresh` design notes).
- **BREAKING**: none — purely visual/layout; no field is added, removed, or renamed, no
  validation logic changes, no API contract changes.

## Capabilities

### New Capabilities
- `organic-form-layout`: the shared input/label/grid/sub-section styling convention and
  its application across every page-level and modal form in the app.

### Modified Capabilities
(none — no existing spec covers form styling; `glassmorphism-visual-refresh`, if synced,
covers the auth screens and private shell specifically, not forms broadly)

## Impact

- **Affected repo**: `03-frontEnd` only. No backend changes — this is styling/layout
  only, no field additions or contract changes.
- **Affected files**: 11 page-level form templates + ~10 modal form templates, enumerated
  by module in `design.md`'s audit table. No `.ts` component logic changes expected
  (field bindings, validators, and submit handlers are untouched — only the template
  markup's classes and field grouping change).
- **Out of scope**: `crear-orden-compra`/`editar-orden-compra` (workflow/cart UI, not a
  classic field-list form — restyling their card/button surfaces to match the new
  language is in scope, but redistributing their layout into a form-field grid is not,
  since they aren't structured as one) and `editar-merma` (pure inline-table editing, no
  standalone field list to redistribute). Both get the shared surface/button treatment
  only, not the grid-layout convention. Flagged explicitly in `design.md`, not silently
  skipped.
