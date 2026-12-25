## ADDED Requirements

### Requirement: Restyle without behaviour change
Every built screen and dialog of the terminal SHALL be restyled on the visual system. The restyle SHALL NOT change:
- routes, guards or the key map;
- focus order or live regions;
- permissions or strings;
- the customer-view allow-list, the receipt model or the ESC/POS bytes;
- what any screen sends or stores.

Existing tests that assert behaviour SHALL pass unedited. A test SHALL be edited only when it asserts a presentation detail this change replaces (a class name, a palette value, a glyph). The new assertion SHALL be at least as strong, and the lane report SHALL list each edit.

#### Scenario: Behaviour tests unedited
- **WHEN** a lane's diff is compared with its base
- **THEN** no assertion about keys, focus, live regions, routes, permissions, strings, receipts or stored data was removed or weakened, and the report lists every test edit with its reason

#### Scenario: Receipt bytes unchanged
- **WHEN** the golden receipt test runs after the restyle
- **THEN** `receipt-48.bin` and `receipt-32.bin` match byte for byte, and neither file is in the diff

#### Scenario: No new strings
- **WHEN** `npm run check:i18n` runs after a lane
- **THEN** it passes, and the lane's diff adds no key to `es-CL.json` or `en.json` unless the handoff names it

### Requirement: Folder free of legacy names
After its lane, each restyled feature folder SHALL use only the token role names, with no legacy alias of the migration. Each lane SHALL add a spec in its own folder that asserts this.

#### Scenario: Lane folder spec
- **WHEN** `features/till/till.design.spec.ts` runs after lane R2
- **THEN** no non-spec source under `features/till` uses `ink`, `line`, `bad`, `ok`, `warn`, `idle`, `brand-*`, `surface-alt`, `white` or `black` colour names

### Requirement: Checkout and customer zone restyle
The sale screen SHALL show the cart on `surface-container-lowest` with `outline-variant` dividers. The selected line SHALL use `secondary-container` with `primary` text and a non-colour cue. The totals SHALL use tabular figures. The command bar SHALL show each command with its key in a `kbd` cap. The blocked banner SHALL use the `warning` container with an icon and its text. The customer zone and the idle screen SHALL use only `on-surface`, `on-surface-variant` and `primary` for text, on `surface`, `surface-container-lowest` or `surface-container`. They SHALL meet 7:1 in the light and the dark theme, and keep the CFT floors, the allow-list and the dependency scan.

#### Scenario: Customer zone in both themes
- **WHEN** the customer-zone legibility spec runs against the token copy
- **THEN** every text role named in the customer-zone and idle sources is an allowed role, and each is 7:1 or more on the customer-zone surfaces in the light and the dark theme

#### Scenario: No status colour in the customer zone
- **WHEN** the customer-zone sources are scanned
- **THEN** they name no `error`, `warning`, `success` or `neutral` role

#### Scenario: Selected line not by colour alone
- **WHEN** a cart line is selected with the arrow keys
- **THEN** the row has `aria-selected="true"` and a visible outline or weight change besides its background, and the key map behaves as before

#### Scenario: Dialogs stay in the cashier zone
- **WHEN** the void confirmation opens during a sale
- **THEN** it uses `dialog-scrim` and `dialog-panel` positioned inside the cashier zone, and the customer zone stays readable

### Requirement: Money screens restyle
The till screens (open, page, summary, close wizard, movement dialog), the pay screen and its manual payment dialog, the receipt page and the return steps (find, select, review, refund) SHALL be restyled on the visual system. Amounts SHALL use tabular figures. Totals, remaining amount and change SHALL keep the CFT sizes on the pay screen. The variance and the refund-in-progress states SHALL use a status chip with text. A refund or document failure SHALL use the error container with an icon and its full text (a chip is too short for the failure reasons).

#### Scenario: Pay screen sizes kept
- **WHEN** the pay screen renders a sale with change due
- **THEN** the total, remaining and change keep the size classes of the customer-facing till spec and use `tabular-nums`, and no card data is rendered

#### Scenario: Close wizard steps unchanged
- **WHEN** the cashier walks the close wizard with the keyboard
- **THEN** the steps, their order and their focus targets are the same as before, and only classes differ

### Requirement: Session, sync and status restyle
The sign-in, lock and approval screens, the sync page, the quarantine view, and the sync, replica and connectivity chips SHALL be restyled on the visual system. The chips SHALL use `ui-status-chip`. Each state SHALL keep its text and its live-region behaviour. A PIN field SHALL keep its masking and its auto-complete settings.

#### Scenario: Chip states keep their texts
- **WHEN** the replica slot shows each of `FRESH`, `WARN`, `BLOCK` and `NEVER_SYNCED`
- **THEN** the same texts as before are shown with the icon of the state, and the live region announces only the state text

#### Scenario: Approval lock unchanged
- **WHEN** the approval dialog reports `LOCKED` with seconds left
- **THEN** the approve button is disabled and the countdown text is shown in the polite region, as before

### Requirement: Reports and supervisor restyle
The reports navigation, the tills, variance and sync reports, the denied view and the attention list SHALL be restyled as dense tables on `surface-container-lowest`. Headers SHALL be on `surface-container-low`, numbers right-aligned with tabular figures, and states shown as status chips with text. The read-only nature and the permission checks of these screens SHALL stay unchanged.

#### Scenario: Table state with text
- **WHEN** the tills report lists an open, a closed and an unconfirmed till
- **THEN** each row shows a status chip with its text, and no state is shown by colour or icon alone

#### Scenario: Denied view unchanged
- **WHEN** an operator without `report.till` opens `/reports/tills`
- **THEN** the denied view shows, as before, in the restyled panel

### Requirement: Enrolment restyle
The enrolment page, the identity status and the move-tenant view SHALL be restyled on the visual system. Their input fields SHALL use the `field` recipe. The error and progress states SHALL use the shared primitives.

#### Scenario: Enrolment flow unchanged
- **WHEN** an enrolment attempt is submitted and refused
- **THEN** the same error text as before is shown, and the PIN field takes the focus again after the request ends, as the existing enrolment spec asserts
