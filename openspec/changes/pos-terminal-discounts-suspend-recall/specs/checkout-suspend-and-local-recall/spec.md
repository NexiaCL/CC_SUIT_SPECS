# Capability: checkout-suspend-and-local-recall

`features/checkout` (files `suspend-*`, `recall-*`). Suspend, publish, recall of an own sale, the blocked-sale case. Design D2, D3, D4.

## ADDED Requirements

### Requirement: Suspend writes first and publishes after
`F6` SHALL, for a `DRAFT` sale with an active line, transition to `SUSPENDED`, save it in one `store.transaction`, clear the cart and return focus to the scan field, and only after the commit attempt to publish the summary with version `suspend.count`; a publish failure SHALL NOT undo the suspension.

#### Scenario: Suspend with a label
- **WHEN** the cashier presses `F6`, types `Maria` and Enter on a 2-line sale
- **THEN** the stored status SHALL be `SUSPENDED`, `suspend.count` 1, `suspend.label` `Maria`, the cart SHALL be empty and focus SHALL be in the scan field

#### Scenario: Branch server down
- **WHEN** the publish fails with a transport error
- **THEN** the sale SHALL stay `SUSPENDED`, `publishedVersion` SHALL stay null and a later `retryPublish()` with the server up SHALL publish version 1 and set `publishedVersion` to 1

#### Scenario: No branch server configured
- **WHEN** the configuration has no branch server address
- **THEN** no request SHALL be made and no error SHALL show

#### Scenario: Empty cart
- **WHEN** `F6` is pressed with no active line
- **THEN** the command SHALL be disabled

#### Scenario: Tender captured
- **WHEN** the sale has a captured tender
- **THEN** `F6` SHALL be disabled with the reason text

#### Scenario: From tendering without a tender
- **WHEN** the sale is `TENDERING` with `tenderCount` 0
- **THEN** `F6` SHALL ask to return to the cart, then suspend

#### Scenario: Retry cadence
- **WHEN** a sale stays unpublished and a fake timer advances 60 s three times
- **THEN** `retryPublish()` SHALL run 3 times and handle at most 5 sales per run

### Requirement: A blocked sale can be suspended and finished later
A sale for which no signing instance is reachable SHALL stay `DRAFT` (or `TENDERING` with no tender) and `F6` SHALL work; recalling it later with a ready gateway SHALL let the sale proceed with the same sale key.

#### Scenario: No instance
- **WHEN** the fiscal gateway is `UNAVAILABLE_FISCAL_GATEWAY` and the cart has 2 lines
- **THEN** suspending SHALL succeed and the recalled sale SHALL have the same `saleId`, `sequence` and lines

#### Scenario: Completed after the instance returns
- **WHEN** the recalled sale is taken through the test completion helper with a ready test signer
- **THEN** it SHALL complete once with the original sale key

### Requirement: Recall list of this terminal
`F7` SHALL list the terminal's `SUSPENDED` sales, newest first, with label (or the time), line count, total and age, and SHALL support arrows, Enter to recall, Delete to cancel (with confirmation), Escape to close, a loading state and an error with retry.

#### Scenario: Order and content
- **WHEN** three sales were suspended at 10:01, 10:05 and 10:09
- **THEN** the list SHALL show them in the order 10:09, 10:05, 10:01 with their totals

#### Scenario: Recall an unpublished sale
- **WHEN** a sale with `publishedVersion` null is recalled
- **THEN** it SHALL resume locally with no network call and its lines SHALL fill the cart

#### Scenario: Cancel a suspended sale
- **WHEN** Delete is pressed and then Enter on the confirmation
- **THEN** the sale SHALL be `CANCELLED` and its sequence SHALL stay used

#### Scenario: Recalled with a changed price
- **WHEN** the replica changed the butter price after the suspension
- **THEN** the recalled sale SHALL carry the new `entryVersionNo` on its lines and the notice "prices were recalculated" SHALL show

#### Scenario: Recalled sale takes the active till
- **WHEN** a sale suspended under till `T-1` is recalled after the till `T-2` was opened
- **THEN** the resumed body SHALL have `tillId` `T-2`

#### Scenario: Recalling while the cart has lines
- **WHEN** the cart already has a sale in progress
- **THEN** the recall command SHALL be disabled until the sale is suspended or completed

### Requirement: Own published sale resumes through a claim
Recalling an own published sale SHALL, when the branch server answers, claim it, resume it in the store and complete the claim; on `DENIED` it SHALL refuse; when the server does not answer within 3,000 ms it SHALL resume locally.

#### Scenario: Normal
- **WHEN** an own sale published at version 1 is recalled with the server up
- **THEN** the server SHALL see a claim by this terminal and then its completion, the sale SHALL be `DRAFT` locally, and the list SHALL no longer show the entry

#### Scenario: Held by another terminal
- **WHEN** another terminal holds a live claim
- **THEN** the recall SHALL be refused with `checkout.recall.heldBy` naming the last 6 characters of that terminal id and the lease end, and the local sale SHALL stay `SUSPENDED`

#### Scenario: Server silent
- **WHEN** the server does not answer within 3,000 ms
- **THEN** the sale SHALL resume locally and the report of the test SHALL note the E5 residual risk

#### Scenario: Re-suspend
- **WHEN** the resumed sale is suspended again
- **THEN** version 2 SHALL be published and `publishedVersion` SHALL become 2 (the reference server answers 200 but does not list the sale again until E5 D12 says a higher version re-lists it; the sale stays recallable locally and is never offered for retirement by absence: design, differences item 2)
