# master-catalogue-admin-api Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Endpoint set
The API SHALL expose the following endpoints under `/v1`, all tenant-scoped from the token:

| Method and path | Purpose |
|---|---|
| `POST /units`, `GET /units`, `GET /units/{id}`, `PATCH /units/{id}`, `POST /units/{id}/retire` | Units of measure |
| `POST /categories`, `GET /categories`, `GET /categories/{id}`, `PATCH /categories/{id}`, `POST /categories/{id}/retire` | Categories |
| `POST /products`, `GET /products`, `GET /products/{id}`, `PATCH /products/{id}`, `POST /products/{id}/retire` | Products with nested default variant and presentations |
| `POST /products/{id}/variants`, `GET /products/{id}/variants`, `PATCH /variants/{id}` | Variants |
| `POST /variants/{id}/presentations`, `GET /presentations/{id}`, `PATCH /presentations/{id}`, `POST /presentations/{id}/retire` | Presentations |
| `GET /presentations/{id}/base-quantity?quantity=` | Pure conversion using the library |
| `POST /products/{id}/tax-assignments`, `GET /products/{id}/tax-assignments`, `GET /products/{id}/tax?country=&at=` | Tax |
| `POST /attribute-definitions`, `GET /attribute-definitions`, `PATCH /attribute-definitions/{id}`, `POST /attribute-definitions/{id}/retire` | Attributes |

There SHALL be no `DELETE` route and no route to set a store, price, barcode or cost.

#### Scenario: Route inventory
- **WHEN** the deployed route list is compared with the OpenAPI file `openapi/master.v1.yaml`
- **THEN** they SHALL be identical and no `DELETE` method SHALL exist

### Requirement: Authentication, authorization and tenant source
Every request SHALL carry a valid token. Reads need `catalogue:read`, writes need `catalogue:write` (working names). The tenant SHALL come only from the token claim.

#### Scenario: No token
- **WHEN** a request has no token
- **THEN** the response SHALL be 401 `UNAUTHORIZED`

#### Scenario: Read-only scope tries to write
- **WHEN** a token with only `catalogue:read` calls `POST /v1/products`
- **THEN** the response SHALL be 403 `FORBIDDEN` and nothing SHALL be written

#### Scenario: Body tenant ignored
- **WHEN** a T-A request body contains `tenantId` of T-B
- **THEN** the data SHALL be written to T-A, or the request rejected as `VALIDATION_ERROR` for the unknown field, never written to T-B

