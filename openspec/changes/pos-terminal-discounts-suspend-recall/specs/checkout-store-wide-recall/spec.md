# Capability: checkout-store-wide-recall

`features/checkout` (`suspended-sales.client.ts`, recall dialog second group). Claims, rebuild as a new sale, reconcile, offline rule. Design D3, D5 to D7. Protocol: E5 design D12, routes 5 to 9.

## ADDED Requirements

### Requirement: Offline rule
When the branch server is not configured or does not answer `GET /sync/v1/suspended-sales` within 3,000 ms, the dialog SHALL show only this terminal's sales with the text `checkout.recall.localOnly` and SHALL take no claim.

#### Scenario: Offline recall is local only
- **WHEN** the in-memory server is stopped and the dialog opens
- **THEN** only the local group SHALL show, the text SHALL show, and no claim request SHALL be sent

#### Scenario: Cloud answers NOT_SUPPORTED
- **WHEN** the base URL answers 404 `NOT_SUPPORTED` for route 6
- **THEN** the dialog SHALL behave as local only

#### Scenario: Slow server does not block the local group
- **WHEN** the server answers after 2,500 ms
- **THEN** the local group SHALL be visible at once and the store group SHALL appear when the answer arrives

### Requirement: Recall another terminal's sale as a new sale
Recalling an entry of another terminal SHALL claim it, require `summary.items`, check `sale.recall.any` (approval through the requester when not granted), start a **new** sale, rebuild its lines through `CatalogueCache.resolvePresentation` and `addLineFromResolution`, save the new draft, and only then complete the claim (retried up to 3 times 1 s apart).

#### Scenario: Recall at another lane
- **WHEN** terminal B recalls the two-line sale suspended by terminal A
- **THEN** B's store SHALL hold a new `DRAFT` sale with a new sequence and UUID and the same 2 presentations and quantities, A's entry SHALL be gone from the server list, and the claim SHALL be `COMPLETED`

#### Scenario: Prices recalculated
- **WHEN** B's replica has another price for a line
- **THEN** the notice "prices were recalculated" SHALL show and the totals SHALL be B's

#### Scenario: Cashier without the permission
- **WHEN** a cashier recalls another terminal's sale and the requester returns null
- **THEN** the claim SHALL be released and the dialog SHALL show `checkout.error.approvalRequired`

#### Scenario: Not transferable
- **WHEN** the entry's `summary.items` is null (41 lines)
- **THEN** the dialog SHALL show `checkout.recall.notTransferable` and the claim SHALL be released at once

#### Scenario: Unknown presentation
- **WHEN** one item is not in B's replica
- **THEN** the new draft SHALL be cancelled, the claim released, and the error SHALL name the failing code

#### Scenario: Complete fails
- **WHEN** the completion request fails 3 times
- **THEN** the new draft SHALL stay saved, a warning SHALL show, and the claim SHALL expire on the server by its lease (900 s)

### Requirement: First claim wins
A claim by a second terminal while a live claim exists SHALL be shown as denied with the holder's short id and the lease end, and SHALL change nothing.

#### Scenario: Two terminals
- **WHEN** terminals B and C claim the same entry in that order
- **THEN** B SHALL be `GRANTED` and C SHALL see `checkout.recall.heldBy` and no draft SHALL be created at C

#### Scenario: Lease expired
- **WHEN** B's claim expired (900 s) and C claims
- **THEN** C SHALL be `GRANTED`

### Requirement: The original terminal retires its copy
When the list is reachable, an own published `SUSPENDED` sale that is absent from the list SHALL be offered for local cancellation with its lines shown and a confirmation; an own sale present with a claim held by another terminal SHALL be marked "being recalled" and SHALL not be resumable.

#### Scenario: Recalled elsewhere
- **WHEN** B completed the recall of A's published sale and A opens the dialog
- **THEN** A SHALL be asked to cancel its copy, and on confirmation the sale SHALL be `CANCELLED` with an event log entry `sale.suspended.retired` and reason `RECALLED_ELSEWHERE`

#### Scenario: Keep it
- **WHEN** A presses Escape on the confirmation
- **THEN** the sale SHALL stay `SUSPENDED` locally

#### Scenario: Never published
- **WHEN** an own sale has `publishedVersion` null
- **THEN** it SHALL never be offered for retirement

### Requirement: The client uses the contract
`suspended-sales.client.ts` SHALL implement routes 5 to 9 of `routes.json` with the E5 request and response types, send `X-Sync-Api-Version: 1`, treat a 426 as `REJECTED` with the text "update required", use the fetch from `createLanFetch` of P04 (no proof code of its own), never log a body or summary, and accept no base URL other than the branch server's.

#### Scenario: Against the in-memory server
- **WHEN** the client publishes, lists, claims, releases and completes against `createInMemorySyncServer({role: 'BRANCH'})`
- **THEN** each answer SHALL match the E5 table (200, 200, `GRANTED`, 200, 200) and the list SHALL show the entry until completion

#### Scenario: Wrong owner
- **WHEN** terminal B tries to publish a sale of terminal A
- **THEN** the client SHALL surface `REJECTED` (403 `FORBIDDEN`)

#### Scenario: Version 426
- **WHEN** the server answers 426 `UNSUPPORTED_API_VERSION`
- **THEN** the dialog SHALL show "update required" and the local group SHALL still work

#### Scenario: Route table equality
- **WHEN** the test compares the client's routes with `contracts/sync-v1/routes.json`
- **THEN** the five recall routes SHALL be equal in method and path template

#### Scenario: No secrets in logs
- **WHEN** a full publish, list, claim, complete cycle runs with a spy logger
- **THEN** no log call SHALL contain the summary, a claim id or a token
