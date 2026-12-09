# Capability: sync-wire-contract

`contracts/sync-v1/` (JSON Schemas, routes, examples, vectors, manifest) and `packages/sync-core/src/contract/` (constants and types). Rules from `docs/pos-platform/02-technical-architecture.md` sections 6.3 and 6.5, and `design.md` D1 to D5, D10, D11 of this change.

Fixtures used by every scenario of this change (the tests define them once in `packages/sync-core/conformance/fixtures.ts`): tenants `TEN_A` `a0000000-0000-4000-8000-000000000001` and `TEN_B` `b0000000-0000-4000-8000-000000000001`; stores `STORE_1` `50000000-0000-4000-8000-000000000001` and `STORE_2` `50000000-0000-4000-8000-000000000002`; terminals `T1` `10000000-0000-4000-8000-000000000001` and `T2` `10000000-0000-4000-8000-000000000002`; branch server `BR1` `b5000000-0000-4000-8000-000000000001`; `Un` is `00000000-0000-4000-8000-` followed by `n` as 12 decimal digits (`U1` ends in `000000000001`, `U42` in `000000000042`). The default body is `{"total":"1000.00"}`. Times are `2026-12-04T10:00:00.000Z` unless stated. Callers: `asTerminal(T1, STORE_1, TEN_A)` and `asBranch(BR1, STORE_1, TEN_A)`.
A scenario title that starts with a bracketed block name, for example `[matrix]`, is a conformance scenario: it runs through `runSyncConformance` against every receiver, and its test id is `<block>.<kebab-case of the rest of the title>`. A scenario without a bracket is a contract test (schemas, constants, scripts).

## ADDED Requirements

### Requirement: Versioned routes and headers
The contract SHALL define `apiVersion` `"1"` and the 9 operations of `design.md` D2 in `contracts/sync-v1/routes.json` (operation id, method, path pattern, receivers). Every request SHALL carry the header `X-Sync-Api-Version` and the same value in the body member `apiVersion`; every response SHALL carry `X-Sync-Max-Api-Version`. A request with an unsupported major SHALL be answered 426 `UNSUPPORTED_API_VERSION` with `supportedMajorVersions` and SHALL change no state.

#### Scenario: Route list
- **WHEN** the contract test reads `routes.json`
- **THEN** it SHALL hold exactly 9 operations with the ids `uploadBatch`, `queryUploadStatus`, `getHighWaterMark`, `confirmGaps`, `publishSuspendedSale`, `listSuspendedSales`, `claimSuspendedSale`, `releaseClaim`, `completeClaim`, every path SHALL start with `/sync/v1/`, and no two operations SHALL share a method and path pattern

#### Scenario: [skew] Unsupported major is refused
- **WHEN** a receiver gets `uploadBatch` with `X-Sync-Api-Version` `2` and a valid batch of 3 items
- **THEN** it SHALL answer 426 with `code` `UNSUPPORTED_API_VERSION` and `supportedMajorVersions` `[1]`, the response header `X-Sync-Max-Api-Version` SHALL be `1`, and a later `queryUploadStatus` for the 3 keys SHALL answer `UNKNOWN` for each

#### Scenario: [skew] Header and body disagree
- **WHEN** a request has the header `1` and the body `apiVersion` `"2"`
- **THEN** the answer SHALL be 400 `INVALID_REQUEST` and nothing SHALL be stored

#### Scenario: [skew] Max version header on success
- **WHEN** a receiver answers any request with status 200
- **THEN** the response SHALL carry `X-Sync-Max-Api-Version` `1`

#### Scenario: [skew] Claim routes at the cloud
- **WHEN** a receiver with role `CLOUD` gets `listSuspendedSales`
- **THEN** it SHALL answer 404 `NOT_SUPPORTED`

### Requirement: Closed schemas with a manifest
`contracts/sync-v1/schemas/` SHALL hold 14 JSON Schema (draft-07) files, each closed (`additionalProperties: false` on every object): the 13 wire schemas `upload-request`, `upload-response`, `status-request`, `status-response`, `high-water-mark-response`, `gap-confirmation-request`, `gap-confirmation-response`, `error`, `suspended-sale-publish`, `suspended-sale-list`, `claim-request`, `claim-response`, `alert`, and `duplicate-layers` (the schema of the registry of `specs/sync-duplicate-protection-layers`). `contracts/sync-v1/examples/` SHALL hold at least one valid example per schema (`<schema>.valid-<n>.json`) and the 13 invalid examples named below (the 14 schemas and the 13 invalid examples are unchanged by A-12: the body `kind` rule is a validator rule, not a schema keyword). `MANIFEST.json` SHALL list the SHA-256 of every file of `contracts/sync-v1` except itself. `scripts/check-sync-contract.mjs` SHALL compile every schema with Ajv (`strict: true`), validate every example against the outcome in its file name, and verify the manifest.

