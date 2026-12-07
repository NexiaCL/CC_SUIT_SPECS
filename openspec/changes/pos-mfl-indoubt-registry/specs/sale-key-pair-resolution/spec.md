# Capability: sale-key-pair-resolution

`services/outbox/src/pairs/`, `services/outbox/src/dispatch/release-guards.ts` (one guard appended). Operations `listSaleKeyPairs`, `getSaleKeyPair`, `resolveSaleKeyPair`. Detail in `design.md` D4. The legal form of AN-1 and AN-2 is UNCONFIRMED (OQ-5, OQ-17): they are data of the Chile profile, chosen by the fiscal administrator.

## ADDED Requirements

### Requirement: A pair holds both documents
When two entries or documents share a signing key with different numbers or instances, both documents SHALL be kept `held` (never dispatched) until the pair is resolved. A document already submitted SHALL NOT be moved back.

#### Scenario: Hold at detection
- **WHEN** document A is `held`, B is relayed with the same key, and the hold window of A has elapsed
- **THEN** both SHALL stay `held`, the dispatcher SHALL make no call for either, and `openPairs` SHALL be 1

#### Scenario: Queued document pulled back
- **WHEN** A is `queued` and not yet picked when the pair is detected
- **THEN** A SHALL become `held`

#### Scenario: Submitted document
- **WHEN** A is `accepted` and B arrives with the same key
- **THEN** A SHALL stay `accepted`, B SHALL be `held`, and the pair SHALL be `open` with A's `submitted` true

#### Scenario: Registry first, documents later
- **WHEN** the pair is detected at publish and only A's document is stored
- **THEN** the pair SHALL not be listed, `lookupRegistryKey` SHALL answer `pairOpen` true, A SHALL stay `held`, and when B is relayed the pair SHALL become `open` and listed

#### Scenario: Release guard order
- **WHEN** the release guards run for a document with an open pair and an elapsed hold
- **THEN** the pair guard SHALL fail it and the hold guard SHALL pass

### Requirement: Options come from the profile and unknown delivery is not assumed
`SaleKeyPair.options` SHALL be the union of `CorrectionPolicy.options` evaluated for both values of `deliveredToCustomer` when it is unknown, and `proposedOptionId` SHALL be AN-1 when the extra candidate is `held`, `queued` or `retrying`, else AN-2.

#### Scenario: Both unsubmitted
- **WHEN** both documents are `held`
- **THEN** options SHALL contain AN-1 and AN-2 and the proposal SHALL be AN-1

#### Scenario: One submitted
- **WHEN** one document is `sent` and the other `held`
- **THEN** the proposal SHALL be AN-1 only for the `held` one as extra, and keeping the `held` document SHALL propose AN-2

#### Scenario: In doubt
- **WHEN** a document is `in_doubt`
- **THEN** no option SHALL withdraw it (FP-P12 of the plug-in)

### Requirement: AN-1 withdraws an unsubmitted extra document
`resolveSaleKeyPair` with AN-1 SHALL require the extra document to be `held`, `queued` or `retrying`, SHALL mark it `annulled` before any envelope, SHALL queue a `NumberSkipped` event for `applyLedgerEvents` (S-1 amendment A-17) with `data.reason` `duplicate_sale_key` and `data.linkedSigningKeys` the two signing keys, SHALL release the kept document, SHALL write an audit event naming both documents and SHALL set the pair `resolved`.

#### Scenario: Withdraw
- **WHEN** an administrator resolves with AN-1, keeps A, with a 20-character note
- **THEN** B SHALL be `annulled`, A SHALL be released and dispatched at the next tick, the fake bridge SHALL see no call for B, the event queue SHALL hold one `NumberSkipped` for B's number and the pair SHALL be `resolved`

#### Scenario: Submitted extra
- **WHEN** AN-1 is chosen and the extra document is `accepted`
- **THEN** the answer SHALL be 409 `DOCUMENT_ALREADY_SUBMITTED` with `details.documentId` and `proposedOptionId` `AN-2`, and nothing SHALL change

#### Scenario: Not offered
- **WHEN** an `optionId` that is not in `options` is sent
- **THEN** the answer SHALL be 422 `OPTION_NOT_OFFERED`

#### Scenario: Repeat
- **WHEN** the same request is sent twice with one `Idempotency-Key`, and then once without it
- **THEN** the first repeat SHALL replay the answer and the other SHALL be 409 `PAIR_ALREADY_RESOLVED`

### Requirement: AN-2 leaves a credit-note follow-up and can be closed
AN-2 SHALL set `follow_up_pending`, release the kept document, leave the extra document as it is and write an audit event. A second `resolveSaleKeyPair` with the same option, the same kept document and a note SHALL move the pair to `resolved`. Any other second call SHALL be 409 `PAIR_ALREADY_RESOLVED`.

#### Scenario: Follow up and close
- **WHEN** AN-2 is chosen and later closed with a note naming the credit note
- **THEN** the states SHALL be `follow_up_pending` then `resolved`

#### Scenario: Wrong close
- **WHEN** the closing call uses another option or another kept document
- **THEN** the answer SHALL be 409 `PAIR_ALREADY_RESOLVED`

### Requirement: Permissions, scope and isolation
Resolution SHALL need `fiscal.indoubt.resolve`; listing and reading SHALL need `fiscal.outbox.read`. Pairs of another tenant SHALL be invisible. All three tables SHALL pass the isolation harness.

#### Scenario: Permissions
- **WHEN** an `auditor` token resolves a pair and lists pairs
- **THEN** the first SHALL be 403 `FORBIDDEN` and the second 200

#### Scenario: Other tenant
- **WHEN** a token of another tenant reads a pair id
- **THEN** the answer SHALL be 404

#### Scenario: Harness
- **WHEN** the isolation suite runs on `mfl_outbox` with the registry tables registered
- **THEN** every probe SHALL pass
