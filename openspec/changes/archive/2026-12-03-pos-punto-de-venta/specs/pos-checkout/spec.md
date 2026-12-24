## ADDED Requirements

### Requirement: POS mode selection
The system SHALL provide two POS cashier interfaces — Vista Supermercado (barcode-scan-first) and Vista Moderna (search/browse-first) — both operating against a single shared cart/sale engine, reachable under the lazy route `private/pos`.

#### Scenario: Cashier opens the POS in supermarket mode
- **WHEN** a cashier navigates to the POS configured for Vista Supermercado
- **THEN** the system SHALL display a barcode-input-first interface listing scanned lines with quantity, unit price, and line total

#### Scenario: Cashier opens the POS in modern mode
- **WHEN** a cashier navigates to the POS configured for Vista Moderna
- **THEN** the system SHALL display a product search/browse interface with a category filter and a cart panel

### Requirement: Cart line management
The system SHALL let a cashier add a product to the cart by barcode scan or by search selection, adjust line quantity, and remove a line, recalculating subtotal, tax, discount, and total after every change.

#### Scenario: Add a scanned product
- **WHEN** a cashier scans a barcode matching a cached product
- **THEN** the system SHALL add a cart line for that product with quantity 1 and recalculate the cart total

#### Scenario: Adjust line quantity
- **WHEN** a cashier increments or decrements a cart line's quantity
- **THEN** the system SHALL update that line's total and the cart's overall total accordingly

#### Scenario: Scan an unrecognized barcode
- **WHEN** a cashier scans a barcode with no match in the cached product catalog
- **THEN** the system SHALL show an error to the cashier and SHALL NOT add a cart line

### Requirement: Tendering a sale
The system SHALL let a cashier select a tender method (Efectivo, Tarjeta, or Transferencia), and for Efectivo, capture the amount received and compute the change due, before completing the sale.

#### Scenario: Cash tender with change due
- **WHEN** a cashier selects Efectivo and enters a received amount greater than the cart total
- **THEN** the system SHALL display the computed change due before the cashier confirms payment

#### Scenario: Non-cash tender
- **WHEN** a cashier selects Tarjeta or Transferencia as the tender method
- **THEN** the system SHALL NOT prompt for a received-amount/change calculation and SHALL proceed to complete the sale

### Requirement: Completing a sale
The system SHALL record every completed sale through the existing `saveVenta` contract (directly when online, or via the offline queue per the `pos-offline-sync` capability when offline), and SHALL show a success confirmation offering to start a new sale or reprint the ticket.

#### Scenario: Sale completed while online
- **WHEN** a cashier confirms payment for a cart while the terminal is online
- **THEN** the system SHALL call `saveVenta` with the sale and its detail lines and SHALL show a success confirmation on acceptance

#### Scenario: Empty cart cannot be tendered
- **WHEN** a cashier attempts to open the payment flow with no lines in the cart
- **THEN** the system SHALL prevent tendering and SHALL NOT call `saveVenta`
