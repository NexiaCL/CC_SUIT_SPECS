## 0. Branch

- [x] 0.1 Create and switch to `feature/tenantadmin-stitch-design-tokens` in `CC_SUIT_TENANT_ADMIN` and in `CC_SUIT_SPECS` before any change

## 1. Canonical token file (CC_SUIT_SPECS)

- [x] 1.1 Read the two Stitch design systems with `list_design_systems` and record the named colours, font and radius as the source of the values (design D1, D2)
- [x] 1.2 Write the contrast test first (design D6): it parses `docs/design/design-tokens.css`, checks both themes define the same roles, and checks the text, on-container and status pairs at 4.5; run it and see it fail because the file does not exist
- [x] 1.3 Write `docs/design/design-tokens.css` with the light roles on `:root`, the dark roles under `prefers-color-scheme` for `:root:not([data-theme="light"])` and under `:root[data-theme="dark"]`, `color-scheme`, Inter and radii; add the success, warning and neutral status roles with a header note that success green is not a Stitch role (OQ-D1)
- [x] 1.4 Run the contrast test until it passes; adjust only the added status roles, never the Stitch values
- [x] 1.5 Link the file from `docs/frontend-standards.md`

## 2. TENANT_ADMIN wiring (CC_SUIT_TENANT_ADMIN/frontend)

- [x] 2.1 Write the failing tests for `check-design-tokens.mjs` (local edit, canonical differs, canonical missing) in `scripts/check-design-tokens.test.mjs`
- [x] 2.2 Implement `scripts/check-design-tokens.mjs` with `--write` for `design-tokens.sha256` (design D5); add it to the `test` script and to `verify`
- [x] 2.3 Copy the canonical file to `src/design-tokens.css`, write the sha256 file, run the check
- [x] 2.4 Rewrite `src/styles.css`: import the token file, map the Tailwind colour names in `@theme` (design D4), move the `dialog::backdrop` colour and the focus outline to tokens, remove the old palette
- [x] 2.5 Add the theme service and the header toggle with try/catch around storage (design D3), with unit tests for system setting, manual choice and storage failure; add the new copy to `es-CL.json` and run `check:i18n`
- [x] 2.6 Add a source check that fails on fixed palette classes, `white` or `black` literals and hex values outside the token file (spec scenario "No colour outside the tokens"), written first and run red on the current templates

## 3. Template migration, one group at a time

- [x] 3.0 Shared UI first: badge, alert, dialog, text field, error panel, confirm and rename dialogs, loading, status dot and the toast region; then run `node scripts/check-core-drift.mjs --write` to regenerate `core-manifest.sha256` and list the changed files for MAESTRA in the final report (design, risks)
- [x] 3.1 Shell, header and config-error screen
- [x] 3.2 Sign-in and accept-invitation
- [x] 3.3 Stores list, store create and store detail
- [x] 3.4 Terminals section and the PIN dialog
- [x] 3.5 Fleet dashboard, fleet node card and fleet settings
- [x] 3.6 Run the source check from 2.6 until it is green and confirm no behaviour test assertion changed

## 4. Review and Update Existing Unit Tests (MANDATORY)

- [x] 4.1 Review the existing unit, script and e2e specs for assertions on class names or colours and update only those, keeping behaviour and text assertions untouched

## 5. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 5.1 Record that this change touches no database, and capture the test commands and counts before and after
- [x] 5.2 Run `npm run verify` in `CC_SUIT_TENANT_ADMIN/frontend` and the contrast test in `CC_SUIT_SPECS`; write the report `reports/<date>-step-5-unit-test-and-db-verification.md` in this change folder with the totals and the explicit "no database involved" statement

## 6. Manual Endpoint Testing (MANDATORY)

- [ ] 6.1 State in the report that no endpoint changes; run the built console against the local dev server and confirm the sign-in and stores calls still return the same status codes with curl

## 7. E2E Testing with Playwright (MANDATORY, applicable)

- [x] 7.1 Run the existing Playwright suite and confirm it passes unchanged in behaviour
- [ ] 7.2 Take screenshots of sign-in, stores, store detail, fleet and fleet settings in light and dark with `emulateMedia({ colorScheme })`, and compare them by eye with the Stitch screenshots (design D7); list differences in the report
- [x] 7.3 Verify the manual toggle overrides the system setting and survives a reload

## 8. Documentation (MANDATORY)

- [x] 8.1 Update `docs/frontend-standards.md` with the token file, the copy and hash rule, the theme override and the statement that the release pipeline verifies only the recorded hash
- [x] 8.2 Update the README of `CC_SUIT_TENANT_ADMIN/frontend` with the new scripts
- [x] 8.3 Write the final report with the result, the screenshot comparison, and the open questions OQ-D1 to OQ-D3