#### Scenario: Valid examples pass
- **WHEN** the check validates every `*.valid-*.json` example against its schema
- **THEN** all SHALL pass and every one of the 14 schemas SHALL have at least one

#### Scenario: Invalid examples fail for the named reason
- **WHEN** the check validates the 13 invalid examples
- **THEN** each SHALL fail with the keyword named in its file: `upload-request.invalid-unknown-member` (`additionalProperties`), `invalid-items-empty` (`minItems`), `invalid-items-101` (`maxItems`), `invalid-kind` (`enum`), `invalid-sequence-zero` (`minimum`), `invalid-sequence-fraction` (`type`), `invalid-uppercase-uuid` (`pattern`), `invalid-hash-length` (`pattern`), `invalid-created-at-no-millis` (`pattern`), `invalid-body-array` (`type`), `upload-response.invalid-rejected-without-code` (`required` through `if`), `invalid-accepted-with-code` (`additionalProperties` or `not`), `invalid-gap-ranges-21` (`maxItems`)

#### Scenario: Manifest drift
- **WHEN** a test changes one byte of `schemas/error.schema.json` in a temporary copy
- **THEN** `check-sync-contract` SHALL exit 1 and name the file

#### Scenario: Routes agree with schemas
- **WHEN** the check compares `routes.json` with the schemas
- **THEN** every operation SHALL name a request schema (or none for `GET`) and a response schema that exist, and the error codes of `error.schema.json` SHALL equal the 10 codes of `src/contract/errors.ts`

### Requirement: Key, kinds and key string
`src/contract` SHALL export `SYNC_KINDS` (exactly `SALE`, `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT`), `KeyParts`, `keyString(kind, parts)` and `parseKeyString(text)`. A key string SHALL be `kind:terminalId:sequence:uuid` with the terminal id and UUID in lowercase UUID v4 form and the sequence an integer from 1 to 9007199254740991 without leading zeros. `parseKeyString` SHALL reject anything else with `INVALID_KEY`. The key string SHALL be accepted as `idempotencyKey` of the E4 `UploadQueueRepository.enqueue`.

#### Scenario: Key string vector
- **WHEN** `keyString('SALE', {terminalId: T1, sequence: 42, uuid: U42})` runs
- **THEN** it SHALL return `SALE:10000000-0000-4000-8000-000000000001:42:00000000-0000-4000-8000-000000000042`, 81 characters long, and `parseKeyString` of that text SHALL return the same kind and parts

#### Scenario: Longest key string
- **WHEN** `keyString('SIGNING_JOURNAL', {terminalId: T1, sequence: 9007199254740991, uuid: U1})` runs
- **THEN** the text SHALL be 106 characters long

#### Scenario: Malformed keys
- **WHEN** `parseKeyString` receives `SALE:<T1>:0:<U1>`, `SALE:<T1>:007:<U1>`, `SALE:<T1>:9007199254740992:<U1>`, `SALE:<T1 upper-cased>:1:<U1>`, `SALES:<T1>:1:<U1>` and `SALE:<T1>:1`
- **THEN** each SHALL throw `INVALID_KEY`

#### Scenario: Kind list
- **WHEN** the test reads `SYNC_KINDS`
- **THEN** it SHALL hold exactly the 4 names above

#### Scenario: Compatible with the queue port
- **WHEN** the type test builds an `UploadEntry` of `@cc-suit/store-ports` whose `idempotencyKey` is the output of `keyString` and whose `kind` is a member of `SYNC_KINDS`
- **THEN** the file SHALL compile under `tsc --noEmit`, and `enqueue` of the in-memory store SHALL accept it

