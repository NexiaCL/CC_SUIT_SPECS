## ADDED Requirements

### Requirement: The section exists only for a customer with a POS service
The console SHALL show the sidebar entry "Operadores" and serve the routes `/operators` and `/operators/roles` only when `config.json` holds a valid `posSyncBaseUrl`. Without it, the entry SHALL NOT be rendered and a visit to those routes SHALL go to `/stores`.

#### Scenario: Customer with the service
- **WHEN** `config.json` holds `"posSyncBaseUrl": "https://pos.dealer.nexia.cl"` and a tenant administrator is signed in
- **THEN** the sidebar shows "Operadores" and `/operators` renders the list

#### Scenario: Customer without the service
- **WHEN** `config.json` has no `posSyncBaseUrl`
- **THEN** the sidebar has no "Operadores" entry, and opening `/operators` lands on `/stores`

### Requirement: The list of operators
The list SHALL show, for each operator, the display name, the roles, the stores (the names of up to three and a count beyond that, or the words "Todas las tiendas" when the scope is empty) and its state, active or inactive. It SHALL offer the filter all, active, inactive, load 50 per page with a "Cargar más" action while the service gives a next cursor, and an empty state that points to creating the first role when the customer has no role. It SHALL never show a PIN or a verifier.

#### Scenario: First page and more
- **WHEN** the customer has 120 operators
- **THEN** the screen shows 50, "Cargar más" adds 50 and then 20, and the action disappears at the end

#### Scenario: Inactive operators
- **WHEN** the filter is "Inactivos"
- **THEN** only operators with `active` false are shown, each with the badge "Inactivo"

#### Scenario: No role yet
- **WHEN** the customer has no role and no operator
- **THEN** the list shows an empty state with the action "Crear roles base" and the "Nuevo operador" action is disabled with the reason

### Requirement: Creating an operator
The create dialog SHALL ask for the display name (1 to 64 characters after trimming), one to eight roles chosen from the existing roles, the stores (empty means every store), the PIN with its confirmation, and optionally a supervisor PIN with its confirmation. It SHALL check before sending that the PIN has 4 to 8 digits, is not the same digit repeated, is not a straight ascending or descending run, that both fields match, and that the supervisor PIN differs from the PIN; it SHALL send `POST /pos/v1/operators`, and on 201 close, show a notice that names the operator and reload the list.

#### Scenario: Created
- **WHEN** the administrator fills a valid form and sends it
- **THEN** one `POST /pos/v1/operators` is sent with `displayName`, `roles`, `storeIds` and `pin`, the dialog closes and the new operator is in the list

#### Scenario: Weak PIN
- **WHEN** the PIN is `1111` or `123456`
- **THEN** the form refuses it with a message of the rule and sends nothing

#### Scenario: The service refuses the PIN
- **WHEN** the service answers 400 `PIN_REJECTED` with the reason `RUN`
- **THEN** the dialog stays open and shows the text of that reason in the language of the console, never the service's own message

#### Scenario: Limit reached
- **WHEN** the service answers 409 `OPERATOR_LIMIT_REACHED`
- **THEN** the dialog shows that the customer reached its limit of operators

### Requirement: Editing an operator uses its version
The edit dialog SHALL change the display name, the roles and the stores with `PATCH /pos/v1/operators/{operatorId}` and the `If-Match` of the version it read. On 412 it SHALL keep what the user typed, reload the operator, and say that someone else changed it.

#### Scenario: Edited
- **WHEN** the administrator changes the roles of an operator and saves
- **THEN** one PATCH is sent with `If-Match` equal to the `ETag` of the last read, and the list shows the new roles

#### Scenario: Concurrent change
- **WHEN** the service answers 412 `VERSION_CONFLICT`
- **THEN** the dialog shows the conflict notice, holds the typed values and shows the reloaded current ones for comparison

### Requirement: Resetting a PIN
The reset dialog SHALL set a new PIN and, optionally, a new supervisor PIN, or remove the supervisor PIN, with `POST /pos/v1/operators/{operatorId}/pin`, under the same rules and the same handling as creation. On 204 it SHALL close and show a notice that the terminals receive the change at their next download.

#### Scenario: PIN reset
- **WHEN** a valid new PIN is confirmed
- **THEN** the request has `{ "pin": ... }` only, the answer 204 closes the dialog and no value of the PIN remains anywhere in the page state

### Requirement: Deactivating and reactivating
Deactivation and reactivation SHALL ask for confirmation naming the operator, call `POST .../deactivation` or `POST .../reactivation`, and refresh the row. The confirmation of a deactivation SHALL say that the operator cannot sign in on a terminal once the terminal downloads the change.

