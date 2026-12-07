# Capability: checkout-scan-and-lines

`features/checkout`. The lane screen and the line operations on top of P01. Design D1 to D4. Vitest through `ng test`; the store is `createInMemoryStore`, the catalogue the fixture of P01.

## ADDED Requirements

### Requirement: Scans are never dropped and lines are saved before they show
`CheckoutService` SHALL run every action and every scan as one operation of a FIFO queue, SHALL write the new sale body to the store before publishing it to the screen, and SHALL show the error `checkout.error.notSaved` and keep the previous body when the write fails.

#### Scenario: Burst
- **WHEN** the fake scanner emits 20 codes in the same tick
- **THEN** the cart SHALL hold 20 lines in that order and the store SHALL hold the same 20

#### Scenario: Write fails
- **WHEN** the in-memory store is told to fail the next write and a code is scanned
- **THEN** the cart SHALL be unchanged, the error text SHALL show, and the next scan SHALL work

#### Scenario: Draft created by the first line
- **WHEN** the screen opens and no code is scanned
- **THEN** no sale SHALL exist in the store and no sequence SHALL be used

#### Scenario: Sale takes the active till
- **WHEN** a `TillContext` with till `T-1` is provided and the first line is scanned
- **THEN** the stored body SHALL have `tillId` `T-1`, and with no till context (a development run) `tillId` SHALL be null

#### Scenario: Sequence after the first line
- **WHEN** the first valid code is scanned on a fresh store
- **THEN** a draft with sequence 1 SHALL exist

### Requirement: Scan, quantity prefix and unknown codes
`submitCode(text)` SHALL accept `^(?:(\d{1,4}(?:[.,]\d{1,3})?)\*)?(.+)$`, resolve the code with the vendored `resolveBarcode`, add a line, apply the prefix quantity to the new line, refuse a prefix on a scale-embedded or price-embedded code, and on `UNKNOWN_CODE` show the code text, record `UNKNOWN_CODE_SCANNED` through P01 and keep focus in the scan field.

#### Scenario: Plain scan
- **WHEN** the butter barcode is scanned
- **THEN** a line for the butter presentation with quantity `1` SHALL appear

#### Scenario: Prefix
- **WHEN** `3*` followed by the butter barcode is submitted
- **THEN** the line SHALL have `enteredQuantity` `"3"` and `baseQuantity` `"0.750000"`, and the detail row SHALL show `0,750 kg` in es-CL

#### Scenario: Prefix on a price-embedded code
- **WHEN** `2*` followed by a price-embedded code is submitted
- **THEN** no line SHALL be added and `checkout.error.prefixNotAllowed` SHALL show

#### Scenario: Unknown code
- **WHEN** a code that is not in the replica is submitted with no connection
- **THEN** the screen SHALL show "code not found" with the code, the event log SHALL gain 1 entry and the queue 1 `AUDIT_EVENT` entry of type `UNKNOWN_CODE_SCANNED`, and the scan field SHALL keep focus

#### Scenario: Long code
- **WHEN** the scanned text has 300 characters
- **THEN** it SHALL be shown cut to 64 characters, escaped, and the recorded `normalizedCode` SHALL be refused by P01 with `EVENT_PAYLOAD_INVALID` and shown as "code not found" without crashing

#### Scenario: Scanner port and keyboard
- **WHEN** a code arrives through `ScannerPort` and another is typed in the field with Enter
- **THEN** both SHALL produce lines through the same path

### Requirement: Search
`F2` or `/` with an empty scan field SHALL open the search overlay, which SHALL call `CatalogueCache.search`, list at most 20 results, move with the arrows, add with Enter (a fixed presentation with quantity 1, a variable one through the weight flow), close with Escape and return focus to the scan field.

#### Scenario: Search and add
- **WHEN** the cashier presses `F2`, types `mantequ`, presses ArrowDown once and Enter
- **THEN** the second result SHALL be added as a line and the overlay SHALL close with focus in the scan field

#### Scenario: Slash inside a code
- **WHEN** the scan field has text and `/` is typed
- **THEN** the character SHALL be inserted and the overlay SHALL not open

#### Scenario: No results
- **WHEN** the query matches nothing
- **THEN** the overlay SHALL show `checkout.search.none` and Enter SHALL do nothing

