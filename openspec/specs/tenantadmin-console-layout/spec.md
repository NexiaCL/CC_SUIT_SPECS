# tenantadmin-console-layout Specification

## Purpose
TBD - created by archiving change tenantadmin-stitch-layout. Update Purpose after archive.
## Requirements
### Requirement: Sidebar shell
On viewports at least 1024 CSS px wide, the tenant console SHALL show, on every authenticated screen, a fixed left sidebar 256 px wide holding the logo tile and application name, the tenant alias block, the navigation and a footer with the language switch, the theme button and the sign-out button, and SHALL NOT show a top bar.

#### Scenario: Sidebar content
- **WHEN** a signed-in user opens any route under the shell at 1280 × 900
- **THEN** the sidebar shows the application name, the caption "Cliente" with the tenant alias, a navigation landmark labelled "Navegación principal" with the links "Sucursales" and "Flota", and a footer with the buttons "ES" and "EN", one theme button and "Cerrar sesión"

#### Scenario: Active navigation item
- **WHEN** the current route is under `/stores`
- **THEN** the "Sucursales" link has `aria-current="page"`, a filled background and semibold text, and "Flota" has none of them

#### Scenario: Only routed items
- **WHEN** the navigation is read
- **THEN** it contains exactly the links "Sucursales" and "Flota"

#### Scenario: No top bar on wide screens
- **WHEN** an authenticated screen is shown at 1280 px
- **THEN** there is no search field, no environment badge and no client switcher, and the page content starts at the top of the content column

#### Scenario: Tenant alias is text
- **WHEN** the alias block is read
- **THEN** it is not a button or link, it contains the alias text, and its initials tile is hidden from assistive technology

### Requirement: Navigation drawer on narrow screens
On viewports narrower than 1024 CSS px, the console SHALL hide the fixed sidebar and SHALL show a strip with a menu button that opens the same sidebar content in a modal drawer, accessible by keyboard and screen reader.

#### Scenario: Menu button state
- **WHEN** the stores list is shown at 390 × 844
- **THEN** the fixed sidebar is not displayed, a button named "Abrir menú" has `aria-expanded="false"` and `aria-controls` pointing to the drawer

#### Scenario: Opening the drawer
- **WHEN** the user activates the menu button
- **THEN** a modal drawer opens with the brand, the alias block, the navigation, the language switch, the theme button and "Cerrar sesión", the menu button has `aria-expanded="true"`, focus moves to the drawer's "Cerrar menú" button, the content behind is inert and the page behind does not scroll

#### Scenario: Focus stays in the drawer
- **WHEN** the drawer is open and the user presses Tab past its last control
- **THEN** focus moves to its first control and never reaches the page behind

#### Scenario: Closing with Escape
- **WHEN** the drawer is open and the user presses Escape
- **THEN** the drawer closes, `aria-expanded` becomes "false" and focus returns to the menu button

#### Scenario: Closing by navigation
- **WHEN** the user activates "Flota" in the drawer
- **THEN** the fleet page opens, the drawer closes and focus moves to the main content as on any navigation

#### Scenario: Closing by backdrop or close button
- **WHEN** the user clicks outside the drawer or activates "Cerrar menú"
- **THEN** the drawer closes and focus returns to the menu button

#### Scenario: Window grows while open
- **WHEN** the drawer is open and the viewport grows to 1024 px or more
- **THEN** the drawer closes and the fixed sidebar is shown

### Requirement: Language switch
The sidebar footer SHALL offer the languages as two text buttons in a group labelled "Idioma", each announcing whether it is the active language.

#### Scenario: Active language state
- **WHEN** the locale is `es-CL`
- **THEN** the "ES" button has `aria-pressed="true"`, the "EN" button has `aria-pressed="false"`, and the separator between them is hidden from assistive technology

#### Scenario: Switching language
- **WHEN** the user activates "EN"
- **THEN** the locale becomes `en`, `<html lang>` becomes `en` and the navigation reads "Stores" and "Fleet"

### Requirement: Single theme button
The sidebar footer SHALL offer one button that cycles the theme choice system, light, dark and back to system, keeps the choice in `localStorage` key `console.theme` through the existing theme service, and SHALL expose the current choice in its accessible name.

#### Scenario: Cycle order
- **WHEN** the choice is system and the user activates the theme button three times
- **THEN** the choice becomes light, then dark, then system, and `data-theme` on `<html>` is `light`, `dark` and absent in that order

#### Scenario: Accessible name states the choice
- **WHEN** the choice is light
- **THEN** the button's accessible name is "Tema: Claro. Cambiar a Oscuro" in Spanish, and its icon is hidden from assistive technology

#### Scenario: Change is announced
- **WHEN** the user activates the theme button
- **THEN** a polite status region contains the new choice ("Tema: Oscuro")

#### Scenario: Choice survives reload
- **WHEN** the user chooses dark and reloads the page with storage available
- **THEN** the console renders in the dark theme and the button names dark as the current choice

