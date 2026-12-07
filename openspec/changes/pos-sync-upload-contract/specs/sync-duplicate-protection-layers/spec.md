# Capability: sync-duplicate-protection-layers

The eight layers of duplicate-sale prevention of `docs/pos-platform/02-technical-architecture.md` section 6.10 as a machine-checked registry, `contracts/sync-v1/duplicate-layers.json`, so that the exactly-once claim of risk R-3 can be traced layer by layer to a test. L4 and L5 are proved by this change. The other layers are owned by other changes, and this change records which test each owner must provide. The idempotency key is the tuple terminal id, monotonic sequence and UUID of section 6.3 (`design.md` D4).

| Layer | Mechanism (6.10) | Stops | Owner change | Proof in this change |
|---|---|---|---|---|
| L1 | Confirm action disables itself and the state is written before any call | Double press and double tap | P07 `pos-terminal-checkout-ui` | none (pending) |
| L2 | Sale sequence and record in one local transaction; completed sale cannot complete again | Local double completion after a restart | E4 (port rule, proved by its conformance), P01 (state machine) | E4 test ids `sale.completing-twice`, `sale.crash-between-sequence-and-sale`, `transactions.sequence-not-consumed-by-a-rolled-back-transaction` (read from `CONFORMANCE_TEST_IDS` of `@cc-suit/store-ports`) |
| L3 | Signing request key derived from the sale key | A resent request creating a second number on one instance | E7 / M05 (fiscal port and instance core) | none (pending): this change guarantees the `SALE` key string is stable (`keyString`) |
| L4 | Unique key per sale at the branch | A replayed batch between terminal and branch | P15 (branch relay) | `matrix.replayed-key-is-already-known`, `matrix.replayed-batch-of-fifty`, `chaos.two-hundred-sales-over-a-chaotic-link`, role `BRANCH` |
| L5 | Unique key per sale at the cloud with the UUID check | A replayed batch between branch and cloud, a restored terminal | P12 (cloud ingest) | `matrix.uuid-mismatch-is-rejected`, `matrix.restored-terminal-replays-old-numbers-with-new-uuids`, `chaos.two-hundred-sales-over-a-chaotic-link`, `chaos.restored-terminal-during-a-run`, role `CLOUD` |
| L6 | Cloud registry of sale keys that have a signed document and the instance that signed | The same sale signed by two instances after a failover | M10 (in-doubt registry) | none (pending) |
| L7 | The bridge answers a duplicate fiscal number claimed by another correlation id | The same fiscal number used twice | `dte-sii-bridge` (not changed in this job), verified by M09 fixtures | none (external) |
| L8 | Daily and till-close reconciliation of sales and documents | Anything that slipped through | P19 (till reconciliation view), P23 (acceptance) | none (pending) |

## ADDED Requirements

### Requirement: Layer registry file
`contracts/sync-v1/duplicate-layers.json` SHALL hold exactly 8 entries `L1` to `L8`, each with `layer`, `name`, `mechanism`, `stops`, `ownerChange` (a change id of `architecture.md`, or `external:dte-sii-bridge` for L7), `proof` and `status`. `proof` SHALL be a list of test ids with a `suite` (`sync-conformance`, `store-conformance`, `owner`); `status` SHALL be `PROVED` for L2, L4 and L5 and `PENDING_OWNER` for L1, L3, L6, L8, and `EXTERNAL` for L7. The `mechanism` and `stops` texts SHALL be the text of the table of section 6.10.

#### Scenario: Eight layers
- **WHEN** the registry test reads the file
- **THEN** it SHALL hold exactly the ids `L1` to `L8` in order, each `ownerChange` SHALL be a change id of `architecture.md` section 5 (E or P or M number) or `external:dte-sii-bridge`, and the statuses SHALL be `PENDING_OWNER`, `PROVED`, `PENDING_OWNER`, `PROVED`, `PROVED`, `PENDING_OWNER`, `EXTERNAL`, `PENDING_OWNER`

#### Scenario: Text matches the architecture document
- **WHEN** the docs test reads section 6.10 of `docs/pos-platform/02-technical-architecture.md` from `SPEC_ROOT` (skipped with a warning when the variable is not set)
- **THEN** the 8 `mechanism` and `stops` strings SHALL equal the cells of the table (whitespace-normalised)

#### Scenario: Registry validates against its schema
- **WHEN** `check-sync-contract` runs
- **THEN** the file SHALL validate against `schemas/duplicate-layers.schema.json` (closed), and the manifest SHALL include both files

### Requirement: Proofs exist
For every `PROVED` layer, each listed test id SHALL exist in the id list of its suite: `sync-conformance` ids in `CONFORMANCE_TEST_IDS` of `packages/sync-core/conformance`, `store-conformance` ids in `CONFORMANCE_TEST_IDS` of `@cc-suit/store-ports`. A `PROVED` layer SHALL have at least 2 ids. A `PENDING_OWNER` layer SHALL name its owner change and the test id the owner will register, in the form `<change id>:<kebab id>`.

#### Scenario: Ids resolve
- **WHEN** the registry test resolves the proofs of L2, L4 and L5
- **THEN** all 3 + 3 + 4 ids SHALL be found (L2 in the store suite, L4 and L5 in the sync suite), and a registry edited to name `matrix.does-not-exist` SHALL fail the test naming that id

#### Scenario: Pending layers name their proof
- **WHEN** the test reads L1, L3, L6 and L8
- **THEN** each SHALL list one id of the form `P07:checkout.confirm-double-press`, `E7:fiscal-port.same-key-same-document`, `M10:registry.same-sale-two-instances`, `P19:reconciliation.sales-without-document` (the ids are targets the owners register, and P23 checks that they exist)

### Requirement: Each proved layer has a role-specific run
L4 SHALL be proved by running the suite with role `BRANCH` and L5 with role `CLOUD`. A receiver implementation SHALL declare which layer it provides in its test file (`layer: 'L4'` or `'L5'`).

#### Scenario: Role is checked
- **WHEN** the registry test runs the suite helper `runLayerProof('L4')` against the in-memory server in both roles
- **THEN** it SHALL pass only with `BRANCH` and SHALL refuse the call with `WRONG_ROLE` for `CLOUD`; `runLayerProof('L5')` SHALL behave the other way round

#### Scenario: A layer cannot be marked proved without a proof
- **WHEN** a temporary copy of the registry sets L1 to `PROVED`
- **THEN** the registry test SHALL fail naming `L1` and the missing proof

### Requirement: Layers are listed in the contract README
`contracts/sync-v1/README.md` SHALL contain the table above, the key rule (terminal id, monotonic sequence, UUID), and the sentence that the idempotency check is valid at every hop because a relay never creates a new key.

#### Scenario: README content
- **WHEN** the docs test reads the README
- **THEN** it SHALL find the heading `Duplicate protection layers`, the 8 layer ids, and the words `never creates a new key`
