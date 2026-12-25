## ADDED Requirements

### Requirement: Terminal token copy and drift check
The terminal SHALL keep `apps/terminal/src/design-tokens.css` byte-identical to `CC_SUIT_SPECS/docs/design/design-tokens.css` and record its sha256 in `apps/terminal/design-tokens.sha256`. `scripts/check-design-tokens.mjs` SHALL fail when the copy differs from the record. It SHALL find the canonical file by walking up the parent folders of the repository root, and fail when the copy differs from that file. When no canonical file is found, it SHALL check the record alone and print a warning. It SHALL fail when a shadow, shadow-colour or type token of the copy is not registered in the `@theme inline` block of `styles.css`. `npm run verify:fast` SHALL run it.

#### Scenario: Copy matches
- **WHEN** the copy, the record and the canonical file have the same hash
- **THEN** the check exits 0 and prints `ok`

#### Scenario: Copy edited locally
- **WHEN** one declaration of the copy is changed and the record is not
- **THEN** the check exits 1 and names the copy and the record

#### Scenario: Canonical file found from a factory worktree
- **WHEN** the repository is checked out at `.factory-worktrees/<run>/<lane>/CC_SUIT_POS` and `CC_SUIT_SPECS` is a sibling of `.factory-worktrees`
- **THEN** the check finds the canonical file and compares the copy with it

#### Scenario: Canonical file absent
- **WHEN** no parent folder holds `CC_SUIT_SPECS/docs/design/design-tokens.css`
- **THEN** the check verifies the record only, prints a warning and exits 0 when the record matches

#### Scenario: Unregistered token
- **WHEN** `styles.css` does not list `--shadow-drawer` in `@theme inline`
- **THEN** the check exits 1 and names `--shadow-drawer`

### Requirement: Utilities read the token roles in both themes
`apps/terminal/src/styles.css` SHALL import the token copy and declare `@theme inline` with `--color-*: initial` and every colour role of the token file, the shadow tokens, the shadow colour, the type roles and the terminal scrim built from `--color-shadow`. The terminal SHALL render the light theme by default and the dark theme when the system reports `prefers-color-scheme: dark`. It SHALL set no `data-theme` attribute of its own.

#### Scenario: Every role registered
- **WHEN** the spec compares the colour roles of `design-tokens.css` with the `@theme inline` block
- **THEN** every role of the token file is registered, and no colour value in `styles.css` other than a `var(--color-...)` or a `color-mix` of one exists

#### Scenario: Dark follows the system
- **WHEN** the system colour scheme is dark and `<html>` has no `data-theme`
- **THEN** the dark block of the token file applies, and the `color-scheme` of the root is `dark`

#### Scenario: Android shell reports dark
- **WHEN** the Android activity of the terminal is inspected in the manifest and `styles.xml`
- **THEN** its theme is a DayNight theme, so the WebView reports the system setting

### Requirement: No hard-coded colour and no unregistered utility
No non-spec source under `apps/terminal/src/app` and no rule of `styles.css` outside the `@theme` block SHALL contain a hex, `rgb()`, `hsl()` or named colour literal, an arbitrary colour value, or a colour utility whose name is not a registered role. A static spec SHALL enforce this over every file. After the closing task, the legacy alias names of the migration SHALL also be rejected.

#### Scenario: Literal colour rejected
- **WHEN** a template contains `bg-[#ffffff]` or a component contains `'#1d4ed8'`
- **THEN** the design spec fails and names the file and the literal

#### Scenario: Undefined utility rejected
- **WHEN** a template uses `text-ink-muted` and no role or alias of that name is registered
- **THEN** the design spec fails and names the file and the class

#### Scenario: Size and layout utilities allowed
- **WHEN** a template uses `text-sm`, `text-right`, `border-2` and `border-b`
- **THEN** the design spec reports no violation for them

#### Scenario: Aliases gone after closing
- **WHEN** the closing task has removed the aliases and a template still uses `border-line`
- **THEN** the design spec fails and names the file and the class

### Requirement: Self-hosted Inter
The terminal SHALL load Inter from its own origin (`/fonts/inter-latin-wght-normal.woff2`, the same file as TENANT_ADMIN) with `font-display: swap`, and fall back to `system-ui`. It SHALL make no third-party request and keep the Content-Security-Policy `font-src 'self'` unchanged. The font file SHALL be part of the web build output and of the Android assets.

#### Scenario: Font in the build
- **WHEN** `npm run terminal:build` completes
- **THEN** `fonts/inter-latin-wght-normal.woff2` is in the browser output, `styles.css` declares the `@font-face` with that local URL, and `index.html` has the same `font-src 'self'`

#### Scenario: Offline start
- **WHEN** the terminal starts with no network
- **THEN** no font request leaves the device, and the text renders in Inter once the local file has loaded, or in `system-ui` until then

### Requirement: Contrast computed from the tokens
A spec SHALL parse the token copy and assert, in the light and the dark theme, that:
- each text pair the terminal uses is 4.5:1 or more;
- each control edge and the focus ring is 3:1 or more against every surface it sits on;
- each role allowed in the customer zone is 7:1 or more against the customer-zone surfaces.

#### Scenario: Terminal pairs pass
- **WHEN** the contrast spec runs on the current token copy
- **THEN** every listed pair meets its minimum in both themes

#### Scenario: Customer zone pairs at 7:1
- **WHEN** the contrast spec checks `on-surface`, `on-surface-variant` and `primary` on `surface`, `surface-container-lowest` and `surface-container`
- **THEN** each ratio is 7 or more in the light and the dark theme

#### Scenario: A weaker token fails
- **WHEN** a copy of the token text with `--color-outline` set to the value of `--color-outline-variant` is given to the spec helper
- **THEN** the helper reports the control-edge pair below 3:1

### Requirement: Bundle budget kept
The terminal build after this change SHALL show no new budget warning, SHALL keep the initial total under the 500 kB warning of `angular.json`, and SHALL add no component `styles` block. The final report SHALL record the initial total, the styles file and the font asset before and after.

#### Scenario: Sizes recorded
- **WHEN** the closing task runs `npm run terminal:build`
- **THEN** the report shows the before and after sizes, the build output has no budget warning, and no component declares `styles` or `styleUrl`
