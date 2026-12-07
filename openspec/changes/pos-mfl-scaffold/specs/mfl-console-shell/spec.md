# Capability: mfl-console-shell

`web/` of `../CC_SUIT_MFL`: the Angular 21 shell of the fiscal console. Route stubs per area, i18n catalogues, CSP at build time and `core/` and `shared/ui/` copied from `../CC_SUIT_TENANT_ADMIN/web` with a one-way drift check. No page is built here (M13 builds them in `web/src/app/features/**`).

## ADDED Requirements

### Requirement: Angular 21 console with its own toolchain
`web/` SHALL be an Angular 21 application (`@angular/core` `^21.2.0` or `~21.2.0`) of standalone components using signals, styled with Tailwind v4, tested with Vitest `~4.0.18`, with `packageManager` `npm@10.9.x`, its own `package.json` and `package-lock.json`, and no `@NgModule`. The dev server SHALL listen on `127.0.0.1` and the port of `FISCAL_CONSOLE_PORT` (default 4204).

#### Scenario: Scaffold tests
- **WHEN** the scaffold test reads `web/package.json` and the sources
- **THEN** the Angular major SHALL be 21, `vitest` SHALL satisfy `~4.0.18`, no source file SHALL contain `@NgModule(`, and `npm run web:test` SHALL run at least 1 test

#### Scenario: Dev server binds loopback
- **WHEN** the dev script runs with `FISCAL_CONSOLE_PORT=4299`
- **THEN** the bound address SHALL be `127.0.0.1:4299`

#### Scenario: Not a workspace
- **WHEN** `npm query .workspace` runs at the root
- **THEN** no result SHALL have a path starting with `web`

### Requirement: Nine lazy area routes, redirect and not-found
`web/src/app/app.routes.ts` SHALL lazy-load `features/<area>/<area>.routes.ts` for the nine areas `legal-entities`, `certificates`, `caf`, `leases`, `ledger`, `outbox`, `in-doubt`, `provisioning`, `alerts`, redirect the empty path to `legal-entities`, and show a not-found placeholder for any other path. Each area stub SHALL render a placeholder page (heading from i18n, text saying the area is not built) and SHALL be the only file an area owner edits to add pages. Routes SHALL be behind the sign-in guard of the copied `core/auth`.

#### Scenario: Every area resolves to a stub
- **WHEN** the router test navigates to each of the 9 paths with a signed-in test session
- **THEN** each SHALL activate its lazy stub page

#### Scenario: Default and unknown paths
- **WHEN** the test navigates to `/` and to `/nope`
- **THEN** `/` SHALL end at `/legal-entities` and `/nope` SHALL show the not-found placeholder

#### Scenario: Signed-out user
- **WHEN** the test navigates to `/ledger` with no session
- **THEN** the guard SHALL redirect to `/sign-in`

#### Scenario: Adding a page does not edit the shell
- **WHEN** a test adds a child route to `features/ledger/ledger.routes.ts` in a temporary copy
- **THEN** `git diff --name-only` SHALL list only that file and the new page file

### Requirement: i18n catalogues with one key per area
`web/src/assets/i18n/es-CL.json` and `en.json` SHALL each have the same top-level keys: the nine areas plus the keys the copied `core/` and the shell need, sorted alphabetically, with one block per area key so two edits to different areas never touch the same line. `npm run check:i18n` SHALL run the copied `check-i18n.mjs` and `check-sources.mjs` and fail when the catalogues differ in keys, when a template uses a missing key, or when a template holds literal text outside an interpolation.

#### Scenario: Catalogues agree
- **WHEN** `npm run check:i18n` runs on the skeleton
- **THEN** it SHALL exit 0, and the nine area keys SHALL exist in both languages

#### Scenario: Key in one language only
- **WHEN** a test adds a key to `en.json` only in a temporary copy
- **THEN** the check SHALL exit 1 naming the key

#### Scenario: Literal text in a template
- **WHEN** a template holds the literal text `Certificates` outside an interpolation
- **THEN** the check SHALL exit 1 naming the file

#### Scenario: Two areas, one file, no textual conflict
- **WHEN** two branches each change only the value under a different area key of `es-CL.json` and are merged with `git merge` in a temporary repository
- **THEN** the merge SHALL complete without a conflict