### Requirement: Batch upload with one answer per item
`uploadBatch` SHALL accept `UploadRequest` of 1 to 100 items whose request body is at most 1,048,576 bytes, and SHALL answer 200 with an `UploadResponse` whose `answers` has the same length and order as `items`, every answer with `kind`, `key`, `status`, `ackLevel`, with `code` present only for `REJECTED` and `gap` present only for `ACCEPTED_WITH_GAP`. A batch SHALL be processed in item order. The batch id SHALL be a correlation id and SHALL NOT be used to deduplicate.

#### Scenario: [wire] One answer per item, in order
- **WHEN** `asTerminal(T1)` uploads 3 `SALE` items with sequences 1, 2, 3 and UUIDs `U1`, `U2`, `U3`, and a fourth item with sequence 4 and UUID `U4` whose `bodySha256` is wrong
- **THEN** the status SHALL be 200 and `answers` SHALL hold 4 entries with the keys of the items in the same order, the first three `ACCEPTED` and the fourth `REJECTED` with `BODY_HASH_MISMATCH` (a receiver that leaves out the answer of a rejected item fails here: mutant `DROPS_REJECTED_ANSWERS`)

#### Scenario: [wire] Rejections do not fail the request
- **WHEN** a batch of 2 items carries two bodies whose `bodySha256` is wrong
- **THEN** the status SHALL be 200 and both answers SHALL be `REJECTED` with `BODY_HASH_MISMATCH` and `ackLevel` `NOT_ACKNOWLEDGED`

#### Scenario: [wire] One hundred items
- **WHEN** a batch of 100 `SALE` items with sequences 1 to 100 is uploaded
- **THEN** it SHALL answer 100 `ACCEPTED` and the mark of `T1` SHALL be 100

#### Scenario: [wire] One hundred and one items
- **WHEN** a batch of 101 items is uploaded
- **THEN** the answer SHALL be 400 `INVALID_REQUEST` and nothing SHALL be stored

#### Scenario: [wire] Request over the byte limit
- **WHEN** a request body is 1,048,577 bytes
- **THEN** the answer SHALL be 413 `BATCH_TOO_LARGE` and nothing SHALL be stored, and a request of exactly 1,048,576 bytes with valid items SHALL be processed

#### Scenario: [wire] Item body at the limit
- **WHEN** a batch holds an item whose canonical JSON body is 262,144 bytes, an item of 262,145 bytes, and a normal item
- **THEN** the answers SHALL be `ACCEPTED`, `REJECTED` with `ITEM_TOO_LARGE`, `ACCEPTED`, in that order

#### Scenario: [wire] Same key twice in one batch
- **WHEN** one batch holds the same `SALE` item (`T1`, sequence 1, `U1`) twice
- **THEN** the answers SHALL be `ACCEPTED` then `ALREADY_KNOWN` and one sale SHALL be stored

#### Scenario: [wire] New batch id, same keys
- **WHEN** the batch of the first scenario is uploaded again with another `batchId`
- **THEN** the 3 answers SHALL be `ALREADY_KNOWN` and the response SHALL carry the new `batchId`

#### Scenario: [wire] Wrong store in the request
- **WHEN** `asTerminal(T1, STORE_1)` uploads a batch whose `storeId` is `STORE_2`
- **THEN** the answer SHALL be 403 `STORE_MISMATCH` and nothing SHALL be stored

#### Scenario: [wire] A terminal uploads for another terminal
- **WHEN** `asTerminal(T1)` uploads an item whose key terminal id is `T2`, together with a valid item of `T1`
- **THEN** the answers SHALL be `REJECTED` with `TERMINAL_NOT_IN_SCOPE` and `ACCEPTED`

#### Scenario: [wire] A branch server uploads for its terminals
- **WHEN** `asBranch(BR1, STORE_1)` uploads one item of `T1` and one of `T2` (both bound to `STORE_1`)
- **THEN** both answers SHALL be `ACCEPTED`

#### Scenario: [wire] Body validator hook
- **WHEN** the server is built with a body validator that refuses bodies without the member `total`, and an item with body `{}` and an item with the default body are uploaded
- **THEN** the answers SHALL be `REJECTED` with `VALIDATION_FAILED` and `ACCEPTED`

