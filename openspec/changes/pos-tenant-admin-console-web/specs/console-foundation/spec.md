# Capability: console-foundation

The Angular app in `CC_SUIT_TENANT_ADMIN/web/` and the rules every screen follows. The same requirements apply
to the other two consoles through their own changes.

## ADDED Requirements

### Requirement: Angular 21 app in web/
The console SHALL be an Angular 21 application of standalone components using signals, styled with Tailwind CSS
v4 and tested with Vitest, in the folder `web/` of the repository, with its own `package.json` and lockfile.

#### Scenario: Stack versions
- **WHEN** `web/package.json` is read
- **THEN** `@angular/core` SHALL have major version 21, `tailwindcss` major 4, and the unit test runner SHALL be Vitest, and no `NgModule` SHALL exist in `web/src/app`

#### Scenario: Backend tooling is not disturbed
- **WHEN** `npm run verify` runs in the repository root after `web/` exists
- **THEN** it SHALL pass, the backend lint SHALL not lint `web/`, jest SHALL not collect `web/` tests, and `scripts/check-web-isolation.mjs` SHALL exit 0

#### Scenario: Isolation check detects a breach
- **WHEN** `.prettierignore` does not list `web`
- **THEN** `check-web-isolation` SHALL exit 1 naming `.prettierignore`

#### Scenario: Not in the Lambda package
- **WHEN** `serverless.yml` exists and its package patterns are read
- **THEN** they SHALL exclude `web/**`

### Requirement: Static build with runtime configuration
The build SHALL be one static artifact for every environment, and the API base URLs SHALL be read from
`config.json` at start-up and never compiled in.

#### Scenario: Build output
- **WHEN** `cd web && npm run build` runs
- **THEN** `web/dist/web/browser/` SHALL hold `index.html`, hashed scripts and styles and `config.json`, and no bundle SHALL contain the text `localhost`

#### Scenario: Config loaded before the first route
- **WHEN** the app starts and `config.json` answers with `issuerBaseUrl` `http://localhost:3100`, `apiBaseUrl` `http://localhost:3200`, `defaultLocale` `es-CL`
- **THEN** no route SHALL render before the file is loaded, and the API services SHALL use those two URLs

#### Scenario: Missing or invalid config
- **WHEN** `config.json` answers 404, is not JSON, or lacks `apiBaseUrl`
- **THEN** the app SHALL show a full-page error naming the file and the missing key, with a Retry button, and SHALL not show a blank page or an empty list

#### Scenario: Insecure URL
- **WHEN** `apiBaseUrl` is `http://api.example.com`
- **THEN** the config loader SHALL reject it, and `http://localhost:3200` SHALL be accepted

#### Scenario: No URL literals in the sources
- **WHEN** the sources under `web/src/app` (excluding `core/config` and `*.spec.ts`) are searched for `http://` and `https://`
- **THEN** none SHALL be found

#### Scenario: SPA deep link
- **WHEN** the built files are served statically with the documented fallback and `/stores` is opened directly
- **THEN** the sign-in page or the stores page SHALL render and not a server 404

### Requirement: Spanish by default, English keys
Every user-facing string SHALL come from an i18n catalogue with English keys, with `es-CL` as the default locale,
and the code, templates, tests and comments SHALL contain no user-facing literal.

#### Scenario: Default locale
- **WHEN** the app starts with `defaultLocale` `es-CL` and no stored choice
- **THEN** `<html lang>` SHALL be `es-CL` and the sign-in title SHALL be the `es-CL` text of key `auth.signIn.title`

#### Scenario: Catalogues have the same keys
- **WHEN** `web/scripts/check-i18n.mjs` runs
- **THEN** it SHALL exit 0 only if `es-CL.json` and `en.json` have identical key sets

#### Scenario: Missing key in a template
- **WHEN** a template uses a key absent from the catalogues
- **THEN** `check-i18n` SHALL exit 1 and name the key and the file

#### Scenario: Literal text in a template
- **WHEN** a template contains the text `Save` outside an interpolation
- **THEN** `check-i18n` SHALL exit 1 and name the file and line

#### Scenario: Fallback
- **WHEN** a key is missing from `es-CL.json` but present in `en.json`
- **THEN** the English text SHALL be shown, and when absent from both the key itself SHALL be shown and one warning logged

#### Scenario: Interpolation
- **WHEN** `t('stores.list.count', {count: 3})` is called with the text `{count} locales`
- **THEN** the result SHALL be `3 locales`

