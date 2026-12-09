# Capability: terminal-app-shell

`apps/terminal`: Angular 21 and Capacitor. Shell-agnostic (browser first, Capacitor Android second, desktop shell gated by OQ-14).

## ADDED Requirements

### Requirement: Angular 21 standalone app with the repository conventions
`apps/terminal` SHALL be an Angular 21 application (`@angular/core` `~21.2`) using standalone components and signals only (no NgModules), Tailwind v4, Vitest `~4.0.18` through `ng test`, ESLint, and es-CL and en catalogues. It SHALL serve on `TERMINAL_PORT` (default 4203) bound to `127.0.0.1`.

#### Scenario: Builds and tests run
- **WHEN** `npm run terminal:test` and `npm run terminal:build` run on a fresh install
- **THEN** both SHALL exit 0, the unit test count SHALL be at least 1, and the build output SHALL exist at `apps/terminal/dist/terminal/browser/index.html`

#### Scenario: Build runs the workspace prebuild scripts first
- **WHEN** the test reads the root script `terminal:build` and runs it with a temporary workspace that defines a `prebuild` script writing a marker file
- **THEN** the script SHALL start with `npm run prebuild --workspaces --if-present`, the marker SHALL exist before `ng build` starts, and the script SHALL still end with `node scripts/apply-csp.mjs` (amendment A-22, the P02 migration bundle is built by a workspace `prebuild`)

#### Scenario: Build without any prebuild script
- **WHEN** no workspace defines a `prebuild` script
- **THEN** `terminal:build` SHALL still exit 0 (`--if-present`)

#### Scenario: No NgModule
- **WHEN** the lint test scans `apps/terminal/src` for `@NgModule(`
- **THEN** it SHALL find 0 occurrences

#### Scenario: Angular major
- **WHEN** the scaffold test reads `apps/terminal/package.json`
- **THEN** every `@angular/*` runtime dependency range SHALL start with `~21.` or `^21.`

#### Scenario: Port comes from the environment
- **WHEN** the dev-server script runs with `TERMINAL_PORT=4299`
- **THEN** it SHALL bind `127.0.0.1:4299`, and without the variable `127.0.0.1:4203`

### Requirement: Ten lazy routes and twelve feature folders exist from the start
`app.routes.ts` SHALL lazy-load stubs for 10 routes (`enrolment`, `operator-login`, `checkout`, `checkout/pay`, `till`, `returns`, `receipt`, `sync-status`, `reports`, `supervisor`) from `features/<name>/<name>.routes.ts` (the route `checkout/pay` from `features/tender/tender.routes.ts`). The folders `features/{enrolment,operator-login,checkout,tender,till,returns,receipt,sync-status,reports,supervisor,replica-status,fleet-heartbeat}` (12) SHALL each contain a `<name>.providers.ts` exporting an empty `providers` array. `app.routes.ts` SHALL also redirect the empty path `''` to `enrolment` with `pathMatch: 'full'` (amendment A-22), and SHALL keep the not-found placeholder for every other unknown path. `app.routes.ts` SHALL NOT need an edit when a lane fills a feature.

#### Scenario: Every route resolves to a stub
- **WHEN** the router test navigates to each of the 10 paths
- **THEN** each SHALL resolve to its lazy child route set without error and without rendering a component yet

#### Scenario: Unknown path
- **WHEN** the router test navigates to `/does-not-exist`
- **THEN** the app SHALL show the not-found placeholder of `shared/ui` and not throw

#### Scenario: Empty path goes to enrolment
- **WHEN** the router test navigates to `/`
- **THEN** the router URL SHALL become `/enrolment` and the lazy `enrolment` route set SHALL resolve

#### Scenario: Redirect is an exact match
- **WHEN** the router test navigates to `/enrolment/extra-segment` and to `/does-not-exist`
- **THEN** neither URL SHALL be redirected, and `/does-not-exist` SHALL still show the not-found placeholder

#### Scenario: Feature routes can be filled without touching the shell
- **WHEN** a test fills `features/till/till.routes.ts` with one route in a temporary copy and navigates to `/till`
- **THEN** the route SHALL render and `git diff --name-only` SHALL list only the feature file

