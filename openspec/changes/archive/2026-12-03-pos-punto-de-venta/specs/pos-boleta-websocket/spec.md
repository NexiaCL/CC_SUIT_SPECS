## ADDED Requirements

### Requirement: Boleta provider configuration
The system SHALL let a tenant admin configure a WebSocket electronic-receipt ("boleta") provider (server URL and auth token) from the Configuración POS screen, and SHALL let the admin test the connection before saving.

#### Scenario: Saving provider configuration
- **WHEN** a tenant admin enters a WebSocket server URL and auth token and saves the configuration
- **THEN** the system SHALL persist the configuration for the tenant via `services-api-maestra`'s `config/pos` endpoint

#### Scenario: Testing the connection
- **WHEN** a tenant admin clicks "Probar Conexión" with a URL and token entered
- **THEN** the system SHALL attempt a WebSocket connection to that URL and SHALL display the resulting connection status to the admin

### Requirement: Real-time boleta issuance at checkout
The system SHALL request an electronic boleta synchronously over the configured WebSocket connection at tender time when the terminal is online and the provider is reachable, and SHALL include the returned boleta reference on the printed ticket.

#### Scenario: Boleta obtained successfully
- **WHEN** a cashier completes a sale while online and the configured boleta provider responds successfully over the WebSocket connection
- **THEN** the system SHALL attach the returned boleta reference to the sale before printing the ticket

#### Scenario: Boleta provider unreachable
- **WHEN** a cashier completes a sale and the configured boleta provider does not respond or the terminal is offline
- **THEN** the system SHALL complete and print the sale with a "boleta pendiente" state and SHALL retry boleta issuance once connectivity to the provider is available

### Requirement: Separation from SAP batch invoicing
The system SHALL NOT modify, read, or write any of `services-api-ventas`'s existing SAP batch e-invoicing fields or endpoints (`esenvsapId`, `envsapexId`, `invoiceRespSap`, `paymentRespSap`, and related batch query methods) as part of the boleta WebSocket flow.

#### Scenario: POS sale does not affect SAP batch fields
- **WHEN** a POS sale is recorded, with or without a successful boleta from the WebSocket provider
- **THEN** the sale's SAP batch invoicing fields SHALL remain unset by the POS flow and unaffected by it