#### Scenario: Choice applies on the screens without the sidebar
- **WHEN** the stored choice is light and the sign-in, accept-invitation or configuration error screen opens, for example after the reload that ended the session
- **THEN** `data-theme` on `<html>` is `light` before any sign-in, so the screens without the sidebar follow the same choice

#### Scenario: Storage blocked
- **WHEN** browser storage throws on read or write and the user activates the button
- **THEN** the theme changes for the session and no error is shown

### Requirement: Status filters as chips and segmented control
The stores list SHALL filter by status with chips "Todas", "Activa" and "Cerrada", and the terminals section SHALL filter with a segmented control "Todos", "Pendiente de enrolar", "Enrolado" and "Retirado"; both SHALL replace the native `<select>` and SHALL request the filtered list from the API as today.

#### Scenario: One pressed option
- **WHEN** the stores list is shown
- **THEN** a group labelled "Estado" contains three buttons, exactly one has `aria-pressed="true"`, and the pressed one shows a check icon besides its colour

#### Scenario: Filtering calls the API
- **WHEN** the user activates "Cerrada"
- **THEN** the list is requested with `status=closed`, the rows are replaced, "Cerrada" becomes the only pressed option and the paging cursor is reset

#### Scenario: Terminal filter
- **WHEN** the user activates "Retirado" in the terminals section
- **THEN** the terminals are requested with `status=retired` and "Retirado" is the only pressed option

### Requirement: Status pills
Status SHALL be shown as a pill with a decorative dot and the status word: green (success roles) for an active store and an enrolled terminal, amber (warning roles) for a pending terminal, neutral for a closed store and a retired terminal.

#### Scenario: Store pills
- **WHEN** the list holds an active store and a closed store
- **THEN** the first shows a green "Activa" pill and the second a neutral "Cerrada" pill followed by its closing date, and each dot is hidden from assistive technology

#### Scenario: Terminal pills
- **WHEN** terminals in the three states are listed
- **THEN** they show a green "Enrolado", an amber "Pendiente de enrolar" and a neutral "Retirado" pill

### Requirement: Stores list layout
The stores list SHALL show a page header with the title and, for a tenant administrator, a primary "Crear sucursal" link; a table card with a visible caption, an uppercase small header row, a status pill per row, the creation date and an "Abrir" action per row; and a centred "Cargar más" button when more pages exist.

#### Scenario: Visible caption
- **WHEN** stores are listed
- **THEN** the table caption "Sucursales del cliente, ordenadas por código" is visible

#### Scenario: Open action
- **WHEN** the user activates "Abrir" on store S001
- **THEN** the store detail of S001 opens, and the link's accessible name names the store code

#### Scenario: Read-only user
- **WHEN** a user without the tenant administrator role opens the list
- **THEN** no "Crear sucursal" link is shown

### Requirement: Store detail layout
The store detail SHALL show a back link with an arrow icon, the title with the status pill, a subtitle with the store name and country name, the administrator actions "Renombrar" and "Cerrar sucursal" with icons for an active store, and a detail card whose fields each have a decorative icon tile; the status SHALL NOT be repeated inside the card.

#### Scenario: Detail card fields
- **WHEN** an active store is shown
- **THEN** the card lists Código, Nombre, País, Creada and Actualizada, does not list Estado, and the country is shown by its name in the current language (for example "Chile" for `CL`)

#### Scenario: Closed store
- **WHEN** a closed store is shown
- **THEN** the title carries a "Cerrada" pill, the card also lists the closing time, and the actions "Renombrar" and "Cerrar sucursal" are absent

#### Scenario: Unknown country code
- **WHEN** the browser cannot name the country code
- **THEN** the code itself is shown

### Requirement: Terminals section layout
The terminals section SHALL show the heading "Terminales" with a count chip, the primary "Agregar terminal" button with a plus icon for a tenant administrator, the segmented status filter, and a table whose rows carry a status pill, the PIN expiry line with a clock icon for a pending terminal and, for terminals that are not retired, the actions "Renombrar", "Reemitir PIN" and "Retirar" with icons.

#### Scenario: Count chip with more pages
- **WHEN** the first page holds 50 terminals and the API returns a `next_cursor`
- **THEN** the chip reads "50+ en la lista"

#### Scenario: Count chip with a complete list
- **WHEN** 5 terminals are loaded and `next_cursor` is null
- **THEN** the chip reads "5 en la lista"

#### Scenario: Pending terminal
- **WHEN** a terminal is pending enrolment with a valid PIN
- **THEN** its row shows "PIN válido hasta" with the expiry time and a decorative clock icon below the pill

#### Scenario: Retired terminal has no actions
- **WHEN** a terminal is retired
- **THEN** its row shows the retirement time and no action button

#### Scenario: Row action names
- **WHEN** the actions of terminal T01 are read by a screen reader
- **THEN** each action's accessible name names the code T01, and the icons are hidden from assistive technology

