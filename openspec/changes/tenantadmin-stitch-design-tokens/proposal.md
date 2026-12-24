## Why

The tenant console, the admin console and the catalogue console look flat and each one defines its own small palette (blue `#1d4ed8` and Tailwind greys) with no dark mode. The user approved a visual direction in Stitch (project `8184313551218293133`, two design systems: "Consola de administración" light and "Consola Operativa Oscura" dark) and required that the applications follow it. Nothing in the code reads those two design systems today, so the screens drift from the approved design.

## What Changes

- Add one design token file that carries the colour roles, typography and radius of the two Stitch design systems as CSS custom properties, light by default and dark through `prefers-color-scheme` plus a manual `data-theme` override.
- Migrate the `CC_SUIT_TENANT_ADMIN` frontend (`frontend/src/styles.css` and the templates that use the old colour classes) to those tokens, in light and dark.
- Add a hash check that fails when the token file of an application differs from the canonical one, following the pattern of the existing `check-core-drift`.
- Add a contrast test (AA) over the token pairs, in both modes. The current comment in `styles.css` says such a test exists, but no test was found in the frontend.
- Out of scope for this change: `CC_SUIT_ADMIN` and `CC_SUIT_MAESTRA` (they have no Stitch screens yet; each gets its own change after its screens are designed), the POS terminal, new screens.
- **BREAKING (visual only)**: the brand colour, surfaces and status colours change; no routes, API or copy change.

## Capabilities

### New Capabilities
- `frontend-design-tokens`: the canonical token file, the light and dark themes, the manual theme override, the drift check between copies and the contrast guarantee.

### Modified Capabilities

None. The existing console capabilities keep their behaviour; only their visual layer changes.

## Impact

- `CC_SUIT_TENANT_ADMIN/frontend`: `src/styles.css`, a new tokens file, about 29 component templates that use `border-line`, `bg-white`, `bg-surface-alt`, `text-brand-700` and similar classes, one new script and its test, the `test` npm script.
- Canonical copy of the token file lives in `CC_SUIT_SPECS/docs/design/` and the application copy must match it by hash.
- No backend, API, database, infrastructure or pipeline change. The release pipeline already runs `npm test`, so the new checks run there.
- Later changes reuse the same file for ADMIN and MAESTRA.
