# frontend-design-tokens Specification

## Purpose
TBD - created by archiving change tenantadmin-stitch-layout. Update Purpose after archive.
## Requirements
### Requirement: Elevation tokens
The canonical design token file SHALL define the shadow colour role `--color-shadow` in the light theme and in both dark blocks, and the elevation tokens `--shadow-card`, `--shadow-raised`, `--shadow-primary`, `--shadow-primary-hover` and `--shadow-drawer` built from token colours, so no template needs a colour literal for a shadow.

#### Scenario: Shadow tokens defined
- **WHEN** the token file is parsed
- **THEN** the five shadow tokens are defined, `--color-shadow` exists in every theme block, and no shadow token contains a hex or `rgb()` literal

#### Scenario: Shadows as utilities
- **WHEN** a template uses `shadow-card`
- **THEN** the element's computed `box-shadow` comes from `--shadow-card` in the active theme

### Requirement: Type scale utilities
The console SHALL register the type scale of the token file (`body-*`, `label-*`, `title-md`, `headline-*`) as Tailwind text utilities with their line height, weight and letter spacing.

#### Scenario: Headline utility
- **WHEN** a heading uses `text-headline-lg`
- **THEN** its computed font size is 28px and its line height is 36px

### Requirement: Contrast of the layout pairs
The contrast test SHALL also check, in both themes, the pairs introduced by the layout: `on-primary` on `primary-container`, `primary` on `secondary-container`, `on-surface-variant` on `surface-container-low`, `primary` on `surface-container-lowest` and `error` on `surface-container-lowest`, at 4.5 or more.

#### Scenario: Layout pairs pass
- **WHEN** the contrast test runs
- **THEN** each listed pair is at least 4.5 in the light and the dark theme

### Requirement: Self-hosted Inter
The console SHALL load the Inter font from its own origin, without any third-party request, and fall back to `system-ui` while it loads.

#### Scenario: Font served locally
- **WHEN** the built console is loaded
- **THEN** the only font request goes to the console origin, the Content-Security-Policy `font-src 'self'` is unchanged, and the body text computes to the Inter family once the font has loaded

