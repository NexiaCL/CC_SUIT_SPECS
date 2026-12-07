# Capability: replica-status-and-wiring

`apps/terminal/src/app/features/replica-status`. Status service, status bar slot, strings, store binding. Design D7 and D8. Vitest through `ng test`.

## ADDED Requirements

### Requirement: Status service
`ReplicaStatusService` SHALL expose signals `status`, `level`, `ageSeconds`, `behind`, `canSell`, `updateRequired`, `lastOutcome`, and `refresh()`, SHALL read the client from the token `REPLICA_CLIENT`, and SHALL work without a provider (level `NEVER_SYNCED`, `canSell` false, no throw).

#### Scenario: No client provided
- **WHEN** the service is created with no `REPLICA_CLIENT` provider
- **THEN** `level()` SHALL be `NEVER_SYNCED` and `canSell()` SHALL be false

#### Scenario: Applied event refreshes
- **WHEN** the fake client calls `onApplied`
- **THEN** the signals SHALL update within the same change-detection cycle

#### Scenario: Retry button
- **WHEN** the user presses retry after a `TRANSIENT` outcome
- **THEN** the service SHALL call `requestSync()` once and the button SHALL be disabled until it resolves

### Requirement: Status bar slot
The feature SHALL register a component on `STATUS_SLOT` that shows an icon, a text and the age for the level, with `role="status"` and `aria-live="polite"`, and never colour alone.

#### Scenario: Four levels
- **WHEN** the component renders `FRESH`, `WARN`, `BLOCK` and `NEVER_SYNCED`
- **THEN** each SHALL show a distinct text from `replica.status.*` and a distinct icon

#### Scenario: Age text
- **WHEN** the age is 30 s, 90 s, 7,200 s and 200,000 s
- **THEN** the texts SHALL be "just now", "1 minute", "2 hours" and "2 days" in `en`

#### Scenario: Update required
- **WHEN** `updateRequired` is true at level `FRESH`
- **THEN** a second line from `replica.status.updateRequired` SHALL show and the age SHALL still show

#### Scenario: Loading state
- **WHEN** the first sync runs with level `NEVER_SYNCED`
- **THEN** the slot SHALL show the loading text and no error

#### Scenario: Failure with retry
- **WHEN** the last outcome is `TRANSPORT_ERROR`
- **THEN** a visible error text and an enabled retry button SHALL show

#### Scenario: A failing slot is isolated
- **WHEN** this component throws during render
- **THEN** the shell's error marker SHALL show and the other slots SHALL still render (shell behaviour of E3, checked here with the real component)

### Requirement: Strings in both catalogues
Every `replica.*` key used by the feature SHALL exist in `es-CL.json` and `en.json` and `npm run check:i18n` SHALL exit 0. Only the top-level key `replica` SHALL change in the two files.

#### Scenario: Keys
- **WHEN** `check:i18n` runs
- **THEN** it SHALL exit 0 and the lane check for L2 SHALL accept the diff of both catalogues

### Requirement: The store binding
`replica-status.providers.ts` SHALL provide `LOCAL_STORE` through `provideTerminalLocalStore()`: the SQLite store with the production encryption policy on a native Capacitor platform, the in-memory fake otherwise.

#### Scenario: Browser
- **WHEN** the fake Capacitor object reports a non-native platform
- **THEN** `LOCAL_STORE` SHALL resolve to an object whose `isFake()` is true

#### Scenario: Native
- **WHEN** it reports a native platform and the fake plugin and key store are provided
- **THEN** `LOCAL_STORE` SHALL resolve to a store whose `encryptionStatus().enabled` is true

#### Scenario: Native without encryption
- **WHEN** the native driver reports encryption disabled
- **THEN** opening SHALL fail with `ENCRYPTION_REQUIRED` and the app SHALL show the start-up error and not fall back to the fake
