# Capability: fleet-dashboard-real-nodes

`web/e2e/fleet/real-nodes.spec.ts`: the 2.11 acceptance test with traffic from real nodes. The tests are serial and share the run started by `beforeAll`. Texts are those of `web/src/assets/i18n/es-CL.json`. Timeouts are those of design D4.

## ADDED Requirements

### Requirement: Real nodes appear and the store is green
After the harness has started the nodes of `R01` (branch server and two terminals) and `R02` (one terminal), the dashboard SHALL list both stores, `R01` as `Operativa` with 3 of 3 nodes online and `R02` as `Operativa` with 1 of 1 online, and every node SHALL show a connectivity state: `S0` for the branch server and the two terminals of `R01`, `S4` for the terminal of `R02`.

#### Scenario: Both stores green with real heartbeats
- **WHEN** all nodes have run for 30 s and the dashboard is opened as the fleet administrator
- **THEN** `[data-store-row="R01"]` SHALL contain `Operativa`, `[data-store-row="R02"]` SHALL contain `Operativa`, and the API `counts.online` SHALL be 3 and 1

#### Scenario: Node states come from the nodes
- **WHEN** the detail of each store is read through the API
- **THEN** the nodes of `R01` SHALL report `connectivity_state` `S0` and the node of `R02` SHALL report `S4`, and the branch server node SHALL have `node_type` `branch_server`

#### Scenario: The data is the nodes' data
- **WHEN** the simulator driver of the baseline is not running
- **THEN** the API SHALL still list the 4 nodes, and each node's `feedCursor` seq SHALL be a number reported by the node, not a value written by the harness (the harness never calls a K9 route)

#### Scenario: The harness never speaks K9
- **WHEN** the CORS proxy and backend logs are checked for requests to `/k9/v1/*` that did not come from the gateway, the branch server or a terminal browser context
- **THEN** 0 such requests SHALL be found

### Requirement: A silent terminal turns the store amber
When one terminal of `R01` stops (its browser page closed, the context kept), the store SHALL turn amber with the reason `Un equipo no responde.` within 60 s, and the terminal SHALL read `Sin conexión` in the expanded row. When the page is reopened the terminal SHALL read `En línea` and the store `Operativa` within 45 s.

#### Scenario: Silent terminal
- **WHEN** terminal `T-02` of `R01` stops and the dashboard is open
- **THEN** within 60 s `[data-store-row="R01"]` SHALL contain `Atención` and `Un equipo no responde.`, the other two nodes SHALL stay `En línea`, and `R02` SHALL stay `Operativa`

#### Scenario: The row opens with the keyboard
- **WHEN** the amber row's toggle is focused and Enter is pressed
- **THEN** `aria-expanded` SHALL be `true` and `[data-node="T-02"]` SHALL contain `Sin conexión`

#### Scenario: Recovery
- **WHEN** the terminal page of `T-02` is reopened (same context, credential kept)
- **THEN** within 45 s `[data-node="T-02"]` SHALL contain `En línea` and `[data-store-row="R01"]` SHALL contain `Operativa`

#### Scenario: Accessibility holds with real data
- **WHEN** axe runs on the page in the amber state with tags `wcag2a`, `wcag2aa`, `wcag21a`, `wcag21aa`
- **THEN** it SHALL report 0 violations of impact `serious` or `critical`

### Requirement: A stopped branch server degrades the store
When the branch server of `R01` is stopped, the dashboard SHALL show the store as degraded within 90 s: the branch server node `Sin conexión`, the terminals still online (they fall back to a direct heartbeat) with state `S2`, and the reasons `Un equipo no responde.` and `La conectividad de un equipo está degradada.`. When the branch server is started again the store SHALL return to `Operativa` within 90 s.

#### Scenario: Branch down
- **WHEN** the branch server process is stopped
- **THEN** within 90 s `R01` SHALL show `Atención`, both reasons, the branch node `Sin conexión`, and both terminals `En línea` with `S2` in the API

#### Scenario: Branch back
- **WHEN** the branch server is started again with the same identity file
- **THEN** within 90 s `R01` SHALL show `Operativa` and the terminals SHALL report `S0` again

#### Scenario: Store dark
- **WHEN** both terminals and the branch server of `R01` are stopped together
- **THEN** within 60 s `R01` SHALL show `Crítica` and `Ningún equipo de la sucursal responde.`

### Requirement: A node behind the master is shown
After a master change that one terminal cannot apply (its page is frozen with `Debugger` or its pull is blocked by the proxy for 40 s), the store SHALL show the reason `Un equipo tiene versiones de precio atrasadas.` once the head is older than the grace of the tenant parameters, and the reason SHALL disappear after the terminal catches up.

#### Scenario: Behind then caught up
- **WHEN** the proxy blocks the K4 routes for the terminal of `R02` for 40 s while one master change happens
- **THEN** `R02` SHALL show `Atención` with the price-behind reason and, after the block is lifted, `Operativa` again within 45 s

### Requirement: Loading, error with retry and disabled buttons
With real data the dashboard SHALL show a loading state before the first rows, SHALL keep the old rows labelled `Datos antiguos` with the alert `No hay conexión con el servidor` when a refresh fails, SHALL recover with `Reintentar`, and SHALL disable the save button of the settings page during the request.

#### Scenario: Loading state
- **WHEN** the dashboard is opened with the list route delayed by 1,500 ms
- **THEN** a loading indicator SHALL be visible before the rows

#### Scenario: Failed refresh and retry
- **WHEN** the list route is aborted once, the user presses `Actualizar` and then `Reintentar` after the route is restored
- **THEN** `Datos antiguos` and the alert SHALL show, the old rows SHALL remain, and after retry `Datos antiguos` SHALL disappear

#### Scenario: Save disabled in flight
- **WHEN** the settings page saves with the request delayed by 1,500 ms
- **THEN** the `Guardar` button SHALL be disabled during the request and enabled after

### Requirement: Isolation of the tenants
The real nodes of the run belong to the tenant of `fleetAdmin`. A second tenant (`admin` of the baseline) SHALL not see them.

#### Scenario: Other tenant
- **WHEN** the other tenant's administrator lists the fleet
- **THEN** `R01` and `R02` SHALL not appear