### Requirement: SALE body root member kind (SALE or RETURN)
The upload kinds SHALL stay `SALE`, `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT`. The `body` of an item of kind `SALE` SHALL have the root member `kind` with the value `SALE` or `RETURN` (a return is a sale-aggregate document and takes the next terminal sequence; the key string `SALE:terminalId:sequence:uuid` and the gap rules are the same for both). `src/contract` SHALL export `SALE_BODY_KINDS` (exactly `SALE`, `RETURN`). The ingest body validator SHALL reject any other value, a missing member or a member that is not a string with the reject code `BODY_KIND_INVALID` in the existing rejected-with-code answer (no wire change); the check applies to items of kind `SALE` only. The default validator of the in-memory server accepts every body, so the default body `{"total":"1000.00"}` of the other scenarios is unchanged; the conformance fixtures export `saleKindValidator`, which applies this rule, and the scenarios below build the server with it. Revenue and the K5 events branch on `kind` (P01, P11, P12, P13, P20); the contract itself only validates it.

#### Scenario: [wire] Sale and return kinds accepted
- **WHEN** the server is built with `saleKindValidator` and `asTerminal(T1)` uploads a `SALE` item with body `{"kind":"SALE","total":"1000.00"}` (sequence 1) and a `SALE` item with body `{"kind":"RETURN","total":"300.00"}` (sequence 2)
- **THEN** both answers SHALL be `ACCEPTED` (no gap: the return took the next sequence) and the mark of `T1` SHALL be 2

#### Scenario: [wire] Other kind value rejected
- **WHEN** the server is built with `saleKindValidator` and a `SALE` item has body `{"kind":"REFUND"}`
- **THEN** the answer SHALL be `REJECTED` with `code` `BODY_KIND_INVALID`, `ackLevel` `NOT_ACKNOWLEDGED`, nothing SHALL be stored and no alert SHALL exist

#### Scenario: [wire] Missing, lower-case or non-string kind rejected
- **WHEN** the server is built with `saleKindValidator` and three `SALE` items carry the bodies `{"total":"1.00"}`, `{"kind":"sale"}` and `{"kind":1}`
- **THEN** the three answers SHALL be `REJECTED` with `BODY_KIND_INVALID`

#### Scenario: [wire] The kind rule applies to SALE items only
- **WHEN** the server is built with `saleKindValidator` and a `TILL_EVENT` item has body `{"kind":"OPENED"}`
- **THEN** the answer SHALL be `ACCEPTED`

#### Scenario: [wire] A return uses the same gap rules
- **WHEN** the server is built with `saleKindValidator`, `SALE` sequence 1 is accepted and a `RETURN` item with sequence 3 is uploaded
- **THEN** the answer SHALL be `ACCEPTED_WITH_GAP` with `missingCount` 1 and the range 2 to 2

#### Scenario: [wire] Return replay and changed kind
- **WHEN** the same `RETURN` item is uploaded twice, and then an item with the same key whose body has `kind` `SALE` is uploaded
- **THEN** the answers SHALL be `ACCEPTED`, `ALREADY_KNOWN`, and `REJECTED` with `KEY_REUSED_DIFFERENT_PAYLOAD` (row 2 comes before the validator)

#### Scenario: Body kind constant
- **WHEN** the test reads `SALE_BODY_KINDS`
- **THEN** it SHALL hold exactly `SALE` and `RETURN`

### Requirement: Answer shape is checked, not trusted
The `upload-response` schema SHALL require `code` exactly when `status` is `REJECTED`, `gap` exactly when `status` is `ACCEPTED_WITH_GAP`, and SHALL limit `gap.ranges` to 20 members and `message` to 200 characters. A reject `code` SHALL be one of the 9 codes `UUID_MISMATCH`, `UUID_REUSED_DIFFERENT_KEY`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `BODY_HASH_MISMATCH`, `VALIDATION_FAILED`, `BODY_KIND_INVALID`, `TERMINAL_NOT_IN_SCOPE`, `TERMINAL_STORE_MISMATCH`, `ITEM_TOO_LARGE` (`BODY_KIND_INVALID`, amendment A-12, is a rejection code of the existing rejected-with-code answer; it changes no wire shape).

#### Scenario: Every answer of the suite validates
- **WHEN** the conformance harness is built with an option that validates every response with the `upload-response` schema
- **THEN** every response produced by the suite scenarios SHALL validate

#### Scenario: Reject code list
- **WHEN** the test reads `REJECT_CODES` of `src/contract` and the enum of the schema
- **THEN** both SHALL hold exactly the 9 codes above, unique and in `UPPER_SNAKE_CASE`, and `upload-response.valid-rejected-body-kind.json` (an answer `REJECTED` with `code` `BODY_KIND_INVALID` and `ackLevel` `NOT_ACKNOWLEDGED`) SHALL validate