### Requirement: Provider merge point and port binding point
`core/providers.ts` SHALL merge `core/ports.providers.ts` first and then the 12 feature provider arrays (the last provider of a token wins; E4 16.2 amendment). The latter SHALL export an empty array in this change and is filled by change `pos-terminal-store-contract` with the store and device port bindings (fakes by default).

#### Scenario: Merge includes every feature
- **WHEN** the test imports `core/providers.ts` with a probe provider added to a temporary copy of `features/till/till.providers.ts`
- **THEN** the probe provider SHALL be present in the merged array exactly once

#### Scenario: Port bindings placeholder
- **WHEN** the test reads `core/ports.providers.ts`
- **THEN** it SHALL export an array with length 0

### Requirement: Status bar slots
The app SHALL define `STATUS_SLOT`, an injection token used with `multi: true`, and a status bar that renders every registered slot in registration order. A slot component that throws during render SHALL be isolated and the other slots SHALL still render.

#### Scenario: Two slots render in order
- **WHEN** two probe slots are registered in the order A, B
- **THEN** the status bar SHALL render A before B

#### Scenario: A failing slot does not blank the bar
- **WHEN** slot A throws during render and slot B is healthy
- **THEN** B SHALL render and A SHALL show a small error marker with an accessible label

#### Scenario: No slot registered
- **WHEN** no slot is registered
- **THEN** the status bar SHALL render empty without error

### Requirement: Catalogues with one empty key per feature and a check
`apps/terminal/src/assets/i18n/es-CL.json` and `en.json` SHALL each contain, sorted, the 13 top-level keys, in this alphabetical order: `checkout`, `common`, `enrolment`, `fleet`, `operator`, `receipt`, `replica`, `reports`, `returns`, `supervisor`, `sync`, `tender`, `till`. `npm run check:i18n` SHALL fail on a key in one catalogue and not the other, on unsorted top-level keys, and on a translation key used in a template or component and present in neither catalogue.

#### Scenario: Skeleton catalogues pass
- **WHEN** `npm run check:i18n` runs on the skeleton
- **THEN** it SHALL exit 0

#### Scenario: Key only in one language
- **WHEN** a test adds `"checkout": {"scan": "Escanear"}` to `es-CL.json` only, in a temporary copy
- **THEN** the check SHALL exit 1 naming `checkout.scan`

#### Scenario: Unsorted keys
- **WHEN** a test swaps `tender` and `till` in `en.json`
- **THEN** the check SHALL exit 1 naming the file

### Requirement: Shared UI states
`shared/ui` SHALL provide a loading indicator, a visible error block with a retry button, and a button that is disabled while its request is in flight, each with an accessible name and a test (the `uxRules` of the manifest). Files copied from a console SHALL carry a header comment naming the source file.

#### Scenario: Error with retry
- **WHEN** the error block renders with a retry handler and the user activates the retry button
- **THEN** the handler SHALL be called once

#### Scenario: Disabled during request
- **WHEN** the button is given `busy = true`
- **THEN** it SHALL be disabled, SHALL expose `aria-busy="true"`, and a second activation SHALL NOT call the handler

#### Scenario: Provenance header
- **WHEN** the test scans `shared/ui` files whose content matches a file of `../CC_SUIT_TENANT_ADMIN/web/src/app/shared/ui` by name
- **THEN** each SHALL begin with a comment line naming the source path

### Requirement: Ionic spike with a recorded decision and a fallback
The change SHALL run a time-boxed spike outside the repository that checks four conditions on Angular `~21.2`: `@ionic/angular` and `@capacitor/*` install with no `--force` and no `--legacy-peer-deps` and 0 invalid peers; a production `ng build` of a component importing `IonButton` exits 0; a Vitest test renders `<ion-button>` with 0 console errors; `npx cap add android` and `npx cap sync` exit 0. The outcome SHALL be recorded in `docs/terminal-ui-kit.md` whose first line is `Decision: ionic-adopted` or `Decision: tailwind-fallback`, and in `design.md` section "Spike result". When any condition fails or the spike is undecided at the end of one working session, the decision SHALL be `tailwind-fallback`, `@ionic/angular` SHALL NOT be added, and no later change SHALL wait.

