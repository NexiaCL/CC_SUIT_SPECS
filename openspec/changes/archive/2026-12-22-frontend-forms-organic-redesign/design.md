## Context

A full audit of `03-frontEnd` (this session, via subagent survey — every `*.page.html`
and every `*-modal.html` grepped for `<form`/`FormGroup`/`formControlName`/`ngModel`)
found **21 form surfaces**, 100% still on the pre-`frontend-tenant-theming-refresh`
visual language:

- **Inputs/selects, everywhere**: `class="w-full rounded border border-gray-300 px-2
  py-1"` — small padding, hard 4px corners, no focus state beyond the browser default.
- **Labels, everywhere**: `class="block text-sm"` — no weight/color distinction from
  body text.
- **Modal containers** (~10 of them: `usuario-form-modal`, `area-form-modal`,
  `product-form-modal`, `tenant-user-create-modal`, `inventario-form-modal`,
  `contacto-modal`, `editar-experto-modal`, `provider-action-modal`, plus delete/
  deactivate confirm modals): `class="w-full max-w-md rounded-lg bg-white p-6"`, fields
  in one `<div class="space-y-3">` stack regardless of field count, footer `class="mt-4
  flex justify-end gap-4"`.
- **Page-level form containers** (11 pages, see proposal's audit summary): `class="...
  rounded-lg border border-gray-200 bg-white p-6"` (or similar), 7 of them already use
  `grid grid-cols-2/3/4 gap-4` for some fields (nueva-solicitud, nuevo/editar-proveedor,
  sap-integration, auth-config, branding's outer shell, nueva-merma's top row) but none
  have the glass treatment or refined input/label styling.
- **2 surfaces excluded from the grid-layout convention** (proposal Non-Goals):
  `crear-orden-compra`/`editar-orden-compra` (search+select+cart workflow, not a field
  list) and `editar-merma` (inline table editing, no field list).

The reference (`https://materialm-react-tailwind-main.netlify.app/forms/form-examples`,
screenshotted for this design) shows: generously-padded (`px-3 py-2`-ish) inputs with
soft gray borders and a visible focus ring, bold dark labels, 2-column grids for
naturally-paired fields (name/email, city/zip), and long forms broken into bordered
sub-section cards with their own heading (e.g. "Parent/Guardian Details") rather than one
undifferentiated stack.

`frontend-tenant-theming-refresh` already established: `brand-primary`/`brand-secondary`/
`brand-accent` Tailwind tokens (CSS-var-backed with hardcoded fallbacks), a glass-surface
utility recipe (`bg-white/70 backdrop-blur-xl border border-white/40 shadow-lg
shadow-brand-primary/5 rounded-2xl`), and the project's repeated, explicit preference for
Tailwind utility composition over new components for exactly this kind of visual work.

## Goals / Non-Goals

**Goals:**
- One consistent input/label/button/section styling convention, applied to all 21 form
  surfaces (19 with a field-grid layout pass; 2 with surface/button styling only, per
  Non-Goals below).
- Redistribute single-column `space-y-3` field stacks (all ~10 modals, plus any
  page-level forms not already gridded) into a responsive 2-column grid for short,
  naturally-paired fields.
- Establish a bordered sub-section convention and apply it to the two forms with real
  internal structure worth grouping: `nuevo-proveedor`/`editar-proveedor`'s repeatable
  contacts block, and `nueva-solicitud`'s conditional-fields block.
- Apply the glass-surface container convention to every form's outer container (page
  section or modal dialog), matching the auth screens.

**Non-Goals:**
- No new Angular component (`FormFieldComponent`, `GlassCardComponent`, etc.) — see D1.
- No change to field bindings, validators, submit handlers, or any `.ts` logic — this is
  template markup (classes + grouping) only.
- No layout redistribution for `crear-orden-compra`/`editar-orden-compra` (workflow/cart
  UI) or `editar-merma` (inline table) — they get the shared input/button/surface
  styling only, not the grid convention, since neither is a classic field list.
- No sub-section grouping applied beyond the two forms named above — other forms are
  simple enough (2-7 fields) that a grid alone is sufficient; forcing sub-section
  wrappers onto e.g. `area-form-modal`'s 2 fields would add visual noise, not clarity.