### Requirement: Whole-request errors and retry classes
Whole-request failures SHALL use `ErrorBody` with one of 10 codes (`INVALID_REQUEST`, `UNAUTHENTICATED`, `FORBIDDEN`, `STORE_MISMATCH`, `NOT_FOUND`, `BATCH_TOO_LARGE`, `UNSUPPORTED_API_VERSION`, `THROTTLED`, `UNAVAILABLE`, `NOT_SUPPORTED`) and SHALL NOT echo request values. `src/contract` SHALL export `classifyHttpOutcome(status)` returning `TRANSIENT`, `REFRESH`, `HOLD`, `DEFECT` or `PROCESSED`.

#### Scenario: Classification table
- **WHEN** `classifyHttpOutcome` runs for the statuses 200, 400, 401, 403, 404, 413, 426, 429, 500, 502, 503, 504 and for a network failure (`0`)
- **THEN** the results SHALL be `PROCESSED`, `DEFECT`, `REFRESH`, `DEFECT`, `DEFECT`, `DEFECT`, `HOLD`, `TRANSIENT`, `TRANSIENT`, `TRANSIENT`, `TRANSIENT`, `TRANSIENT`, `TRANSIENT`

#### Scenario: [wire] Errors do not echo input
- **WHEN** a request is invalid and contains the text `secret-probe-77` as a member value
- **THEN** the 400 body SHALL NOT contain `secret-probe-77`

#### Scenario: [wire] Unavailable leaves nothing behind
- **WHEN** the hook `failNextCommit()` is set and a batch of 3 items is uploaded
- **THEN** the answer SHALL be 503 `UNAVAILABLE` and a following status query SHALL return `UNKNOWN` for the 3 keys

### Requirement: Retry constants
`src/contract` SHALL export `RETRY_POLICY` with `baseMs` 1000, `factor` 2, `capMs` 300000, `jitter` `FULL`, `resetOn` `PROCESSED`, and `retryCeilingMs(attempt)` returning `min(capMs, baseMs * factor^(attempt-1))` for integer `attempt >= 1`. It SHALL also export `fullJitterDelayMs(attempt, random)` (S-1 amendment A-25) returning `floor(random() * (retryCeilingMs(attempt) + 1))` for a `random` function returning a number in [0, 1); P04, P14 and P18 import it and keep no copy.

#### Scenario: Ceilings
- **WHEN** `retryCeilingMs` runs for attempts 1 to 12
- **THEN** the results SHALL be 1000, 2000, 4000, 8000, 16000, 32000, 64000, 128000, 256000, 300000, 300000, 300000

#### Scenario: Invalid attempt
- **WHEN** `retryCeilingMs(0)` and `retryCeilingMs(1.5)` run
- **THEN** both SHALL throw `INVALID_ARGUMENT`

#### Scenario: Full jitter with a fixed random source
- **WHEN** `fullJitterDelayMs` runs for attempt 3 with `random` returning 0, 0.5 and 0.999999
- **THEN** the results SHALL be 0, 2000 and 4000, and for attempt 12 with `random` 0.999999 the result SHALL be 300000 (never above the cap)

### Requirement: Relay keeps keys and bodies unchanged
A relaying receiver SHALL forward `kind`, `key`, `createdAt`, `bodySha256` and `body` of every item unchanged and SHALL set only `batchId`. It SHALL NOT create or alter a key.

#### Scenario: [wire] Relay is byte-faithful
- **WHEN** the in-memory branch server accepts 5 items and `drainRelay(cloud)` forwards them
- **THEN** the cloud SHALL receive 5 items whose canonical JSON (without `batchId`) equals the 5 original items, and the `batchId` SHALL differ from the terminal's

#### Scenario: [wire] Relay uses the same contract
- **WHEN** the relayed request is validated against the `upload-request` schema
- **THEN** it SHALL validate, and the header `X-Sync-Api-Version` SHALL be `1`

