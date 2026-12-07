# Capability: fleet-dashboard-ui

**Moved here from `pos-tenant-admin-fleet-dashboard`**, where it was specified and not built. That change now
points to this one. The requirements keep the acceptance criteria of the original and add the panel layout, the
signing level, the price sequence behind, and the refresh rules requested in round 5 and round 6. The backend
routes are those of `pos-tenant-admin-fleet-dashboard` (`/v1/fleet/*`). Applying this capability needs those
routes on `main` (task group gate).

## ADDED Requirements

### Requirement: Stores with a status indicator and terminals underneath
The dashboard SHALL list the tenant's stores, each with a green, amber, red or grey indicator and its status word,
and SHALL show the terminals of a store underneath when the store is opened.

#### Scenario: Four stores, four states
- **WHEN** the API returns `S01` green, `S02` amber, `S03` red and `S04` grey
- **THEN** four rows SHALL show a dot and shape (circle, triangle, octagon, dash), the word in `es-CL`, the counts of expected, online and offline nodes, and the reasons as readable text

#### Scenario: Indicator is not colour only
- **WHEN** a store is amber
- **THEN** the row SHALL show the word and an icon in addition to the colour, and the reasons in text, and the accessible name SHALL read the store name, the status word and the reasons

#### Scenario: Open a store
- **WHEN** the user opens `S01`
- **THEN** `GET /v1/fleet/stores/{storeId}` SHALL be called once, and the panel SHALL list the branch server `B-01` and the 6 terminals `T-01` to `T-06` ordered by code with liveness, last seen, connectivity state, signing level, versions behind and queue depth

#### Scenario: Not every store is loaded at once
- **WHEN** the tenant has 120 stores
- **THEN** the page SHALL make one list request per refresh and one detail request per opened store, and not 120 detail requests

#### Scenario: Reason codes
- **WHEN** a store has reasons `NODE_OFFLINE` and `SIGNING_N1`
- **THEN** both SHALL be shown as localised sentences, and a code that has no text key SHALL be shown as its code with a generic sentence and not dropped

### Requirement: Price sequence behind
Each terminal and each store SHALL show how many feed versions it is behind.

#### Scenario: Two behind
- **WHEN** a terminal has `seq_behind` 2
- **THEN** the row SHALL show "2 behind" and be highlighted, and a terminal with `seq_behind` 0 SHALL show "up to date"

#### Scenario: Store summary
- **WHEN** the largest `seq_behind` of a store is 5
- **THEN** the store row SHALL show "up to 5 behind"

#### Scenario: Unknown head
- **WHEN** the response carries the note `HEAD_UNKNOWN`
- **THEN** the page SHALL show that versions cannot be compared now and SHALL not show "up to date"

#### Scenario: Stale head notice
- **WHEN** the response carries `head_stale` true with an age of 140 seconds
- **THEN** the page SHALL show a notice that versions may be out of date and the age "2 min"

### Requirement: Signing level
Each node SHALL show its signing level N0, N1 or N2 with an explanation.

#### Scenario: Badge with text
- **WHEN** a terminal reports `N1`
- **THEN** the row SHALL show a badge `N1` and, on focus or hover, a text explaining the level, reachable by keyboard

#### Scenario: Worst level per store
- **WHEN** one terminal reports `N2` and the others `N0`
- **THEN** the store row SHALL show `N2` as the worst level

### Requirement: Last seen
Each node SHALL show when it was last heard.

#### Scenario: Relative age
- **WHEN** a node was last heard 95 seconds before `as_of`
- **THEN** the row SHALL show "1 min ago" in the active locale, the exact time in a `title` and in visually hidden text

#### Scenario: Never seen
- **WHEN** an enrolled terminal has liveness `never_seen` and `last_seen_at` null
- **THEN** the row SHALL show "never seen" and no state fields

### Requirement: Loading state
Every request SHALL show a loading state and the page SHALL not appear empty while loading.

#### Scenario: First load
- **WHEN** the page opens and the list request is pending
- **THEN** a loading indicator SHALL be visible in place of the list

#### Scenario: Refresh button
- **WHEN** the user presses Refresh
- **THEN** the button SHALL be disabled and busy until the answer arrives, and the previous data SHALL stay visible

### Requirement: Visible errors
An API failure SHALL be shown with a message and a retry action, never only in the console.

#### Scenario: Server error keeps old data
- **WHEN** a refresh returns 500 after a successful load
- **THEN** the page SHALL show an error with Retry, keep the earlier data labelled "old" with its `as_of`, and SHALL not blank the list

#### Scenario: Forbidden or expired session
- **WHEN** the request returns 401 after a failed refresh, or 403
- **THEN** the page SHALL show the sign-in or permission guidance and not an empty list

#### Scenario: Backoff
- **WHEN** three automatic refreshes fail in a row
- **THEN** the next attempts SHALL wait 30, 60 and 120 seconds, never more than 300, and the interval SHALL return to normal after one success

### Requirement: Empty and grey states
The dashboard SHALL explain a tenant with no store and a store with no node.

#### Scenario: No stores
- **WHEN** the tenant has no store
- **THEN** the page SHALL explain it and link to the store list

#### Scenario: Grey store
- **WHEN** a store is grey with reason `NO_NODES`
- **THEN** the row SHALL say that no terminal is enrolled yet and link to the terminal list of that store

### Requirement: Automatic refresh
The dashboard SHALL refresh on a bounded interval and on demand, and SHALL show the time of the data.

#### Scenario: Interval
- **WHEN** the page stays open with `fleetRefreshSeconds` 30
- **THEN** it SHALL refresh every 30 seconds, never more often than 10 seconds and never more often than the heartbeat interval the settings report

#### Scenario: Paused when hidden
- **WHEN** the tab becomes hidden
- **THEN** no request SHALL start, and when it becomes visible again one refresh SHALL start at once

#### Scenario: No overlap
- **WHEN** a refresh is still pending when the next tick fires
- **THEN** the tick SHALL be skipped

#### Scenario: Stops on leave
- **WHEN** the user leaves the page
- **THEN** the timer SHALL be cleared and no further request SHALL be made

#### Scenario: As of
- **WHEN** the list is shown
- **THEN** the page SHALL display the `as_of` time in local time and "updating" while a refresh is pending

### Requirement: Settings control
A `tenant_admin` SHALL see and change the thresholds, with validation and a disabled button while saving.

#### Scenario: Save disabled while saving
- **WHEN** the user saves the settings
- **THEN** the Save button SHALL be disabled during the request and the result SHALL be shown

#### Scenario: Invalid value
- **WHEN** the user enters N 15 with heartbeat interval 10
- **THEN** the form SHALL show the validation message of the API (422 `VALIDATION_FAILED`) next to the field, and keep the typed value

#### Scenario: Read-only user
- **WHEN** the user has no `tenant_admin` role
- **THEN** the settings SHALL be shown read-only without a Save button

### Requirement: Accessibility and responsiveness
The dashboard SHALL be operable by keyboard, SHALL expose status as text and SHALL stay usable at tablet width.

#### Scenario: Keyboard
- **WHEN** the user tabs through the list
- **THEN** every store row SHALL be focusable and open with Enter or Space, and the terminals panel SHALL be reachable next

#### Scenario: Screen reader text
- **WHEN** a screen reader reads a store row
- **THEN** it SHALL read the store name, the status word and the reasons

#### Scenario: Tablet width
- **WHEN** the viewport is 768 px wide
- **THEN** the store and terminal columns SHALL remain readable without horizontal scrolling of the page, and the terminals SHALL stack as cards if needed
