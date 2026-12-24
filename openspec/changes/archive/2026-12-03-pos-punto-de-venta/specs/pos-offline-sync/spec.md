## ADDED Requirements

### Requirement: Shift-start catalog caching
The system SHALL cache the active sucursal's product catalog and prices into local IndexedDB storage when a cashier opens a shift ("Abrir Turno") while online, and SHALL block opening a shift while offline with no existing cache.

#### Scenario: Opening a shift online
- **WHEN** a cashier opens a shift while the terminal is online
- **THEN** the system SHALL fetch and store the active sucursal's current product catalog and prices in IndexedDB

#### Scenario: Opening a shift offline with no prior cache
- **WHEN** a cashier attempts to open a shift while offline and no catalog was previously cached on this terminal
- **THEN** the system SHALL prevent the shift from opening and SHALL inform the cashier a connection is required

#### Scenario: Opening a shift offline with an existing cache
- **WHEN** a cashier opens a shift while offline and a catalog was cached on this terminal in a prior online session
- **THEN** the system SHALL allow the shift to open using the previously cached catalog

### Requirement: Folio range reservation
The system SHALL reserve an exclusive block of sequential folios per `{sucuId, cajaId, tipvId}` from the backend when a shift opens online, so concurrent terminals never generate colliding folios while offline.

#### Scenario: Reserving a folio block at shift open
- **WHEN** a cashier opens a shift online
- **THEN** the system SHALL request a folio range reservation scoped to that terminal's sucursal, caja, and sale type before allowing offline sales

#### Scenario: Offline folio block exhausted
- **WHEN** a terminal is offline and has consumed every folio in its reserved block
- **THEN** the system SHALL queue further sales with a locally-flagged placeholder folio and SHALL assign a real reserved folio only when connectivity returns

### Requirement: Local-first sale writes and sync queue
The system SHALL write every completed sale to a local outbox before or independently of network availability, and SHALL sync pending outbox entries to the existing `saveVenta` endpoint automatically when connectivity returns, relying on `saveVenta`'s existing folio-uniqueness check as the retry-safety mechanism.

#### Scenario: Completing a sale while offline
- **WHEN** a cashier completes a sale while the terminal has no network connectivity
- **THEN** the system SHALL store the sale in the local outbox as pending and SHALL allow the cashier to continue selling

#### Scenario: Connectivity restored
- **WHEN** the terminal regains connectivity while pending sales exist in the outbox
- **THEN** the system SHALL automatically submit each pending sale to `saveVenta` and mark it synced on success

#### Scenario: Duplicate sync attempt
- **WHEN** a sync retry re-submits a sale that was already successfully recorded by a previous attempt
- **THEN** the system SHALL treat the resulting duplicate-folio rejection from `saveVenta` as confirmation of prior success and mark the outbox entry synced, without creating a duplicate sale
