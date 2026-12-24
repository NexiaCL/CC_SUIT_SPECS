## ADDED Requirements

### Requirement: Canonical design token file
The platform SHALL keep one canonical design token file, `docs/design/design-tokens.css` in `CC_SUIT_SPECS`, that defines the colour roles, the font family and the corner radii of the two approved Stitch design systems as CSS custom properties, for a light theme and a dark theme.

#### Scenario: Both themes define the same roles
- **WHEN** the token file is parsed
- **THEN** every colour role defined for the light theme is also defined for the dark theme, and no role exists in only one of them

#### Scenario: Values match the design systems
- **WHEN** the primary, background and on-surface roles of each theme are read
- **THEN** they equal the values of the Stitch design systems "Consola de administración" (light) and "Consola Operativa Oscura" (dark)

### Requirement: Console applies the tokens in light and dark
The tenant console SHALL take every colour from the design tokens and SHALL render in the light theme or the dark theme.

#### Scenario: System setting selects the theme
- **WHEN** the operating system prefers a dark colour scheme and the user has made no manual choice
- **THEN** the console renders with the dark theme

#### Scenario: Manual choice wins
- **WHEN** the user selects the light theme while the operating system prefers dark
- **THEN** the console renders with the light theme and keeps that choice on the next visit when browser storage is available

#### Scenario: Storage unavailable
- **WHEN** browser storage throws on read or write
- **THEN** the console renders with the system setting and shows no error

#### Scenario: No colour outside the tokens
- **WHEN** the templates and styles of the console are scanned for colour utilities and literals
- **THEN** none refers to a fixed Tailwind palette colour, a white or black literal, or a hex value outside the token file

### Requirement: Contrast
Every text and status colour pair of the token file SHALL meet WCAG 2.2 AA contrast in both themes.

#### Scenario: Text pairs
- **WHEN** each text role is checked against the surface it is used on, in each theme
- **THEN** the contrast ratio is at least 4.5

#### Scenario: Failing pair is caught
- **WHEN** a token value is changed to a pair with a ratio below 4.5
- **THEN** the contrast test fails and names the pair

### Requirement: Copies match the canonical file
Each application SHALL carry a copy of the token file that is byte-identical to the canonical file, and a check SHALL fail when it is not.

#### Scenario: Local edit
- **WHEN** the copy in an application is edited and its recorded sha256 is not updated
- **THEN** the check fails and names the file

#### Scenario: Canonical file differs
- **WHEN** the canonical file is found next to the checkout and differs from the application copy
- **THEN** the check fails

#### Scenario: Canonical file not available
- **WHEN** the canonical file is not found, as in a pipeline that checks out only the application
- **THEN** the check verifies the recorded sha256 only and prints a warning

### Requirement: Visual change only
The adoption of the tokens SHALL NOT change routes, API calls, copy or behaviour of the console.

#### Scenario: Existing tests
- **WHEN** the unit, script and end-to-end tests of the console run after the migration
- **THEN** they pass without changes to their assertions about behaviour or text