### Requirement: CSP applied at build time
`web/src/index.html` SHALL ship one Content-Security-Policy meta tag whose `connect-src` lists the three local origins `http://localhost:3100` (identity issuer), `http://127.0.0.1:3400` (fiscal-config) and `http://127.0.0.1:3403` (outbox), and `web/public/config.json` SHALL hold the matching `issuerBaseUrl`, `fiscalConfigBaseUrl` and `outboxBaseUrl`. `npm run web:build` SHALL run `ng build` and then `node scripts/apply-csp.mjs`, which swaps the three local origins for the stage origins. `npm run check:web-build` SHALL fail when `index.html` is missing, when the tag is missing or duplicated, or when the policy contains `unsafe-eval`.

#### Scenario: Tag present once
- **WHEN** `web:build` and `check:web-build` run
- **THEN** `dist/**/index.html` SHALL contain exactly one `Content-Security-Policy` meta tag without `unsafe-eval`, and `connect-src` SHALL list the three origins

#### Scenario: Stage origins replace the local ones
- **WHEN** `apply-csp.mjs` runs with three `https` stage origins
- **THEN** the policy SHALL contain the three stage origins and none of the three local ones, and an origin with a path, a wildcard or `http` to a non-local host SHALL be refused

#### Scenario: Missing tag is caught
- **WHEN** a test deletes the tag from a copy of the built `index.html`
- **THEN** `check:web-build` SHALL exit 1

#### Scenario: Config and policy agree
- **WHEN** the scaffold test compares `public/config.json` with the origins in `src/index.html`
- **THEN** the three base URLs of the config SHALL have their origin in `connect-src`

### Requirement: Copied core with a one-way drift check
`web/src/app/core/**` and `web/src/app/shared/ui/**` SHALL be copied from `../CC_SUIT_TENANT_ADMIN/web/src/app` (except `core/auth/auth.service.ts`, which SHALL be adapted and carry a provenance header naming the source). The copied scripts SHALL carry a provenance header. `web/scripts/check-core-sibling-drift.mjs` SHALL hash those two folders (excluding `*.spec.ts` and `core/auth/auth.service.ts`) and compare each file with the line of the same path in `../CC_SUIT_TENANT_ADMIN/web/core-manifest.sha256`. It SHALL fail when a file differs, when a file of the sibling manifest is missing here, and when a file exists here and not in the sibling manifest unless it is listed with a reason in `web/core-local-additions.json`. It SHALL never write to the sibling. `--write` SHALL write `web/core-manifest.sha256`. A missing sibling SHALL print a warning and exit 0 unless `--require-sibling` is given.

#### Scenario: Identical to the sibling
- **WHEN** `npm run check:core-drift` runs with the sibling present on `main`
- **THEN** it SHALL exit 0 and print the number of files compared

#### Scenario: One byte changed
- **WHEN** a test changes one byte of `shared/ui/` file in a temporary copy
- **THEN** the check SHALL exit 1 naming that file

#### Scenario: Extra local file
- **WHEN** a test adds `core/extra.ts`
- **THEN** the check SHALL exit 1 naming it, and SHALL exit 0 after it is listed in `core-local-additions.json` with a reason

#### Scenario: Sibling moved on
- **WHEN** a test points the check at a temporary copy of the sibling whose manifest differs for one file
- **THEN** the check SHALL exit 1 naming that file and saying to recopy it

#### Scenario: Sibling absent
- **WHEN** the sibling path does not exist
- **THEN** the check SHALL print a warning naming it and exit 0, and with `--require-sibling` SHALL exit 1

#### Scenario: The sibling is not touched
- **WHEN** the check runs
- **THEN** no file under `../CC_SUIT_TENANT_ADMIN` SHALL change (the test compares a hash of the sibling manifest before and after)

### Requirement: The console holds no signing dependency
`web/package.json` and `web/package-lock.json` SHALL contain none of the banned names of `mfl-drift-and-key-guard` (the 13 names of design D10), and the built bundle SHALL contain no `-----BEGIN` and no `RSASK`.

#### Scenario: Clean dependencies
- **WHEN** the guard reads `web/package-lock.json`
- **THEN** none of the 13 banned names SHALL appear as a package

#### Scenario: Clean bundle
- **WHEN** `check:web-build` scans the built files
- **THEN** it SHALL find no PEM header and no `RSASK`
