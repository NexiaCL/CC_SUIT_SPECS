# Capability: device-revocation-list

Versioned list of revoked device credentials per tenant and store, written by the tenant administrator and read by the branch server (P15) and terminals. Routes 12 and 13, design D5. The branch server blocks a device on the LAN with it (E1 D13 item 4).

## ADDED Requirements

### Requirement: Create and lift a revocation
`POST /pos/v1/device-revocations` (tenant administrator) SHALL accept `{storeId, nodeId, nodeType, generation, reason?}` (closed body; `nodeType` `terminal` or `branch_server`; `generation` integer 1 or more; `reason` at most 120 characters), insert an entry with a new `revocationId`, set its `version` to the incremented `device_revocation_version` and answer 201. `POST .../{revocationId}/lifting` SHALL set `lifted_at`, assign a new `version` and answer 200; a repeat SHALL answer 200 and not change the version. A tenant SHALL hold at most 200 entries that are not lifted.

#### Scenario: Create
- **WHEN** an administrator revokes terminal `T1` generation 3 of `STORE_1`
- **THEN** the answer SHALL be 201, `device_revocation_version` SHALL have increased by 1 and `pos_directory_audit` SHALL hold an action `device.revoked`

#### Scenario: Lift is idempotent
- **WHEN** the same entry is lifted twice
- **THEN** both answers SHALL be 200 and the version SHALL have increased once by the lift

#### Scenario: Limit
- **WHEN** 200 entries are active (lowered limit 3 in the unit test) and one more is created
- **THEN** the answer SHALL be 409 `REVOCATION_LIMIT_REACHED`

#### Scenario: Body validation
- **WHEN** `generation` is 0, `nodeType` is `server`, or `reason` has 121 characters
- **THEN** each SHALL be answered 422 `VALIDATION_FAILED`

### Requirement: Read since a version
`GET /pos/v1/stores/{storeId}/device-revocations?since=<n>` SHALL accept a device token of that store (same checks as the snapshot route) and return `{apiVersion:"1", version, entries, hasMore}` with the entries of that store whose `version` is above `since` (default 0), ascending by `version`, at most 200, including entries lifted within the last 30 days. `version` SHALL be the highest `version` among the returned entries, or the tenant counter when there are none.

#### Scenario: Incremental read
- **WHEN** 3 entries exist with versions 1, 2, 3 and a client asks `since=1`
- **THEN** the answer SHALL hold the entries of versions 2 and 3 and `version` 3

#### Scenario: Paging
- **WHEN** 250 entries exist and the client asks `since=0`, then `since=<version of the first answer>`
- **THEN** the first answer SHALL hold 200 entries with `hasMore` true and the second SHALL hold 50 with `hasMore` false

#### Scenario: Other store's entries
- **WHEN** an entry exists for `STORE_2` and `STORE_1` asks
- **THEN** the entry SHALL not appear

#### Scenario: Lifted entry old enough
- **WHEN** an entry was lifted 31 days ago
- **THEN** it SHALL not appear in a read with `since=0`

### Requirement: Tenant isolation
The revocation table SHALL be tenant scoped with forced RLS and registered in the isolation harness.

#### Scenario: Cross-tenant read
- **WHEN** `TEN_B` token asks for the same `storeId` value as an entry of `TEN_A`
- **THEN** the answer SHALL hold 0 entries
