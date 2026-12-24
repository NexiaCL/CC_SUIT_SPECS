## ADDED Requirements

### Requirement: The barcodes of a presentation are listed in the product detail
The console SHALL show, in a dialog opened from each presentation row of the product detail, its barcodes from `GET /v1/presentations/{id}/barcodes`, with symbology, code, check digit validity, store scope, primary flag, status and, for a retired one, its reason. The list SHALL show active barcodes by default and offer retired and all.

#### Scenario: Active barcodes by default
- **WHEN** the user opens a product with a presentation that has two active barcodes and one retired
- **THEN** the panel of that presentation lists the two active ones and the filter offers Active, Retired and All

#### Scenario: A presentation without barcodes
- **WHEN** a presentation has no barcode
- **THEN** the panel says so and, for a user who can write, offers to register one

#### Scenario: A reader cannot write
- **WHEN** the user has no write role
- **THEN** the panel lists the barcodes and shows no register or retire control, and a note says that changes need a catalogue manager

### Requirement: A barcode is registered with the data the API needs
The console SHALL register a barcode with `POST /v1/barcodes` from the symbology, the raw code, an optional store scope, the primary flag and a reason, and SHALL send the code as a string. A `201` and a `200` (the same code already active on the presentation) SHALL both show the barcode, and the warnings of the answer SHALL be shown next to it.

#### Scenario: Successful registration with a warning
- **WHEN** the user registers an EAN_13 code whose check digit is wrong and the policy is WARN
- **THEN** the barcode appears in the list and the warning is shown with a text of the console, not the raw code of the API

#### Scenario: The code is active on another presentation
- **WHEN** the API answers 409
- **THEN** the form stays open, the field of the code shows that the code is in use, and nothing is added

#### Scenario: Reassigning a retired code
- **WHEN** the API requires a reason for a retired code that goes to another presentation
- **THEN** the form asks for the reason, and a 403 for the missing `barcode.reassign` shows that only the tenant owner can do it

#### Scenario: A rule violation
- **WHEN** the API answers 422 for an invalid code
- **THEN** the message of the rule is shown on the field of the code in the language of the console

### Requirement: A barcode is retired with a reason
The console SHALL retire an active barcode with `POST /v1/barcodes/{id}/retire` after a confirmation that asks for a reason, and the row SHALL stay in the list as retired.

#### Scenario: Retire an active barcode
- **WHEN** the user confirms the retirement with a reason
- **THEN** the barcode is shown as retired with its reason and is no longer in the Active filter

#### Scenario: Retire without a reason
- **WHEN** the user confirms with an empty reason
- **THEN** the dialog asks for it and sends nothing