### Requirement: Propagation budget function with one owner
`packages/sync-core/src/contract/propagation-budget.ts` SHALL export `propagationBudget(input)`, the constant `PROPAGATION_TARGET_SECONDS` (20) and `maxTerminalPollSeconds(input)`, and `contracts/sync-v1/propagation-budget.vectors.json` SHALL hold the vector table. Both are owned by lane 0A (amendment A-13). P17 (`pos-branch-server-hint-heartbeat`) and P18 (`pos-terminal-hint-heartbeat-client`) import them through `@cc-suit/sync-core`, each runs the same vector file in its own tests, and neither re-implements the function. The input SHALL be `{targetSeconds, branchPollSeconds, branchPullApplySeconds, terminalPollSeconds, terminalPullApplySeconds, marginSeconds}` (integers of seconds, 0 or more; for a store without a server the two branch terms are 0). The result SHALL be `{ok: true, totalSeconds, slackSeconds}` when the sum of the five terms (all but `targetSeconds`) is at most `targetSeconds`, and `{ok: false, totalSeconds, shortfallSeconds}` otherwise. A term that is negative, fractional, not a number or missing SHALL throw `RangeError` whose message names the term. `maxTerminalPollSeconds(input)` (the input without `terminalPollSeconds`) SHALL return the largest integer terminal poll that keeps the total within the target, or 0 when none does. The module SHALL import nothing (browser-safe, like the rest of `src/contract`).

#### Scenario: The five shared vectors
- **WHEN** `propagationBudget` runs with `targetSeconds` 20 on the rows (branchPoll, branchPullApply, terminalPoll, terminalPullApply, margin) (5, 2, 5, 2, 3), (5, 6, 5, 6, 3), (7, 1, 8, 1, 3), (7, 1, 9, 1, 3) and the store without a server (0, 0, 5, 2, 3)
- **THEN** the results SHALL be total 17 ok slack 3; total 25 not ok shortfall 5; total 20 ok slack 0; total 21 not ok shortfall 1; total 10 ok slack 10

#### Scenario: Maximum terminal poll vectors
- **WHEN** `maxTerminalPollSeconds` runs with `targetSeconds` 20 for the LAN defaults (branchPoll 5, branchPullApply 2, terminalPullApply 2, margin 3), the direct defaults (0, 0, 2, 3) and the doc shares (5, 6, 6, 3)
- **THEN** it SHALL return 8, 15 and 0

#### Scenario: Invalid terms
- **WHEN** a term is -1, 1.5, the string `"5"` or missing, in turn, for each of the five terms
- **THEN** `propagationBudget` SHALL throw `RangeError` naming that term, and `maxTerminalPollSeconds` SHALL do the same for its four terms

#### Scenario: Vector file is the only table
- **WHEN** the test reads `contracts/sync-v1/propagation-budget.vectors.json`
- **THEN** it SHALL hold the sections `propagationBudget` (5 rows), `maxTerminalPollSeconds` (3 rows) and `invalid` (the invalid inputs above), every row with `name`, `input` and `expected`, and `src/contract` SHALL reproduce every row

#### Scenario: Manifest covers the vector file
- **WHEN** a test changes one byte of `propagation-budget.vectors.json` in a temporary copy
- **THEN** `check-sync-contract` SHALL exit 1 and name the file

### Requirement: Browser-safe runtime constants
`packages/sync-core/src/contract` SHALL import nothing outside itself (no `node:*`, no `ajv`, no store port at runtime), SHALL compile with `lib: ["ES2022"]` and `types: []` through `tsconfig.browser.json`, and SHALL be re-exported by `packages/sync-core/src/index.ts`. Its `AckLevel` type SHALL equal `UploadEntry['ackLevel']` of `@cc-suit/store-ports` (a type-level test).

#### Scenario: Browser profile compiles
- **WHEN** `tsc -p packages/sync-core/tsconfig.browser.json --noEmit` runs
- **THEN** it SHALL exit 0 with 0 diagnostics

#### Scenario: Forbidden import
- **WHEN** a lint fixture in `packages/sync-core/src/contract` imports `node:crypto`
- **THEN** `npm run lint` SHALL fail with the restricted-import rule

#### Scenario: Ack level type equals the queue type
- **WHEN** the type test assigns `AckLevel` to `UploadEntry['ackLevel']` and back
- **THEN** both directions SHALL compile

#### Scenario: Barrel exports the contract
- **WHEN** a test imports `keyString`, `SYNC_KINDS`, `SALE_BODY_KINDS`, `REJECT_CODES`, `ackLevelToWire`, `RETRY_POLICY`, `propagationBudget`, `maxTerminalPollSeconds`, `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core`
- **THEN** the import SHALL compile and every name SHALL be defined
