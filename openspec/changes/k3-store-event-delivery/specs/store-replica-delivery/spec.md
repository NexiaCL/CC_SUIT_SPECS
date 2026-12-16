## ADDED Requirements

### Requirement: A store of the tenant admin reaches the master and its consoles
A store created, changed or closed in the tenant admin of a customer SHALL appear in the replica of the master of that customer, and in the store selectors of the catalogue console, without a manual step, within a few minutes (the relay runs every minute).

#### Scenario: A new store
- **WHEN** the administrator of `dealer` creates a store
- **THEN** within a few minutes `GET /v1/stores` of the master lists it and the selector of "Test a price" offers it

#### Scenario: A closed store
- **WHEN** the store is closed
- **THEN** the replica shows it as `RETIRED` and never deletes it

#### Scenario: Stores that existed before the delivery
- **WHEN** the customer is repinned to the versions of this change
- **THEN** the events kept in the outbox are published and every existing store appears in the replica

### Requirement: Delivery never mixes customers
An event of one customer SHALL only ever be sent to the queue of that customer and applied in its partition. A customer without events SHALL see no store of another.

#### Scenario: Two customers
- **WHEN** two customers create stores
- **THEN** each replica holds only its own stores
