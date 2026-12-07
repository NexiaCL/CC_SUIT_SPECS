# Capability: sync-status-display

The `STATUS_SLOT` chip, the summary page, the providers, the i18n catalogues and the accessibility rules of the `sync-status` feature. `apps/terminal/src/app/features/sync-status/`. Design D12. Angular component tests run with the Angular test builder (Vitest), a fake `SyncUpHandle` and the real es-CL and en catalogues.

## ADDED Requirements

### Requirement: The status chip in the status bar
A component registered in `STATUS_SLOT` SHALL show, for each of `OK`, `BEHIND`, `BLOCKED` and `UPDATE_REQUIRED`, an icon and a text (never colour alone), the queue depth, and, when the oldest entry is at least 60 s old, its age as text (seconds under 60, minutes under 3,600, hours under 86,400, else days, rounded down). When the quarantined count is above 0 it SHALL show it as a second item. The element SHALL have `role="status"` and `aria-live="polite"`, and its live text SHALL change only when the state changes, not when the depth or age changes. It SHALL be a link to `/sync-status` that is reachable by keyboard with a visible focus indicator, and contrast of text and icon against the bar SHALL be at least 4.5:1.

#### Scenario: Four states
- **WHEN** the fake handle emits each of the four states
- **THEN** the component SHALL render the text of `sync.status.state.<STATE>` in the active language and an icon with an accessible name, and the rendered text SHALL differ between the four states

#### Scenario: Depth and age
- **WHEN** the status has `depth` 8 and `oldestAgeSeconds` 90
- **THEN** the chip SHALL show 8 and "1 min" (es-CL: "1 min"; en: "1 min")

#### Scenario: Age hidden when young
- **WHEN** `oldestAgeSeconds` is 59
- **THEN** no age text SHALL be shown

#### Scenario: Announcement on change only
- **WHEN** the depth changes from 8 to 9 with the state `OK`, then the state changes to `BEHIND`
- **THEN** the live region text SHALL not change on the first update and SHALL change once on the second

#### Scenario: Quarantine item
- **WHEN** `quarantined` is 2
- **THEN** a second item with the count 2 and the text of `sync.status.quarantined` SHALL be visible and SHALL link to `/sync-status/quarantine`

#### Scenario: Keyboard
- **WHEN** the user tabs to the chip and presses Enter
- **THEN** the router SHALL navigate to `/sync-status`, and the chip SHALL show a focus ring that has at least 3:1 contrast

#### Scenario: Accessibility audit
- **WHEN** axe runs over the chip in the four states and in both languages
- **THEN** it SHALL report 0 violations

#### Scenario: Isolated failure
- **WHEN** the component throws during render
- **THEN** the status bar SHALL still render the other slots (E3 boundary)

### Requirement: The summary page
The route `sync-status` SHALL show the state and each reason in words, the depth, the oldest age, the awaiting-cloud count, the quarantined count with a link to `/sync-status/quarantine`, the last success time (or `sync.status.neverSucceeded` when none in this session), the target (branch server, cloud server or none) and the time of the last update. For `BLOCKED` and `BEHIND` it SHALL show a "try again now" button that calls `drainOnce({manual: true})`, disables itself and shows `sync.status.working` while the call runs, and shows `sync.status.loadError` when the cycle ends in a failure. For `UPDATE_REQUIRED` it SHALL show `sync.status.updateRequiredHelp` and no button. The page SHALL be readable by every operator and SHALL show no entry body, key or operator data.

#### Scenario: Blocked page
- **WHEN** the state is `BLOCKED` with reason `DEFECT`
- **THEN** the page SHALL show the state text, the reason text `sync.status.reason.DEFECT`, `sync.status.blockedHelp` and an enabled button

#### Scenario: Button disabled while working
- **WHEN** the button is pressed and the fake `drainOnce` has not resolved
- **THEN** the button SHALL be disabled, show `sync.status.working`, and a second press SHALL not call `drainOnce` again

#### Scenario: Failed retry shows an error
- **WHEN** `drainOnce` resolves `BACKOFF`
- **THEN** `sync.status.loadError` SHALL be visible with the button enabled again

#### Scenario: Update required has no button
- **WHEN** the state is `UPDATE_REQUIRED`
- **THEN** the button SHALL be absent and the help text present

#### Scenario: Never succeeded
- **WHEN** `lastSuccessAt` is null
- **THEN** the page SHALL show `sync.status.neverSucceeded`

#### Scenario: Cashier can read it
- **WHEN** the operator context holds only the role `cashier`
- **THEN** the page SHALL render completely, and the link to the quarantine list SHALL be present

