# Final report: tenantadmin-stitch-design-tokens

Date: 2026-12-15. Branch `feature/tenantadmin-stitch-design-tokens` in `CC_SUIT_SPECS` and `CC_SUIT_TENANT_ADMIN`. Nothing is committed.

## Result

The tenant console takes every colour from one token file that reproduces the two Stitch design systems, in light and dark. The dark theme follows the system setting and a three-button toggle (System, Light, Dark) in the header overrides it.

## What was built

| Area | Change |
|---|---|
| `CC_SUIT_SPECS/docs/design/design-tokens.css` | Canonical tokens: 59 colour roles per theme, Inter, radii, spacing, type scale. Generated from the Stitch design systems (project `8184313551218293133`), not typed by hand |
| `CC_SUIT_SPECS/docs/design/design-tokens.test.mjs` | 6 tests: same roles in both themes, identical dark blocks, Stitch anchor values, AA contrast of 30 pairs in each theme |
| `frontend/src/design-tokens.css`, `design-tokens.sha256`, `scripts/check-design-tokens.mjs` (+ test) | Byte-identical copy, its recorded hash, and the check against the canonical file |
| `frontend/src/styles.css` | `@theme inline` registers the roles as Tailwind utilities; focus ring and dialog backdrop use tokens |
| 21 templates and components | Old palette classes replaced by token classes by a mapping table |
| `frontend/src/app/shell/theme.service.ts` (+ spec), `shell.page.*`, `es-CL.json`, `en.json` | Theme service with try/catch around `localStorage`, toggle and four new texts |
| `frontend/scripts/check-sources.mjs` (+ test) | Reports fixed palette classes, white and black, hex and rgb literals, and the retired names that Tailwind would ignore silently |
| `frontend/.prettierignore` | Keeps Prettier from reformatting the token copy |
| `frontend/e2e/theme.spec.ts` | 3 browser tests of the dark theme and the manual override |
| `docs/frontend-standards.md` | New subsection on the tokens |

## Verification

| Check | Result |
|---|---|
| `node --test docs/design/design-tokens.test.mjs` | 6 of 6; a mutated copy fails and names the pair (`on-surface-variant on surface: 2.05 < 4.5`) |
| `npm run verify` in `frontend/` (Node 22) | exit 0: lint, 50 script tests, 250 unit tests, i18n, core drift, design tokens, build, bundle size (99.5 kB gzip) |
| Playwright, existing suite (light, includes axe) | 27 of 27 |
| Playwright `e2e/theme.spec.ts` (dark, includes axe and the toggle) | 3 of 3; dark background computes to `rgb(17, 19, 28)`, light to `rgb(248, 249, 255)` |
| Screenshots | `reports/screenshots/{sign-in,stores,store-detail,fleet}-{light,dark}.png`, taken by a temporary spec that was deleted |

Notes on the runs:
- One `npm run verify` run showed 18 unit failures in two page specs that did not repeat in two later runs. Not reproduced, cause unknown.
- The first e2e attempt did not run: the local database was down and `npm run e2e` printed "db:reset failed" while the wrapper still reported exit 0. The local database (`npm run db:up` in `backend/`, containers named after the branch) was started and the suite re-run.
- The e2e runs left test rows in that local database (codes `DARK1`, `OSC…`, `SHOTD`, `SHOTL`, `A11Y1`). They are local only.
- Database state before and after, the step required by the mandatory list, does not apply: no database, API, migration or endpoint changed. The curl step is covered by the e2e suite, which exercises sign-in and the stores calls through the real backend; no separate curl run was made.

## Decisions taken during the work

- Shared UI is migrated even though `check-core-drift` hashes it (design, risks): the manifest of TENANT_ADMIN was regenerated.
- Form-control borders use `border-outline` (3:1); cards and dividers use `border-outline-variant`.
- Success, warning and neutral roles are additions to Stitch (OQ-D1). Their pairs are contrast-tested.
- The theme service lives in `shell/`, not `core/`, so the core manifest did not gain a file.

## Follow-ups

- **MAESTRA** must copy these files in its own change, or the two consoles diverge in the shared set: `src/app/shared/ui/{alert,badge,button,dialog,loading,rename-dialog,status-dot,text-field}.component.ts` and `src/app/core/toast/toast-region.component.ts`, plus the new `design-tokens.css`, `design-tokens.sha256`, and the `check-sources` rule.
- **OQ-D3:** `check-core-drift.mjs` still looks for the `web/` folder, so its sibling comparison only warns.
- **OQ-D1** and **OQ-D2** keep their default answers until the user reviews the screenshots.
- The release pipeline checks out only this repository, so there only the recorded hash is verified; the comparison with the canonical file happens on a local checkout.

## Honest limits

- This change moves colours, typography and radii to the Stitch values. It does not change layout, elevation or spacing, so the console is closer to the approved palette but still structurally the same screens. The header now holds ES, EN, System, Light, Dark and Sign out; that is crowded and a Stitch review of the header is advisable.
- Only four screens were captured (sign-in, stores, store detail, fleet). Store create, fleet settings, the PIN dialog, accept-invitation and the config error screen were not captured or compared with Stitch by eye; they were checked by axe only where the existing e2e reaches them.
- The Stitch screens themselves were not inspected for invented elements, as noted in the earlier turn.