### Requirement: Response and error model
Successful responses SHALL be `{ data, message }`. Errors SHALL be `{ message, code, details? }` with these statuses: 400 malformed input, 401, 403, 404 not found (including another tenant's id), 409 conflict, 422 domain rule violation, 428 missing precondition.

#### Scenario: Rule violation shape
- **WHEN** a presentation with `base_quantity` "0.2505" is posted on a kg product
- **THEN** the response SHALL be 422 with `code` `NOT_MULTIPLE_OF_RESOLUTION` and `details.hint` `CHOOSE_FINER_BASE_UNIT`

#### Scenario: Malformed JSON
- **WHEN** the body is not valid JSON
- **THEN** the response SHALL be 400 `VALIDATION_ERROR`

### Requirement: Decimals are strings
Quantities, factors and decimal attribute values SHALL be sent and returned as strings. Quantities SHALL be returned with exactly 6 fractional digits and factors with 9.

#### Scenario: JSON number refused
- **WHEN** a request sends `"baseQuantity": 0.25`
- **THEN** the response SHALL be 400 `DECIMAL_MUST_BE_STRING`

#### Scenario: Canonical output
- **WHEN** a presentation was created with `"baseQuantity": "0.25"`
- **THEN** it SHALL be returned as "0.250000" and a unit factor of 1000 as "1000.000000000"

### Requirement: Optimistic concurrency
Responses SHALL include `rowVersion`. `PATCH` and `retire` requests SHALL carry `If-Match` with the `rowVersion`. A mismatch SHALL give 409 `VERSION_CONFLICT`, a missing header 428 `PRECONDITION_REQUIRED`.

#### Scenario: Stale update
- **WHEN** two clients read a presentation at `rowVersion` 5 and both PATCH its name
- **THEN** the first SHALL succeed and the second SHALL receive 409 `VERSION_CONFLICT`

#### Scenario: Missing header
- **WHEN** a PATCH has no `If-Match`
- **THEN** the response SHALL be 428

### Requirement: Listing, filters and pagination
List endpoints SHALL use keyset pagination (`limit` default 50, maximum 200, opaque `cursor`), exclude retired rows unless `status=RETIRED` or `status=ALL` is given, and support `q` (name or code prefix, case-insensitive) on products.

#### Scenario: Pages
- **WHEN** a tenant has 120 products and `limit=50` is used
- **THEN** three pages SHALL return 50, 50 and 20 products with no duplicates or gaps

#### Scenario: Limit too large
- **WHEN** `limit=1000`
- **THEN** the response SHALL be 400 `VALIDATION_ERROR`

#### Scenario: Cursor of another tenant
- **WHEN** a cursor produced for T-A is used by T-B
- **THEN** the response SHALL be 400 `INVALID_CURSOR`

### Requirement: Mutation hook
Every mutating operation SHALL call `MutationObserver.record` once per changed row inside the same transaction. A failure of the observer SHALL roll the mutation back.

#### Scenario: One call per row
- **WHEN** a product with one default variant and two presentations is created
- **THEN** the observer SHALL be called 4 times (product, variant, two presentations) with entity type, id, operation `CREATE`, actor and correlation id

#### Scenario: Observer failure
- **WHEN** the observer throws during a retire
- **THEN** no row SHALL change

### Requirement: Cross-tenant isolation at the API
For every endpoint that takes an id, an id of another tenant SHALL be indistinguishable from an unknown id.

#### Scenario: Isolation sweep
- **WHEN** a T-B token calls each id-based `GET`, `PATCH` and `retire` route with ids of T-A rows
- **THEN** every response SHALL be 404 `NOT_FOUND` and no T-A row SHALL change

#### Scenario: List isolation
- **WHEN** T-B lists units, categories, products, attribute definitions
- **THEN** no T-A row SHALL appear

### Requirement: Mandatory end-to-end scenarios through the API
The three brief cases SHALL be verifiable through the public API.

#### Scenario: Butter 250 g (table-driven)
- **WHEN** a tenant with the template units creates product BUT (base `kg`) with presentations BUT-S-KG (1.000000, `can_buy`), BUT-S-250 (0.250000, label 250 g, `can_sell`, default sale) and BUT-S-BLK10 (10.000000, `can_buy`)
- **THEN** `base-quantity?quantity=3` on BUT-S-250 SHALL return "0.750000", `quantity=12` SHALL return "3.000000", and `quantity=1` on BUT-S-BLK10 SHALL return "10.000000"
- **AND** PATCH of `baseUomId` SHALL return 422 `IMMUTABLE_FIELD`
- **AND** adding a presentation with `baseQuantity` "0.2505" SHALL return 422 `NOT_MULTIPLE_OF_RESOLUTION`

#### Scenario: Box of 12 and pack of 6 (table-driven)
- **WHEN** product TOM (base `unit`) has TOM-D-1 (1), TOM-D-6 (6) and TOM-D-12 (12)
- **THEN** `base-quantity?quantity=3` on TOM-D-6 SHALL return "18.000000" and `quantity=2` on TOM-D-12 SHALL return "24.000000"
- **AND** retiring TOM-D-12 and repeating the query SHALL still return "24.000000" with status `RETIRED`

#### Scenario: Product without base presentation
- **WHEN** a product is posted without an active presentation of `baseQuantity` "1"
- **THEN** the response SHALL be 422 `NO_BASE_PRESENTATION`

