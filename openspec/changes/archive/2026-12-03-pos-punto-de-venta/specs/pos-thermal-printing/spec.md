## ADDED Requirements

### Requirement: Printer and ticket format configuration
The system SHALL let a tenant admin configure the thermal printer model, connection interface, and ticket format options (QR, logo, auto-cut, admin duplicate) from the Configuración POS screen, with a live preview of the resulting ticket.

#### Scenario: Changing a format option updates the preview
- **WHEN** a tenant admin toggles a ticket format option (for example, QR or logo)
- **THEN** the system SHALL update the live ticket preview to reflect the change before saving

#### Scenario: Saving printer configuration
- **WHEN** a tenant admin saves the printer model, interface, and format settings
- **THEN** the system SHALL persist the configuration for the tenant via `services-api-maestra`'s `config/pos` endpoint

### Requirement: Local print-agent contract
The system SHALL send completed-sale ticket payloads to a local print-agent process listening on `localhost`, which SHALL drive the configured thermal printer over the selected interface (USB, Ethernet, or Bluetooth).

#### Scenario: Printing after a completed sale
- **WHEN** a sale completes (online or offline-queued) and printing is enabled
- **THEN** the system SHALL send a normalized ticket payload to the local print-agent's `POST /print` endpoint

#### Scenario: Print-agent unavailable
- **WHEN** the local print-agent is not reachable on `localhost` at print time
- **THEN** the system SHALL notify the cashier that printing failed without blocking completion of the sale

### Requirement: Reprinting a ticket
The system SHALL let a cashier reprint the most recently completed sale's ticket, including an updated boleta reference if one was pending at the time of original printing.

#### Scenario: Reprint after boleta becomes available
- **WHEN** a cashier reprints a ticket whose boleta was originally "boleta pendiente" and has since been obtained
- **THEN** the system SHALL include the now-available boleta reference on the reprinted ticket