- No dark-mode work (unchanged from `frontend-tenant-theming-refresh`'s scope).

## Decisions

**D1 — Tailwind utility composition on every existing template, not a shared Angular
component.** Confirmed again (third time this project has faced this exact choice —
`reset-password-frontend-flow`, `frontend-tenant-theming-refresh`, now this): the
codebase's explicit, repeated convention is "Tailwind utilities only, no per-component
stylesheets, no external UI library, no premature abstraction for a finite set of
usages." 21 form surfaces is a real number, but each is a distinct component with its
own `.ts` bindings (`ngModel` in some modals, `formControlName` in others) — a shared
`<app-text-field>` wrapper would need to support both binding styles plus every
input/select/textarea variant present, which is a bigger, riskier change than
mechanically updating each template's classes. Revisit only if the app later adds
enough *new* forms that hand-editing every one becomes the bottleneck, not now.

**D2 — Field/label/input recipe** (the "after" state, replacing the two patterns quoted
in Context verbatim across all 21 surfaces):
```
Label:  class="mb-1 block text-sm font-medium text-gray-700"
Input:  class="w-full rounded-lg border border-gray-300 px-3 py-2 text-sm
               focus:border-brand-primary focus:outline-none focus:ring-2
               focus:ring-brand-primary/20"
Select: (same as Input)
Error:  class="mt-1 text-xs text-red-600"   (unchanged position/wording, just `mt-1` for
               the new input's taller padding to keep consistent spacing)
```
Larger padding (`px-3 py-2` vs `px-2 py-1`), `rounded-lg` (vs `rounded`), and a visible
focus ring are the three concrete deltas the reference demonstrates; label gets
`font-medium text-gray-700` to read as a real label, not incidental text.

**D3 — 2-column responsive grid convention for field groups**, replacing bare
`space-y-3`/`space-y-4` stacks:
```
class="grid grid-cols-1 gap-4 sm:grid-cols-2"
```
wrapping each group of naturally-paired short fields (e.g. Nombre + Apellido, E-mail +
Celular). Fields that don't pair naturally (a lone Área name field, a full-width
textarea/Descripción) stay outside the grid, full width, exactly as the reference does
(Street Address spans full width; City/ZIP pair below it). This is additive to, not a
replacement of, the 7 pages that already use 2/3/4-column grids — those keep their
existing column counts (already correct), only their input/label styling changes (D2).

**D4 — Bordered sub-section wrapper**, for the two forms with real grouping to express:
```
class="rounded-xl border border-gray-200 bg-gray-50/50 p-4"
```
with a `class="mb-3 text-sm font-semibold text-gray-900"` heading inside, directly
mirroring the reference's "Parent/Guardian Details" bordered box. Applied to
`nuevo-proveedor`/`editar-proveedor`'s per-contact repeater rows (each contact becomes
one sub-section) and `nueva-solicitud`'s conditional fields block (tipo de mantención /
proveedor / fecha, which only render together, so grouping them visually reinforces
that they're one related decision, not 3 independent fields).

**D5 — Container convention**: every form's outer container (page `<section>` or modal
dialog `<div>`) gets the same glass-surface recipe already established in
`frontend-tenant-theming-refresh`: `bg-white/70 backdrop-blur-xl border border-white/40
shadow-lg shadow-brand-primary/5 rounded-2xl` (replacing `rounded-lg border
border-gray-200 bg-white` / `rounded-lg bg-white`). Modal backdrops
(`fixed inset-0 z-40 bg-black/40`) are unchanged — a translucent glass dialog needs a
solid-enough backdrop behind it to still read as a modal, and `black/40` already serves
that purpose correctly.

**D6 — Buttons**: primary action buttons move from `rounded bg-brand-blue px-3 py-1
text-white` to `rounded-lg bg-brand-primary px-4 py-2 text-sm font-medium text-white
hover:bg-brand-primary/90` (larger touch target, matches the reference's rounded-lg pill
buttons, `brand-primary` instead of the deprecated `brand-blue` alias since these are
newly-touched surfaces — consistent with `frontend-tenant-theming-refresh` design.md's
Risk note that newly-touched screens should prefer the new token names). Secondary/
Cancel buttons: `rounded-lg border border-gray-300 px-4 py-2 text-sm font-medium
text-gray-700 hover:bg-gray-50`.

## Risks / Trade-offs

- **[21 surfaces is a large, mechanical change surface]** → **Mitigation**: every change
  is a class-string find/replace against the two patterns quoted in Context — no logic
  risk, and `tasks.md` verifies each touched page's existing `.spec.ts` still passes
  after every file (class-only changes don't affect DOM structure/testids/bindings that
  existing tests assert on).
- **[Sub-section grouping (D4) applied inconsistently — only 2 of 21 forms get it]** →
  **Mitigation**: explicitly justified in Non-Goals (only these 2 forms have real
  internal structure to group); documented here so it reads as a deliberate choice, not
  an oversight, if a future form grows complex enough to warrant the same treatment.
- **[Glass-surface modals could reduce readability if the backdrop content behind them
  is busy/colorful]** → **Mitigation**: `bg-black/40` backdrop already sits between the
  page content and the modal, providing enough separation; this is the same backdrop
  every modal already uses today, unchanged by this design.

## Migration Plan

Purely additive/replacement at the template level — no data, route, or API changes.
Rollback is reverting the touched `.html` files; each is independent (no shared new
file/service this change introduces beyond the convention itself, which lives only as
documentation in this design doc and its concrete application in each template).