### Requirement: Weighted items
For a variable presentation without an embedded quantity the service SHALL call `ScalePort.readWeight({timeoutMs: 2000})`, retry an unstable reading every 200 ms until stable or 2,000 ms, and on `SCALE_TIMEOUT` or `DEVICE_OFFLINE` open the quantity editor in typed-weight mode.

#### Scenario: Stable weight
- **WHEN** the fake scale returns `1.500` stable for the weighted presentation
- **THEN** the line SHALL have `enteredQuantity` `"1.500"`, `baseQuantity` `"1.500000"` and gross `3735` with the fixture price

#### Scenario: Unstable then stable
- **WHEN** the scale answers unstable twice and then stable
- **THEN** the line SHALL use the stable reading and the scale SHALL have been read 3 times

#### Scenario: Scale offline
- **WHEN** the scale fails with `DEVICE_OFFLINE`
- **THEN** the editor SHALL open with the message `checkout.scale.typeWeight`, and a typed `1.502` SHALL be refused with the `NOT_MULTIPLE_OF_INCREMENT` text while `1.505` SHALL be accepted

### Requirement: Quantity edit and void line
`F3` on the selected line SHALL open the quantity editor (whole numbers for fixed presentations, decimals up to the unit scale for variable ones) and apply it through P01; `F8` or `Delete` with an empty scan field SHALL ask for confirmation and then void the line through P01, using `evaluatePermission` and the `ApprovalRequester` when the permission or the amount limit requires approval.

#### Scenario: Edit to 4
- **WHEN** the butter line is edited to `4`
- **THEN** its gross SHALL be `7960` (4 x 1,990) and the totals panel SHALL update

#### Scenario: Fraction on a fixed presentation
- **WHEN** `2.5` is typed
- **THEN** the editor SHALL show the `FIXED_QUANTITY_NOT_WHOLE` text and keep the line unchanged

#### Scenario: Void with confirm
- **WHEN** `F8` is pressed and then Enter
- **THEN** the line SHALL be voided (kept in the sale with status `VOIDED`, hidden from the grid body and counted in the "voided" note) and the totals SHALL exclude it

#### Scenario: Void cancelled
- **WHEN** `F8` is pressed and then Escape
- **THEN** nothing SHALL change

#### Scenario: Void above the limit
- **WHEN** the line gross is above the operator's `maxLineVoidAmount` and the approval requester returns null
- **THEN** the line SHALL not be voided and the text `checkout.error.approvalRequired` SHALL show; with an approval returned it SHALL be voided and the approval SHALL be recorded in the sale

### Requirement: Draft recovery
At page start the service SHALL cancel drafts with no active line and open the recovery dialog for drafts with lines; Enter resumes the newest, Delete asks for confirmation and cancels the chosen one.

#### Scenario: Reload with a draft
- **WHEN** a draft with 2 lines exists and the page starts
- **THEN** the dialog SHALL list it with its time and total, and Enter SHALL load the 2 lines into the cart with the same sale id

#### Scenario: A sale already in payment
- **WHEN** the newest draft is in state `TENDERING` or `AWAITING_DOCUMENT`
- **THEN** Enter on the recovery dialog SHALL navigate to `checkout/pay` with that sale id and not load it into the cart

#### Scenario: Empty drafts
- **WHEN** 3 drafts with no lines exist
- **THEN** they SHALL be cancelled silently and no dialog SHALL open

#### Scenario: Discard
- **WHEN** Delete and then Enter on the confirmation are pressed
- **THEN** the draft SHALL be `CANCELLED` and its sequence SHALL stay used

### Requirement: Go to pay
`F9` SHALL, when the cart has an active line and the gross is above 0, move the sale to `TENDERING` through P01, save it and navigate to `checkout/pay` with the sale id, once even if pressed twice.

#### Scenario: Pay
- **WHEN** `F9` is pressed with 2 lines
- **THEN** the stored body state SHALL be `TENDERING` and the router SHALL be at `checkout/pay` with the sale id

#### Scenario: Double press
- **WHEN** `F9` is pressed twice in the same tick
- **THEN** one transition and one navigation SHALL occur

#### Scenario: Empty cart
- **WHEN** `F9` is pressed with no line
- **THEN** nothing SHALL happen and the command button SHALL be disabled