### Requirement: Loading state, visible errors, disabled buttons
Every asynchronous operation SHALL show a loading state, every API error SHALL be shown to the user, and every
button that starts asynchronous work SHALL be disabled while the request is in flight.

#### Scenario: Loading
- **WHEN** a list request is pending
- **THEN** the page SHALL show a loading indicator with `aria-busy="true"` in place of the list and SHALL not show an empty-state message

#### Scenario: Visible error on a list
- **WHEN** a list request fails with 500
- **THEN** the section SHALL show the localised error text for server errors, the reference from `x-correlation-id` when present, and a Retry button, and SHALL not only log to the console

#### Scenario: Visible error on a form
- **WHEN** a create request fails with 409 `STORE_CODE_CONFLICT`
- **THEN** an inline alert near the submit button SHALL show the text of `errors.STORE_CODE_CONFLICT` and the form values SHALL stay

#### Scenario: Double submit
- **WHEN** the user clicks Create twice quickly
- **THEN** exactly one request SHALL be sent, the button SHALL be disabled with `aria-busy="true"` and a busy label until the answer, and SHALL be enabled again after an error

#### Scenario: Network failure
- **WHEN** a request fails with status 0
- **THEN** the message SHALL say the server could not be reached and offer Retry

#### Scenario: Error text comes from the code
- **WHEN** the API answers 422 `{ "message": "Fields not accepted: tenant_id", "code": "UNKNOWN_FIELD" }`
- **THEN** the user SHALL see the localised text of `errors.UNKNOWN_FIELD` with the field name `tenant_id` and not the English server sentence

#### Scenario: Unknown code
- **WHEN** the API answers a code that has no catalogue key
- **THEN** the generic text for the status class SHALL be shown with the code as a reference

### Requirement: Confirmation and concurrency
Destructive actions SHALL ask for confirmation, and updates SHALL send the version the user saw.

#### Scenario: Confirm close
- **WHEN** the user presses Close store for `S01`
- **THEN** a dialog SHALL name `S01`, state in words that a closed store cannot be reopened and its code is never reused, and offer Cancel and Close store

#### Scenario: Cancel sends nothing
- **WHEN** the user cancels the dialog
- **THEN** no request SHALL be sent

#### Scenario: Version conflict
- **WHEN** a rename answers 409 `VERSION_CONFLICT`
- **THEN** the dialog SHALL say the record was changed by someone else, offer Reload, and SHALL not retry on its own

### Requirement: Accessibility basics
The console SHALL be operable by keyboard, SHALL label every control, SHALL announce errors and SHALL not use
colour as the only signal.

#### Scenario: Labels and errors
- **WHEN** a form field is invalid
- **THEN** its input SHALL have a visible label bound by `for` and `id`, `aria-invalid="true"` and `aria-describedby` pointing at the error text, and the error SHALL be inside an `aria-live="polite"` region

#### Scenario: Keyboard
- **WHEN** a user tabs through any page
- **THEN** every interactive element SHALL be reachable in a logical order with a visible focus ring, and dialogs SHALL move focus in on open, trap it, close on Escape and return focus to the opener

#### Scenario: Page title and skip link
- **WHEN** a route is activated
- **THEN** the document title SHALL be the route's localised title, and a "skip to content" link SHALL be the first focusable element

#### Scenario: Automated accessibility pass
- **WHEN** the Playwright run executes axe on sign-in, stores, store detail and fleet pages
- **THEN** it SHALL report no serious or critical violation

#### Scenario: Reduced motion
- **WHEN** the system sets `prefers-reduced-motion: reduce`
- **THEN** transitions and spinners SHALL not animate beyond a static busy indicator

## ADDED Requirements

### Requirement: Content-Security-Policy and test artefacts without credentials
The page SHALL declare a Content-Security-Policy that allows scripts only from its own origin and connections only to its own origin, the API and the identity origins. Playwright traces and screenshots SHALL NOT be able to hold credentials.

#### Scenario: Policy present
- **WHEN** `index.html` of the production build is read
- **THEN** it SHALL contain a CSP with `default-src 'self'`, `script-src 'self'`, `object-src 'none'`, `base-uri 'self'` and no `unsafe-eval`, and `connect-src` SHALL name only `'self'` and the two configured origins

#### Scenario: Playwright keeps no credentials
- **WHEN** `playwright.config.ts` is read
- **THEN** `trace` SHALL be `off` and `screenshot` SHALL be `off`, and the PIN dialog and the sign-in form are checked by assertions instead of images
