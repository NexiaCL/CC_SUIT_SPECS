# glassmorphism-visual-refresh Specification

## Purpose
TBD - created by archiving change frontend-tenant-theming-refresh. Update Purpose after archive.
## Requirements
### Requirement: Auth screens use the glass-surface visual treatment
The system SHALL render `LoginPage`, `ForgotPasswordPage`, and `ResetPasswordPage`'s
main card using a translucent, blurred "glass surface" style (semi-transparent
background, backdrop blur, soft border, soft shadow, rounded corners), instead of the
previous opaque flat card.

#### Scenario: Viewing any auth screen
- **WHEN** a user navigates to `/login`, `/forgot-password`, or `/reset-password`
- **THEN** the main card SHALL render with the glass-surface treatment defined in
  `design.md` D6

### Requirement: Auth screen headings use a gradient accent
The system SHALL render each auth screen's main heading with one emphasized word styled
with a gradient-text treatment using the brand primary and secondary colors.

#### Scenario: Viewing the login screen heading
- **WHEN** a user views `/login`
- **THEN** the heading SHALL render with at least one word styled using a
  `brand-primary` → `brand-secondary` gradient text effect

### Requirement: The private layout shell uses the glass-surface visual treatment
The system SHALL apply the glass-surface treatment to the private layout's sidebar
and/or navbar.

#### Scenario: Viewing any private route
- **WHEN** an authenticated user views any route under `/private`
- **THEN** the sidebar and/or navbar SHALL render with the glass-surface treatment

### Requirement: Existing brand color utility classes continue to work unchanged
The system SHALL NOT break any existing usage of `bg-brand-blue`/`text-brand-blue`
(and cyan equivalents) across the app when introducing the new `brand-primary`/
`brand-secondary`/`brand-accent` tokens.

#### Scenario: A screen not touched by this change
- **WHEN** a screen outside this change's scope (e.g. a private-module list page) that
  uses `bg-brand-blue` renders
- **THEN** it SHALL render with the same color it did before this change (the alias
  resolves to the same default value)

