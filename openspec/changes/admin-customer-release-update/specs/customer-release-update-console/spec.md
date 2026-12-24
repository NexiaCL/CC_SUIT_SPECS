## ADDED Requirements

### Requirement: The tenant detail shows the versions of an active customer
The tenant detail of the ADMIN console SHALL show a "Versiones" panel for a tenant whose status is `active` and a user with `tenant.provisioning.read`, listing for each release unit its current version and the latest published version, and the open or last update with its status. It SHALL NOT show the panel for a tenant in any other status.

#### Scenario: A sales user opens dealer
- **WHEN** a sales user opens the active tenant `dealer`
- **THEN** the panel lists the four units with current and latest versions and offers no update action

#### Scenario: A tenant still provisioning
- **WHEN** the tenant is `provisioning`
- **THEN** the provisioning panel is shown and the "Versiones" panel is not

### Requirement: Staff choose the target per unit with "update all to latest" as default
For a user with `tenant.release.update`, each unit SHALL offer "Mantener", "Última publicada" and "Versión específica" with a text field, and every unit SHALL start at "Última publicada". A unit whose latest equals its current version SHALL show that it is up to date.

#### Scenario: Default choice
- **WHEN** a support user opens the panel
- **THEN** every unit is set to "Última publicada" and "Revisar cambios" is enabled

#### Scenario: Explicit version
- **WHEN** the user picks "Versión específica" for `web` and types a version
- **THEN** the request sent to the preview names that version for `web` and `latest` for the units left at the default

### Requirement: The update is confirmed on a preview
"Revisar cambios" SHALL call the preview and show the units that change (current to target), the steps that will run with their existing labels, and the warnings in Spanish. "Confirmar actualización" SHALL send the target release of that preview, SHALL be disabled and busy while the request is in flight, and SHALL be unavailable when nothing changes. When the answer is `PREVIEW_STALE` the console SHALL say that the versions changed and show the new preview. Every refusal code SHALL show its message and reference.

#### Scenario: Preview then confirm
- **WHEN** the user reviews and confirms a web update of `dealer`
- **THEN** the preview lists `web` and the steps `pin-release`, `tenant-admin-web`, `smoke-checks`, one update request carries the previewed target, and the panel shows the update `pending`

#### Scenario: A double click
- **WHEN** the user clicks "Confirmar actualización" twice quickly
- **THEN** one request is sent

#### Scenario: Nothing to update
- **WHEN** the preview has no changed unit
- **THEN** the panel says the customer is up to date and offers no confirmation

### Requirement: The progress of an update is followed until it ends
The panel SHALL show the steps of the open or last update with status, time and sanitized error, using the same step list as the provisioning panel, SHALL ask for the update every 5 seconds until it is `succeeded` or `failed`, SHALL announce step changes in a polite live region, and SHALL stop polling when it is destroyed.

#### Scenario: An update succeeds
- **WHEN** the last step succeeds
- **THEN** the panel shows the update `succeeded`, the new current versions, and stops polling

### Requirement: A failed update offers retry and rollback
For a failed update and a user with `tenant.release.update`, the panel SHALL offer "Reintentar" (the retry route) and "Volver a las versiones anteriores", which fills each changed unit with its `from_versions` value as an explicit version and opens the preview. It SHALL explain that the customer may run mixed versions until one of them succeeds.

#### Scenario: Retry
- **WHEN** the user presses "Reintentar" on an update failed at `tenant-admin-web`
- **THEN** the update goes back to `pending` and the panel resumes polling

#### Scenario: Rollback
- **WHEN** the user presses "Volver a las versiones anteriores"
- **THEN** the preview shows the previous versions of the changed units as the target

### Requirement: The panel lists the last updates
The panel SHALL list the last 10 updates of the customer, newest first, with the date, the staff member, the changed units, the from and to release and the status.

#### Scenario: History after a rollback
- **WHEN** a customer had a failed update and a rollback
- **THEN** both appear, the rollback first, each with its from and to release
