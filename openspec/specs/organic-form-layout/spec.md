# organic-form-layout Specification

## Purpose
TBD - created by archiving change frontend-forms-organic-redesign. Update Purpose after archive.
## Requirements
### Requirement: Form inputs, selects, and labels use the shared organic styling
The system SHALL render every form input, select, and its label across all form
surfaces using the recipe defined in `design.md` D2 (padded rounded-lg inputs with a
visible focus ring; medium-weight labels), replacing the prior minimal styling.

#### Scenario: Viewing any form field
- **WHEN** a user views any input, select, or label on a page-level or modal form
- **THEN** it SHALL render with `rounded-lg` corners, `px-3 py-2` padding, and a visible
  focus ring on focus, per design.md D2

### Requirement: Naturally-paired short fields render in a 2-column grid
The system SHALL group naturally-paired short fields (e.g. Nombre + Apellido) into a
responsive 2-column grid on desktop, single-column on narrow viewports, instead of a
flat vertical stack — for every form not already using a multi-column grid, and for the
forms explicitly excluded from this requirement (design.md Non-Goals: `crear-orden-
compra`, `editar-orden-compra`, `editar-merma`).

#### Scenario: Viewing a modal form with multiple short fields
- **WHEN** a user opens a modal form with 2 or more naturally-paired short fields (e.g.
  `usuario-form-modal`)
- **THEN** those fields SHALL render in a `grid grid-cols-1 gap-4 sm:grid-cols-2` layout
  instead of a single-column stack

#### Scenario: A full-width field within a gridded form
- **WHEN** a form has a long field (textarea, description) alongside short paired
  fields
- **THEN** the long field SHALL render full-width, outside the 2-column grid

### Requirement: Forms with related field groups use a bordered sub-section
The system SHALL visually group related fields within `nuevo-proveedor`/`editar-
proveedor`'s repeatable contact rows and `nueva-solicitud`'s conditional-fields block
using a bordered sub-section container with its own heading, per design.md D4.

#### Scenario: Viewing a provider form with multiple contacts
- **WHEN** a user views `nuevo-proveedor` or `editar-proveedor` with one or more
  contacts
- **THEN** each contact's fields SHALL render inside its own bordered sub-section

### Requirement: Every form container uses the glass-surface treatment
The system SHALL render every page-level form's container and every modal form's
dialog using the glass-surface recipe (design.md D5), matching the auth screens and
private layout shell established in `frontend-tenant-theming-refresh`.

#### Scenario: Viewing any form page or modal
- **WHEN** a user views any form page's main container or opens any form modal
- **THEN** its container SHALL render with `bg-white/70 backdrop-blur-xl`, a soft
  border, and `rounded-2xl` corners

### Requirement: Primary and secondary buttons use the shared organic button style
The system SHALL render primary (submit/save) and secondary (cancel) buttons on every
form using the recipe in design.md D6.

#### Scenario: Viewing a form's action buttons
- **WHEN** a user views any form's submit/save and cancel buttons
- **THEN** the primary button SHALL use `bg-brand-primary` with `rounded-lg` and
  `px-4 py-2`, and the secondary button SHALL use a bordered `rounded-lg` style with the
  same padding