#### Scenario: Decision agrees with the manifest
- **WHEN** the consistency test reads `docs/terminal-ui-kit.md` and `apps/terminal/package.json`
- **THEN** `Decision: ionic-adopted` SHALL appear if and only if `@ionic/angular` is a dependency

#### Scenario: Fallback recorded with the failing check
- **WHEN** the install condition fails
- **THEN** the record SHALL name the failing condition and the first error line of the command, and the terminal SHALL build with Capacitor and Tailwind only

#### Scenario: Spike leaves no trace in the repository
- **WHEN** the spike has finished
- **THEN** `git status` of `CC_SUIT_POS` SHALL show only the files of the decision (the record, and the dependency change on adoption)

### Requirement: Capacitor Android project is generated and stable
`apps/terminal/capacitor.config.ts` SHALL set `webDir` to `dist/terminal/browser` and a placeholder `appId` (OQ-E3-8), and `apps/terminal/android/` SHALL be committed as generated by `npx cap add android`. No desktop shell SHALL be added; `apps/terminal/shells/` SHALL contain only a `README.md` naming the gated change P22.

#### Scenario: Sync is idempotent
- **WHEN** `terminal:build` then `npx cap sync android` run on a clean checkout
- **THEN** `git status --porcelain` SHALL list 0 changed tracked files

#### Scenario: Shells folder is empty of code
- **WHEN** the test lists `apps/terminal/shells/`
- **THEN** it SHALL contain only `README.md`

### Requirement: Content security policy is applied at build time
The terminal build (`terminal:build`: `npm run prebuild --workspaces --if-present`, then `ng build`, then `node scripts/apply-csp.mjs`) SHALL run `node scripts/apply-csp.mjs` after `ng build`, writing a `Content-Security-Policy` meta tag into `dist/terminal/browser/index.html` with `default-src 'self'`, `script-src 'self'`, `object-src 'none'` and `base-uri 'self'`, with no `unsafe-eval`, and with `connect-src` extended by the origins of `CSP_CONNECT_ORIGINS` (space separated).

#### Scenario: Default policy
- **WHEN** `npm run check:terminal-build` runs on a build made without `CSP_CONNECT_ORIGINS`
- **THEN** it SHALL find the meta tag, `connect-src` SHALL contain `'self'` and the loopback origins of the dev stack, and `script-src` SHALL NOT contain `'unsafe-inline'` or `'unsafe-eval'`

#### Scenario: Stage origins
- **WHEN** the build runs with `CSP_CONNECT_ORIGINS="https://branch.example.test https://api.example.test"`
- **THEN** `connect-src` SHALL contain both origins and no other remote origin

#### Scenario: Missing meta tag fails the check
- **WHEN** the check runs on a build output whose `index.html` has no policy
- **THEN** it SHALL exit 1

### Requirement: The terminal bundle holds no cost code and no key code
No emitted JavaScript file of the terminal build SHALL contain the markers of the vendored `cost` module (export names read from `vendor/pos-domain/src/cost/index.ts` at test time), and `npm run check:terminal-build` SHALL fail when one does. Source files under `apps/terminal` SHALL NOT import `cost` (lint rule of `eslint.boundaries.config.mjs`).

#### Scenario: Cost import in the terminal is a lint error
- **WHEN** a fixture file under `apps/terminal/src` contains `import { receiptCostPerBase } from '@cc-suit/pos-domain'` or `import { COST_SCALE } from '@cc-suit/pos-domain/cost'`
- **THEN** `npm run lint` SHALL fail with the restricted-import rule in both cases (the root barrel of the vendored library re-exports `./cost`, `vendor/pos-domain/src/index.ts` line 40)

#### Scenario: Bundle without cost
- **WHEN** the bundle check scans every `*.js` file of the build
- **THEN** it SHALL find 0 cost-module markers

#### Scenario: Marker found
- **WHEN** a test appends a cost export name to one built file in a temporary copy
- **THEN** the check SHALL exit 1 naming the file
