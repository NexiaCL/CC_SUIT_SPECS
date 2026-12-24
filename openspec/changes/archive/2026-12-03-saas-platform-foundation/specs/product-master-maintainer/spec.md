## ADDED Requirements

### Requirement: Product CRUD independent of SAP
The system SHALL allow creating, reading, updating, and deleting products directly in the `cc_maestra` database without requiring an active SAP B1 connection. Products SHALL be stored in a local `products` table managed by cc_maestra.

#### Scenario: Create product without SAP
- **WHEN** a user submits a new product with required fields (code, name, unit, category) and SAP is not configured for the tenant
- **THEN** the product is saved to the local `products` table and HTTP 201 is returned

#### Scenario: Create product with SAP enabled
- **WHEN** a user submits a new product and SAP B1 is configured for the tenant
- **THEN** the product is saved locally AND sent to SAP B1; if SAP fails, the local save is preserved and the SAP error is logged

#### Scenario: Read product list
- **WHEN** a user requests `GET /products`
- **THEN** the system returns all active products for the tenant, paginated (default page size 50)

#### Scenario: Update product
- **WHEN** a user submits updated product fields via `PUT /products/{code}`
- **THEN** the local record is updated; if SAP is enabled, an update is also sent to SAP B1

#### Scenario: Delete product (soft delete)
- **WHEN** a user requests `DELETE /products/{code}`
- **THEN** the product is marked as inactive (`active = false`); it does not appear in list queries but its history is preserved

---

### Requirement: Product fields
Each product SHALL have: `code` (unique per tenant, required), `name` (required), `description` (optional), `unit` (required, e.g., UN, KG, MT), `category` (optional), `price` (optional, decimal), `active` (boolean, default true), `sap_item_code` (optional, populated when synced with SAP).

#### Scenario: Product code uniqueness per tenant
- **WHEN** a user attempts to create a product with a code that already exists for the tenant
- **THEN** the system returns HTTP 409 with error message "Product code already exists"

#### Scenario: Missing required fields
- **WHEN** a user submits a product creation request without `code` or `name` or `unit`
- **THEN** the system returns HTTP 400 with field-level validation errors

---

### Requirement: Product search and filter
The product list endpoint SHALL support filtering by: name (partial text match), category, active status, and SAP sync status. It SHALL support sorting by name, code, and creation date.

#### Scenario: Filter by name partial match
- **WHEN** user requests `GET /products?name=mesa`
- **THEN** the response includes only products whose name contains "mesa" (case-insensitive)

#### Scenario: Filter by category
- **WHEN** user requests `GET /products?category=muebles`
- **THEN** the response includes only products in the "muebles" category

---

### Requirement: Product admin UI in cc-config-front
The cc-config-front SHALL provide a product maintainer screen with: paginated list, search bar, create/edit form, and delete (soft) action. Access is restricted to users with the `admin` or `product_manager` role.

#### Scenario: Admin accesses product maintainer
- **WHEN** an authenticated user with `admin` role navigates to /config/products
- **THEN** the product list is displayed with search, create, and edit actions available

#### Scenario: Non-admin accesses product maintainer
- **WHEN** an authenticated user without `admin` or `product_manager` role navigates to /config/products
- **THEN** the system redirects to an unauthorized page (HTTP 403)

---

### Requirement: SAP sync status per product
When SAP B1 is enabled, each product SHALL display its SAP sync status: `synced`, `pending`, `error`. Products created before SAP was configured SHALL have status `pending` until manually triggered or batch-synced.

#### Scenario: Product synced to SAP successfully
- **WHEN** a product is created or updated and SAP B1 responds with 200
- **THEN** the product's `sap_sync_status` is set to `synced` and `sap_item_code` is stored

#### Scenario: Product SAP sync fails
- **WHEN** a product update is sent to SAP B1 and SAP returns an error
- **THEN** the local update is preserved, `sap_sync_status` is set to `error`, and the error message is stored in `sap_sync_error`

#### Scenario: Batch re-sync pending products
- **WHEN** an admin triggers `POST /products/sync-sap`
- **THEN** the system sends all products with `sap_sync_status = pending | error` to SAP B1 sequentially and updates their statuses
