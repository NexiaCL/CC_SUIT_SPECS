# Capability: supplier-reference

The master keeps a minimal supplier reference so that a variant can name a preferred supplier and
the purchase presentation the supplier invoices. It is not a supplier module.

## ADDED Requirements

### Requirement: Supplier reference
The master SHALL keep `supplier_ref` rows per tenant with `code` (required, unique per tenant),
`name`, `external_key` (optional), `status` and `row_version`. The master SHALL NOT offer supplier
contacts, terms, purchase documents, receipts or payments.

#### Scenario: Create a supplier reference
- **WHEN** a user creates a supplier with code "FOODS-B" and name "Foods B"
- **THEN** one `supplier_ref` SHALL exist for the tenant with status active

#### Scenario: Duplicate code in one tenant
- **WHEN** a second supplier with code "FOODS-B" is created in the same tenant
- **THEN** the master SHALL reject it

#### Scenario: Same code in two tenants
- **WHEN** tenant B creates a supplier with code "FOODS-B" while tenant A has one
- **THEN** the master SHALL accept it and SHALL NOT reveal that tenant A uses the code

#### Scenario: No purchase endpoints
- **WHEN** the deployed API description is inspected
- **THEN** it SHALL contain no route for purchase orders, goods receipts or supplier payments

### Requirement: Variant supplier link
The master SHALL keep `variant_supplier` rows binding a variant to a supplier and to the purchase
presentation the supplier invoices. The presentation SHALL belong to the same variant and tenant.
The link SHALL be unique per (`tenant_id`, `variant_id`, `supplier_id`, `purchase_presentation_id`).
`last_purchase_price` is per purchase presentation. The receipt cost per base unit SHALL be computed
by CR-1 and SHALL NOT be stored on the link.

#### Scenario: Link with a purchase presentation (tomato)
- **WHEN** variant TOM-D is linked to supplier "Foods B" with purchase presentation T12 (base quantity 12) and last purchase price 7,200
- **THEN** the link SHALL be stored and the computed cost per base unit SHALL be 600.000000

#### Scenario: Presentation of another variant
- **WHEN** a link names a purchase presentation that belongs to a different variant
- **THEN** the master SHALL reject it

#### Scenario: Duplicate link
- **WHEN** the same (variant, supplier, purchase presentation) is linked twice
- **THEN** the master SHALL reject the second

#### Scenario: Negative purchase price
- **WHEN** a link carries a negative `last_purchase_price`
- **THEN** the master SHALL reject it (V12)

### Requirement: One preferred supplier per variant
The master SHALL allow at most one active link with `is_preferred` true per variant. Setting a new
preferred link SHALL clear the previous one in the same transaction. A preferred supplier is a
reference only and SHALL NOT change any cost.

#### Scenario: Preferred supplier changes
- **WHEN** link L2 is marked preferred while L1 is preferred for the same variant
- **THEN** L2 SHALL be preferred, L1 SHALL not be, and exactly one preferred link SHALL remain

#### Scenario: Database blocks two preferred links
- **WHEN** a direct insert creates a second preferred active link for one variant
- **THEN** the partial unique index SHALL reject it

#### Scenario: Preferred supplier does not change cost
- **WHEN** the preferred supplier of a variant changes
- **THEN** no `cost_record` or `cost_event` row SHALL change

### Requirement: Retire, not delete
Suppliers and links SHALL be retired by status and SHALL NOT be physically deleted while a
`cost_event` references them. A retired supplier SHALL remain readable.

#### Scenario: Retire a referenced supplier
- **WHEN** a supplier referenced by a cost event is retired
- **THEN** the row SHALL stay readable with status retired and the event SHALL still resolve it

### Requirement: Supplier data stays off terminals (C6)
`supplier_ref` and `variant_supplier` SHALL be flagged not terminal-visible.

#### Scenario: Registry flag
- **WHEN** the terminal-visibility registry is read
- **THEN** both supplier tables SHALL be flagged not terminal-visible

### Requirement: Tenant isolation of supplier data
Supplier tables SHALL carry `tenant_id` in every key and SHALL have forced row-level security.

#### Scenario: Cross-tenant supplier read
- **WHEN** a user of tenant A requests a supplier id of tenant B
- **THEN** the master SHALL respond as if it does not exist