#### Scenario: Deactivate
- **WHEN** the administrator confirms the deactivation of an active operator
- **THEN** the service is called once and the row shows "Inactivo"

#### Scenario: Already inactive
- **WHEN** the operator is already inactive on the service and the call answers 200
- **THEN** the row still shows "Inactivo" and no error is shown

### Requirement: Roles
The roles page SHALL list the roles with their permissions count and limits, and let the administrator create or edit a role: the id on creation only (`^[a-z][a-z0-9_]{1,31}$`), the permissions chosen from the closed list of 15 names of the POS, and the five limits as non-negative decimal numbers. It SHALL use `PUT /pos/v1/roles/{roleId}`, offer "Crear roles base" for `cashier`, `supervisor` and `manager` with the default numbers and say that they are initial values to review, and say that two administrators editing the same role at the same time overwrite each other.

#### Scenario: A role is saved
- **WHEN** the administrator saves the role `cashier` with permissions and limits
- **THEN** one PUT is sent with `permissions` as a list and `limits` with the five names and decimal strings as values

#### Scenario: Bad limit
- **WHEN** a limit holds `-5` or `abc`
- **THEN** the field shows its error and nothing is sent

#### Scenario: Base roles
- **WHEN** the administrator uses "Crear roles base"
- **THEN** three PUT are sent for `cashier`, `supervisor` and `manager`, and the list shows the three roles

### Requirement: Snapshot lifetime
The roles page SHALL show the lifetime of the offline credentials (`snapshotTtlHours`, default 72) and let the administrator change it to an integer from 1 to 720 hours with `PUT /pos/v1/settings`, explaining that a terminal without connection stops starting sales when it expires.

#### Scenario: Out of range
- **WHEN** the value is 0, 721 or 72.5
- **THEN** the field refuses it and nothing is sent

### Requirement: The PIN is not kept
The console SHALL hold a PIN only in the form control of the open dialog. No component outside the dialog, no service, no storage (`localStorage`, `sessionStorage`, cookies), no URL, no toast, no console log and no error report SHALL receive it, and the control SHALL be cleared when the request ends or the dialog closes.

#### Scenario: Dialog closed
- **WHEN** the create or reset dialog closes, by success, error or cancel
- **THEN** the controls of the PIN are empty and no emitted event, signal of the page or request log holds the value

### Requirement: The token goes only to the configured services
The console SHALL send the access token to the origin of `posSyncBaseUrl` for the calls of this section and to no other origin it did not already send it to. On a 401 it SHALL ask for one refresh, repeat the request once with the new token and otherwise end the session as it does for its own API.

#### Scenario: Token on the service call
- **WHEN** the list is requested
- **THEN** the request to `https://pos.dealer.nexia.cl/pos/v1/operators` carries `Authorization: Bearer <access token>`

#### Scenario: Expired token
- **WHEN** the service answers 401 and the refresh works
- **THEN** the request is repeated once with the new token and the screen shows the result

#### Scenario: Refresh fails
- **WHEN** the service answers 401 and the refresh fails
- **THEN** the session ends and the console goes to sign-in

### Requirement: Failures are explained in the language of the console
Every failure SHALL be shown with a text of the console in the selected language, from a closed set of codes (`VALIDATION_FAILED`, `PIN_REJECTED`, `ROLE_UNKNOWN`, `LIMIT_NAME_UNKNOWN`, `OPERATOR_NOT_FOUND`, `VERSION_CONFLICT`, `OPERATOR_LIMIT_REACHED`, `FORBIDDEN`, `UNAUTHENTICATED`, unavailable). A network error, a CORS or CSP block and a 5xx SHALL show an "unavailable" panel with the address of the service and a retry action. No text of the service SHALL be shown as it arrives.

#### Scenario: Service down
- **WHEN** the list request fails with a network error
- **THEN** the panel says that the POS service cannot be reached, shows `pos.dealer.nexia.cl` and offers "Reintentar"

#### Scenario: No permission
- **WHEN** the service answers 403
- **THEN** the screen says that the user has no permission to manage operators

### Requirement: Languages and accessibility
All texts SHALL exist in `es-CL` and `en`. Every field SHALL have a label, errors SHALL be tied to their field and announced, dialogs SHALL trap and return focus and close with Escape, the list SHALL be a table with headers, and actions SHALL be reachable by keyboard.

#### Scenario: Both languages
- **WHEN** the i18n check runs
- **THEN** every key used by the section exists in both language files

#### Scenario: Keyboard
- **WHEN** a dialog opens
- **THEN** the focus goes to its first field, Tab stays inside it, and Escape closes it and returns the focus to the action that opened it
