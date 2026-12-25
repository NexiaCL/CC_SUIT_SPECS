## ADDED Requirements

### Requirement: Visible focus everywhere
Every focusable element of the terminal SHALL show a focus outline of 3 px in the `primary` role with a 2 px offset when focused by keyboard. The rule SHALL be global in `styles.css`. No source SHALL remove the outline (`outline-none`, `focus:outline-none`) without a `focus-visible:` replacement in the same class list.

#### Scenario: Global focus rule
- **WHEN** the design spec reads `styles.css`
- **THEN** a `:focus-visible` rule sets a 3 px outline from `var(--color-primary)` with a 2 px offset

#### Scenario: Outline removed without replacement
- **WHEN** a template has `focus:outline-none` and no `focus-visible:` class in the same list
- **THEN** the design spec fails and names the file

### Requirement: Font-size floor
No text of the cashier side SHALL be smaller than 14 px, and body text SHALL be 16 px. Sources SHALL NOT use `text-xs`, `text-label-sm`, `text-label-md`, `text-body-sm` or an arbitrary text size under 14 px. The customer-zone floors of the customer-facing till (total 4 rem, last line 2 rem, rows 1.25 rem) SHALL stay.

#### Scenario: Small size rejected
- **WHEN** a key cap uses `text-xs`
- **THEN** the design spec fails and names the file and the class

#### Scenario: Customer floors kept
- **WHEN** the customer-zone spec renders a sale with two lines
- **THEN** the total is 4 rem or more, the last line description and its total are 2 rem or more, and each row is 1.25 rem or more

### Requirement: Touch targets
Buttons and text fields of the terminal SHALL be at least 48 px high and wide.

#### Scenario: Button primitive size
- **WHEN** `button[uiButton]` renders in any variant
- **THEN** its class list holds `min-h-12` and `min-w-12`

#### Scenario: Field recipe size
- **WHEN** the design spec reads the `field` recipe of `styles.css`
- **THEN** the recipe sets a minimum height of 3 rem

### Requirement: Reduced motion
The terminal SHALL reduce every animation and transition to near zero duration when the system reports `prefers-reduced-motion: reduce`. Any information carried by motion SHALL also be present without it. Transitions SHALL be limited to colour, background, border and opacity, at 200 ms or less.

#### Scenario: Global reduced-motion rule
- **WHEN** the design spec reads `styles.css`
- **THEN** a `prefers-reduced-motion: reduce` block sets the animation and transition durations of every element to near zero and `animation-iteration-count` to 1, so no infinite animation strobes

#### Scenario: Loading without motion
- **WHEN** `ui-loading` renders
- **THEN** its label text is present next to the spinner, so the state reads without the animation

### Requirement: Shared primitives on the token roles
`shared/ui` SHALL provide:
- `button[uiButton]` with the variants `primary`, `secondary`, `danger` and `quiet`;
- `ui-status-chip`, with an icon, a text and a tone (`neutral`, `success`, `warning`, `error`, `info`);
- `ui-icon`, an inline SVG set with `aria-hidden="true"` that draws in `currentColor`;
- `ui-loading`, `ui-error-panel` and `ui-not-found`.

Each primitive SHALL use only registered roles. The existing inputs and outputs of `button`, `loading` and `error-panel` SHALL keep their names and behaviour. A state SHALL never be shown by colour alone.

#### Scenario: Button behaviour unchanged
- **WHEN** a busy `button[uiButton]` is rendered
- **THEN** it is disabled and has `aria-busy="true"`, as before this change

#### Scenario: Chip carries text
- **WHEN** `ui-status-chip` renders with tone `error` and text "Prices too old: sales blocked"
- **THEN** the text is present, the icon is `aria-hidden`, and the chip uses `error-container` with `on-error-container`

#### Scenario: Icon set is local
- **WHEN** `ui-icon` renders any icon name of its set
- **THEN** it renders an inline `<svg>` with `aria-hidden="true"` and `fill` or `stroke` set to `currentColor`, and makes no request

#### Scenario: Unknown icon name
- **WHEN** `ui-icon` is given a name outside its set
- **THEN** the type check rejects it at build time

### Requirement: Dialog and form recipes
`styles.css` SHALL define the recipes `dialog-scrim`, `dialog-panel`, `field`, `panel`, `kbd` and `data-table` from token roles only. Every dialog of the terminal SHALL use `dialog-scrim` and `dialog-panel`. Dialogs SHALL keep their DOM, their focus trap and their positioning; the checkout dialogs SHALL stay inside the cashier zone.

#### Scenario: Scrim from the shadow colour
- **WHEN** the design spec reads the `dialog-scrim` recipe
- **THEN** its background comes from `--color-scrim`, a `color-mix` of `--color-shadow`, with no colour literal

#### Scenario: Focus trap unchanged
- **WHEN** a restyled dialog opens and Tab is pressed past its last control
- **THEN** focus moves to its first control, as the existing dialog spec asserts

### Requirement: Shell bars in normal flow
The status bar and the navigation menu SHALL be laid out in the normal flow of the shell on the `surface-container-low` layer. They SHALL never be fixed over page content. The navigation menu SHALL mark the active link with `aria-current="page"` and a visible non-colour cue (weight or underline). The routes on which the menu shows, and its permission rule, SHALL stay unchanged.

#### Scenario: Status bar never covers the customer zone
- **WHEN** the checkout route renders at 1024 x 768
- **THEN** no element of the status bar or the menu is `fixed` or `absolute` over the customer zone, as checked on the classes of the shell

#### Scenario: Active link cue
- **WHEN** the operator is on `/till`
- **THEN** the till link has `aria-current="page"` and the active weight or underline class, and the other links do not

#### Scenario: Focus routes unchanged
- **WHEN** the route is `/enrolment`, `/operator-login` or `/checkout/pay`
- **THEN** the menu renders nothing, as before this change
