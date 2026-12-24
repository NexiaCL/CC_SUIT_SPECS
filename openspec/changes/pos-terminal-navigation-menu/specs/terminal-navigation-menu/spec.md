## ADDED Requirements

### Requirement: The shell shows a menu while an operator is signed in
The shell SHALL render a `nav` with one link per registered entry (`NAV_ITEM`), in registration order, only while `OperatorContext.operator()` holds an operator. With no operator it SHALL render nothing. A feature SHALL add an entry by providing `{ provide: NAV_ITEM, multi: true, useValue }`; the shell SHALL NOT list the features itself.

#### Scenario: Signed in
- **WHEN** an operator is signed in and the `checkout` and `till` features have registered their entries
- **THEN** the menu SHALL list "Venta" then "Caja", each a link to `/checkout` and `/till`

#### Scenario: Nobody signed in
- **WHEN** no operator is signed in, or the session was locked
- **THEN** the shell SHALL render no menu

#### Scenario: A new lane adds an entry
- **WHEN** a feature provides one more `NAV_ITEM` and the shell code is not changed
- **THEN** the menu SHALL list that entry after the others

### Requirement: Entries follow the permissions of the operator
An entry MAY name a permission of the `pos-core` catalogue. The menu SHALL show that entry only when `evaluatePermission` over `OperatorContext.policy()` and the roles of the operator allows it, and SHALL re-evaluate when the operator or the policy table changes. An entry without a permission SHALL always be shown.

#### Scenario: The operator may open a till
- **WHEN** the roles of the operator hold `till.open` in the stored policy table
- **THEN** the entry "Caja" SHALL be shown

#### Scenario: The operator may not
- **WHEN** no role of the operator holds the permission of an entry
- **THEN** that entry SHALL NOT be rendered, and the other entries SHALL stay

#### Scenario: The policy table changes
- **WHEN** a sync replaces the policy table and the operator loses the permission
- **THEN** the entry SHALL disappear without a reload

### Requirement: Focus screens have no menu
The menu SHALL NOT be rendered on the routes `/enrolment`, `/operator-login` and `/checkout/pay`, nor on any route that starts with them.

#### Scenario: Paying
- **WHEN** the current route is `/checkout/pay`
- **THEN** no menu SHALL be rendered, so a sale in payment cannot be left by a link

#### Scenario: Back on the sale
- **WHEN** the route changes from `/checkout/pay` to `/checkout`
- **THEN** the menu SHALL be rendered again

### Requirement: Moving between entries keeps the session and the drafts
Following an entry SHALL be a router navigation, never a page load. The in-memory store, the operator session and the replica SHALL be the same after it, and a sale draft SHALL be recovered by the sale screen with its lines.

#### Scenario: Sale, till, sale
- **WHEN** an operator holds a draft with two lines, follows "Caja" and then "Venta"
- **THEN** the page SHALL NOT reload, the operator SHALL still be signed in, and the draft SHALL be offered for recovery with its two lines

### Requirement: The menu is accessible
The menu SHALL be a `nav` with an accessible name, made of native links. The link of the current route SHALL carry `aria-current="page"`. Every link SHALL be reachable with Tab, follow with Enter, and show a visible focus. The menu SHALL NOT bind any key of the sale screen map (F2, F3, F8, F9, Enter, Escape, Delete, Ctrl+L) nor the reserved keys F4, F6 and F7.

#### Scenario: Keyboard
- **WHEN** an operator tabs to "Caja" and presses Enter
- **THEN** the till screen SHALL open and the focus SHALL move to its main heading

#### Scenario: Current place
- **WHEN** the current route is `/till`
- **THEN** the link "Caja" SHALL carry `aria-current="page"` and "Venta" SHALL NOT

### Requirement: The no-till banner leads to the till
When the start gate gives the reason `NO_TILL` and the operator holds `till.open`, the action text of the banner SHALL be a link to `/till`. Without that permission it SHALL stay plain text, as today.

#### Scenario: The cashier has no till open
- **WHEN** the sale screen shows "No hay caja abierta" and the operator holds `till.open`
- **THEN** "Abra la caja." SHALL be a link; following it SHALL open `/till` without reloading

#### Scenario: Another reason
- **WHEN** the reason is any other, such as `NO_REPLICA`
- **THEN** the banner SHALL show no link

### Requirement: Both languages
Every text of the menu and of the banner link SHALL come from the catalogues `es-CL` and `en`, with the same keys in both.

#### Scenario: English
- **WHEN** the terminal language is English
- **THEN** the menu SHALL read "Sale" and "Till" and the banner link "Open the till."