### Requirement: Providers start and stop the client
`sync-status.providers.ts` SHALL build the dependencies from the E4 tokens (`LOCAL_STORE`, `CLOCK_PORT`, `SECURE_RANDOM_PORT`), the P04 tokens (`DEVICE_AUTH`, `HTTP_FETCH`), `fetchBranch = createLanFetch({deviceAuth, baseFetch})` and `fetchCloud = createCloudFetch({deviceAuth, baseFetch})`, bind `sequenceRecovery` to P01 `recoverSequenceFloor`, start the client once at app start, register the chip on `STATUS_SLOT` (`multi: true`), and stop the client when the injector is destroyed. `endpoints` SHALL read `branchServerBaseUrl` and `cloudSyncBaseUrl` from `TerminalConfig` through `loadTerminalConfig` of P04 (key `cc-suit.terminal-config`, amendment A-27); a configuration that `loadTerminalConfig` refuses (`CONFIG_URL_INVALID`, `CONFIG_MEMBER_MISSING`, `CONFIG_MEMBER_UNKNOWN`) or that is absent in a production build SHALL give the status reason `CONFIG` and no request. The feature SHALL define no storage key of its own. `identity` SHALL read the device credential record. The feature SHALL NOT provide `LOCAL_STORE` or `DEVICE_AUTH`.

#### Scenario: Started once
- **WHEN** the root injector is created twice in a test with fakes
- **THEN** each injector SHALL start exactly one client

#### Scenario: Stopped on destroy
- **WHEN** the injector is destroyed
- **THEN** `stop()` SHALL have been called and no timer SHALL remain

#### Scenario: Waiting for enrolment
- **WHEN** the credential record is null at start and is written 30 s later
- **THEN** no request SHALL be sent before it exists and the first upload cycle SHALL run within 5.5 s after

#### Scenario: Config read from TerminalConfig
- **WHEN** the stored `TerminalConfig` has `branchServerBaseUrl` `https://branch.local` and `cloudSyncBaseUrl` `https://sync.example.com`, then only `cloudSyncBaseUrl` with `branchServerBaseUrl` null, then `http://127.0.0.1:8787` as `cloudSyncBaseUrl`
- **THEN** `endpoints()` SHALL return both URLs, then `branchBaseUrl` null with the cloud URL, then the loopback URL, each read at the start of a cycle

#### Scenario: Config refused
- **WHEN** `loadTerminalConfig` throws `CONFIG_URL_INVALID` (for example `http://example.com` as `cloudSyncBaseUrl`) or `CONFIG_MEMBER_MISSING`
- **THEN** the status SHALL be `BLOCKED` with reason `CONFIG`, no request SHALL be sent and the queue SHALL be unchanged

#### Scenario: Slot registration
- **WHEN** the providers array is inspected
- **THEN** it SHALL contain one `STATUS_SLOT` provider with `multi: true` whose entry has the member names of the E3 `StatusSlot` type

#### Scenario: No second configuration key
- **WHEN** a static test greps `packages/sync-core/src/client/**` and `apps/terminal/src/app/features/sync-status/**`
- **THEN** the string `cc-suit.sync-config` SHALL not appear and no code of the feature SHALL write to the WebView storage

### Requirement: Catalogues
`es-CL.json` and `en.json` SHALL hold the same 71 leaf keys under the top-level key `sync` listed in design D12, sorted, with no other top-level key edited by this change. Every key SHALL have a non-empty text in both languages, plural and number text SHALL use placeholders `{n}` and `{time}`, and `npm run check:i18n` SHALL pass.

#### Scenario: Same key sets
- **WHEN** the leaf key sets under `sync` of both files are compared
- **THEN** they SHALL be equal and have 71 members

#### Scenario: Every key used exists
- **WHEN** the templates of the feature are scanned for `sync.` keys
- **THEN** every key SHALL exist in both files and every key in the files SHALL be used by a template, a pure function or a test fixture of the feature

#### Scenario: Missing key fails the check
- **WHEN** a temporary copy of `en.json` lacks `sync.quarantine.close`
- **THEN** `npm run check:i18n` on that copy SHALL fail naming the key

#### Scenario: Lane key ownership
- **WHEN** `check-lane-ownership.mjs L9` compares the catalogues with the wave base
- **THEN** the only top-level keys changed by this change SHALL be `sync` (the keys `operator` and `fleet` belong to the same lane but to P06 and P18)

#### Scenario: Language switch
- **WHEN** the language changes from es-CL to en while the page is open
- **THEN** all texts SHALL change without a reload and the live region SHALL not announce again