### Requirement: Remaining screens follow their Stitch screens
Store create, fleet, fleet settings, the terminal dialogs, sign-in, accept-invitation and the configuration error screen SHALL use the card, elevation, button and notice patterns of their Stitch screens, with the same fields, copy meaning and behaviour as today.

#### Scenario: Store create
- **WHEN** the create store page is shown
- **THEN** it has a back link to the stores list, a centred form card, a divider above right-aligned "Cancelar" and "Crear sucursal" buttons, and a field error shows an error icon before its text

#### Scenario: Fleet header
- **WHEN** the fleet page is shown
- **THEN** its header row holds the title, the "Ajustes de flota" link with an icon, the "Datos de las" time and the "Actualizar" button with a refresh icon, and each store row shows its status word with its shape inside a pill and an expand icon that reflects `aria-expanded`

#### Scenario: Sign-in notices
- **WHEN** the sign-in page is opened after a session expiry and the next attempt fails
- **THEN** the page has no sidebar, the expiry notice with an info icon is above the card, the error with an error icon is in an assertive live region, and the card carries the application name above the title

#### Scenario: PIN dialog
- **WHEN** a PIN is shown after creating a terminal
- **THEN** the dialog shows the grouped PIN in a bordered box, the expiry line, "Copiar PIN", the one-time warning as a warning alert with an icon, and closes only with "He anotado el PIN"

#### Scenario: Configuration error
- **WHEN** the runtime configuration fails to load
- **THEN** a centred card with an error icon, the message and "Reintentar" is shown

### Requirement: Icons
Icons SHALL be inline SVG from a typed registry, SHALL be decorative with `aria-hidden="true"` and `focusable="false"`, SHALL take the current text colour, and SHALL NOT be loaded from any external font or URL.

#### Scenario: Decorative icon
- **WHEN** any icon is rendered
- **THEN** its `svg` element has `aria-hidden="true"` and `fill="currentColor"`, and the control it belongs to has an accessible name from text or `aria-label`

#### Scenario: No external icon font
- **WHEN** the built `index.html` and styles are inspected
- **THEN** they reference no Google Fonts URL and no "Material Symbols" font

#### Scenario: Unknown icon name
- **WHEN** a template uses an icon name missing from the registry
- **THEN** the build fails with a type error

### Requirement: Reflow and skip link
Every screen SHALL reflow at 320 CSS px without horizontal page scrolling, the narrow-screen strip SHALL NOT be sticky, and the skip link SHALL move focus past the sidebar or the strip to the main content.

#### Scenario: Narrow viewport
- **WHEN** the stores list is shown at 320 × 640 CSS px
- **THEN** the page has no horizontal scroll, the menu button is visible, and scrolling down moves the strip out of view

#### Scenario: Wide table at narrow width
- **WHEN** the terminals table is wider than a 320 px viewport
- **THEN** only the table card scrolls horizontally, not the page

#### Scenario: Skip link
- **WHEN** the user presses Tab on a fresh page and activates "Saltar al contenido"
- **THEN** focus moves to `main#main`, at 1280 px and at 390 px

### Requirement: Accessibility of the new layout
The new layout SHALL keep WCAG 2.2 AA: no serious or critical axe violation in the light and dark themes and with the drawer open, every interactive target at least 24 × 24 CSS px (40 px high for sidebar, drawer and table controls), visible keyboard focus, and no state shown by colour alone.

#### Scenario: Axe in both themes
- **WHEN** axe runs on sign-in, accept-invitation, stores list, store create, store detail with the create-terminal and PIN dialogs, fleet and fleet settings, in the light and the dark theme, and on the stores list with the drawer open at 390 px
- **THEN** it reports no serious or critical violation

#### Scenario: Pressed filter not colour-only
- **WHEN** a filter option is pressed
- **THEN** it differs from the other options by an icon and font weight, not only by colour

#### Scenario: Keyboard path through the sidebar
- **WHEN** the user tabs from the skip link without activating it at 1280 px
- **THEN** focus reaches "Sucursales", "Flota", "ES", "EN", the theme button and "Cerrar sesión" in that order, each with a visible focus outline

### Requirement: Visual comparison with Stitch
Each migrated screen SHALL be captured in the light and dark themes and compared with its Stitch screen, and the differences SHALL be recorded with a keep or fix decision.

#### Scenario: Complete screen set
- **WHEN** the change is verified
- **THEN** the report holds light and dark captures of sign-in, accept-invitation, configuration error, stores list, store create, store detail, the create-terminal, PIN, rename and confirm dialogs, fleet, fleet settings, and the narrow strip with the drawer open, each with its Stitch counterpart named and the derived light sidebar marked as an assumption

### Requirement: Behaviour unchanged
The layout change SHALL NOT change routes, API calls, permissions, validation, paging or the meaning of any copy.

#### Scenario: Existing flows
- **WHEN** the existing Playwright suite runs after the change, with only its selectors for the filters, the theme control, the navigation and the back-link text updated
- **THEN** every flow passes with the same assertions on data, roles and errors

