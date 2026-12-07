# Capability: terminal-connectivity-status-ui

The `fleet-heartbeat` Angular feature: providers, adapters and the status-bar chip. Design D7. Vitest with the Angular test builder; Playwright written, run in wave 6.

## ADDED Requirements

### Requirement: Providers start and stop the client
`fleet-heartbeat.providers.ts` SHALL be merged by `core/providers.ts`, SHALL build the client from the ports once the identity is available, SHALL start it, and SHALL stop it when the credential is cleared. No other file of `core/` SHALL be edited.

#### Scenario: Start after enrolment
- **WHEN** the identity becomes available
- **THEN** the client SHALL start exactly once, and a second identity event with the same ids SHALL not start a second client

#### Scenario: Stop on revocation
- **WHEN** the credential is cleared
- **THEN** the client SHALL stop and the chip SHALL show S5 or S3 according to the mode

#### Scenario: Lane files only
- **WHEN** `scripts/check-lane-ownership.mjs L9` runs
- **THEN** it SHALL pass with edits only under `features/fleet-heartbeat/`, `packages/sync-core/src/hint/` and the `fleet.*` i18n keys

### Requirement: Status chip
A component registered in `STATUS_SLOT` SHALL show for each of S0 to S5 an icon and a text (never colour alone), SHALL use `role="status"` with `aria-live="polite"` and announce only on a change of state, SHALL show a visible `fleet.updateRequired` badge when `updateRequired` is true, and SHALL show the seconds since the last contact. It SHALL have no click action and SHALL not take focus.

#### Scenario: Six states render distinct texts
- **WHEN** the service emits S0 to S5 in turn
- **THEN** the chip SHALL render 6 distinct text values in es-CL (S1 `Sin conexión a la nube`, S2 `Sin servidor de la tienda`, S3 and S5 `Sin conexión`, S4 `En línea (sin servidor de tienda)`, S0 `En línea`; S3 and S5 may share text) and an icon element for each, and the same keys in English

#### Scenario: Announcement on change only
- **WHEN** the state stays S0 for 5 emissions and then changes to S2
- **THEN** the live region SHALL change once

#### Scenario: Update required badge
- **WHEN** `updateRequired` becomes true
- **THEN** the badge text `Actualización requerida` SHALL be visible next to the state

#### Scenario: Last contact text
- **WHEN** the last contact was 12 s ago
- **THEN** the chip SHALL show 12 seconds in the active language

#### Scenario: Accessibility
- **WHEN** the axe check runs on the status bar with the chip in each state
- **THEN** it SHALL report 0 violations, and the colour contrast of each state's text against its background SHALL be at least 4.5:1

### Requirement: Catalogue keys
`es-CL.json` and `en.json` SHALL hold the same 10 keys under `fleet`: `state.S0` to `state.S5`, `updateRequired`, `lastContact`, `chip.label` and `config.error`, sorted, and `npm run check:i18n` SHALL pass.

#### Scenario: Parity
- **WHEN** `check:i18n` runs
- **THEN** it SHALL pass, and a temporary copy with one key missing in `en.json` SHALL fail it naming the key

### Requirement: Adapters
The feature SHALL provide a fetch adapter for `Http`, a native adapter for Capacitor, and a browser `WebSocket` adapter for `CloudSocketFactory` that passes subprotocols as given and never appends the token to the URL.

#### Scenario: Socket adapter
- **WHEN** the adapter opens a socket with `['k9.v1', 'bearer.abc']` (fake `WebSocket` class)
- **THEN** the constructor SHALL receive the URL unchanged and that list

#### Scenario: HTTP adapter timeout
- **WHEN** a request exceeds `timeoutMs` 30,000 on the fake clock
- **THEN** the adapter SHALL abort it and return a timeout failure

### Requirement: Playwright specs written for wave 6
`apps/terminal/src/app/features/fleet-heartbeat/e2e/fleet-heartbeat.spec.ts` SHALL be written (not run in this lane) with a fake LAN server and a fake cloud: the chip shows S0, then S2 when the LAN server stops, then S0 again; the config error text appears for an interval of 9 in LAN mode; and the page has no console error.

#### Scenario: Spec file exists and is listed
- **WHEN** the lane check runs
- **THEN** the file SHALL exist under the lane's owned feature folder (`features/fleet-heartbeat/e2e/`), be listed in the report with the planned wave 6 run, and use `trace: 'off'`
