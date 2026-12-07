# Design: MFL in-doubt registry (M10)

## Context

ADR-007 layers (doc 3 section 7.6.3): 1 sale-derived signing key (POS, M05 stores it); 2 bounded wait and query (terminal, P25); **3 central registry checked before a fallback instance assigns**; **4 unreachable registry: sign with the "unchecked in doubt" mark, tenant may choose fail-closed**; **5 hold and pair detection in the outbox**; **6 annulment paths AN-1 and AN-2**; 7 sticky failover (terminal); **8 metrics**. This change builds 3 to 6 and the central part of 8.

## Goals / Non-Goals

**Goals**: no sale ends with two active legal documents without a recorded pair and a resolution; the check costs one cheap lookup; the unreachable case is explicit and visible; the matrix proves it.
**Non-Goals**: terminal behaviour (P25), issuing credit notes, deciding the legal form of a correction.

## Decisions

### D1. Tables (`mfl_outbox`, `registry/`, tenant-table template, forced RLS, harness)

| File | Table | Columns and constraints |
|---|---|---|
| `registry/0100` | `registry_entry` | `entry_id pk`, `signing_key`, `instance_id`, `instance_kind`, `kind`, `series`, `number`, `signed_at`, `terminal_id`, `recorded_at`; unique `(tenant_id, signing_key, instance_id, number)`; index `(tenant_id, signing_key, recorded_at)`; the first entry by `recorded_at` is the active one until a pair is resolved |
| `registry/0101` | `sale_key_pair` | `pair_id pk`, `signing_key`, `state` (`awaiting_documents`, `open`, `follow_up_pending`, `resolved`), `detected_at`, `proposed_option_id`, `resolution jsonb`, `kept_entry_id`, `version`; unique `(tenant_id, signing_key)` where `state <> 'resolved'` |
| `registry/0102` | `sale_key_pair_document` | `(pair_id, entry_id)`, `document_id` nullable until the document is relayed |

`awaiting_documents` is internal (OQ-M10-1 note): `listSaleKeyPairs` and `getSaleKeyPair` expose only `open`, `follow_up_pending` and `resolved`, because E7b `SaleKeyPair.documents` has exactly two `PairDocument`s with a document id; a pair becomes `open` when both documents are stored in the outbox. Until then `lookupRegistryKey` already answers `pairOpen: true` and the release guard keeps a stored document `held`.

### D2. Publish and lookup

`publishRegistryEntries` (credential: branch-server device token or `instanceCredential` with `outbox.registry.write`; `instanceId` from the credential): per entry in order, one transaction per call: new `(signing_key, instance, number)` with no other entry for the key: `recorded`; same triple: `duplicate`; an entry exists for the key from another instance or with another number: insert and `pair_detected` with the `pairId` (create the pair as `awaiting_documents` or `open`). It never answers an error for a second publisher (E7b). Entries are validated like relay items (kind, number, `signedAt` format, `terminalId` of the token's store). Rate and size: 200 entries per call.
`lookupRegistryKey` (`outbox.registry.read` or a branch-server token or a user token with `fiscal.outbox.read`): returns `RegistryRecord { signingKey, instanceId, instanceKind, kind, series, number, registeredAt, pairOpen }` of the **active** entry; unknown key or key outside the caller's tenant and store: one uniform 404.
Active entry rule: the earliest entry by `recorded_at` until the pair is resolved, then `kept_entry_id`. So after `KEY_SIGNED_ELSEWHERE` a terminal always fetches the document that will survive.

### D3. Instance side

- **Cloud** `registry-check` extension: `provide('RegistryClient', HttpRegistryClient)` (lookup with `outbox.registry.read`, publish with `outbox.registry.write`, timeout 2,000 ms placeholder, results mapped to `known`, `unknown`, `unreachable`; a 5xx or timeout is `unreachable`, never an error; a 404 is `unknown`), and `host.capabilities.add('registry-check')`. The cloud publishes through the same client: after each commit batch, entries of the new outbox rows (every 1 second, up to 200).
- **Local** `registry-client` extension, using `asLocalHost` (M06): a publisher loop every 1 second (OQ-M10-1) reads `pendingOutbox(200)` and publishes `{ signingKey, kind, series, number, signedAt, terminalId }` (idempotent, so repeats are `duplicate`; an in-memory high-water of published `outboxId` avoids resending within one process life). For kind `standby` it also provides `RegistryClient` and the capability (OQ-M10-5); for kind `local` (primary) it only publishes and the engine answers `not_applicable` (E7 D6.7, the primary does not check). Publishing is best effort: failure never blocks signing and never marks anything.
- The engine behaviour (known, unknown, unreachable, `inDoubt` plus fail-closed) is M05's; this change supplies the client and the capability.

### D4. Pairs, hold and options

Detection points: at publish (D2) and at relay (M09 intake: a second document with an already-registered `signing_key` and another number or instance). A pair needs its two documents in `outbox_document` to be exposed. **Release guard**: `pairOpenGuard(doc)` fails when an `awaiting_documents`, `open` or `follow_up_pending` pair exists for `(tenant, signing_key)`; it is appended to the list of `src/dispatch/release-guards.ts` (M09). Both documents of a pair stay `held`; a document already `queued` is moved back to `held` by the detector if not yet picked; a document already `sent`, `accepted` or beyond is submitted and cannot be held.

Options (`SaleKeyPair.options`) come from `CorrectionPolicy.options` of the Chile submission profile (M02): for each of the two documents the situation is `{ cause: 'duplicate_for_sale', submission: <status>, deliveredToCustomer }`. Because the centre does not know delivery (F-2), `deliveredToCustomer` null is evaluated as both `false` and `true` and the union of options is offered, each marked with the document it applies to. `proposedOptionId`: AN-1 when the extra candidate is `held` or `queued`, else AN-2.

`resolveSaleKeyPair` (`fiscal.indoubt.resolve`, `Idempotency-Key`): body `optionId`, `keepDocumentId` (one of the two), `note` (10 to 200). The extra document is the other one.
- `optionId` not offered: 422 `OPTION_NOT_OFFERED`.
- **AN-1** `withdraw_unsubmitted`: allowed only if the extra document is `held`, `queued` or `retrying` (never sent); else 409 `DOCUMENT_ALREADY_SUBMITTED` with `details.documentId` and `proposedOptionId` `AN-2`. Effect in one transaction: extra document `annulled` (never dispatched), kept document released from the pair guard, a `NumberSkipped` event (E7b `applyLedgerEvents`, S-1 amendment A-17; `data.reason` `duplicate_sale_key`, `data.linkedSigningKeys` the two keys, `data.environment`) for the extra number, queued through the M09 `ledger_event_queue` in the same transaction (fiscal-config records the number as `skipped` and the administrator annuls it with `annulNumbers`; E7b has no `NumberAnnulled` event), with `linkedSigningKeys` of the two keys (the same key twice is allowed by the E7b limit of 0 to 2), audit event naming both documents, pair `resolved`, registry active entry = kept entry.
- **AN-2** `reverse_by_credit_note`: allowed for any extra document state except `annulled`. Effect: pair `follow_up_pending`; the kept document is released; the extra document keeps its status; an audit event records the decision. The credit note itself is issued through the normal credit-note flow of a POS terminal (`pos-terminal-returns-credit-notes`, P11) and is outside this change. **Closing** (F-3, OQ-M10-3): a second `resolveSaleKeyPair` with the same `optionId`, the same `keepDocumentId` and a note naming the credit note moves `follow_up_pending` to `resolved`; any other second call is 409 `PAIR_ALREADY_RESOLVED`.
- State machine: `awaiting_documents` to `open` (both documents stored); `open` to `resolved` (AN-1) or `follow_up_pending` (AN-2); `follow_up_pending` to `resolved`; `resolved` final.
The legal form of both options is UNCONFIRMED (OQ-5, OQ-17); the administrator is the one who decides.

### D5. Unreachable registry and fail-closed

Registry unreachable at a checking instance: the document is signed `unchecked` (layer 4) and the audit chain records `document.signed.unchecked` (M05). The pair, if any, is found later by D2 and D4. With the tenant option fail-closed and `inDoubt: true`, the instance answers `REGISTRY_UNREACHABLE` and consumes nothing. The option reaches instances through the answers (S-1 amendment A-19, F-1 and OQ-M10-6 resolved): the 200 answers of `publishRegistryEntries` and `relayDocuments` carry `settings { failClosedOnInDoubt, holdWindowSeconds, version }`. `RegistryClient.settings()` and `Submitter.settings()` (the accessors of E6 D3 added by A-19) return the last member of each channel, `null` before the first answer. The extension supplies the engine option `settings.failClosedOnInDoubt: () => boolean` of M05 as `effective().failClosedOnInDoubt`, where `effective()` takes the member with the greatest `version` of the two accessors and falls back to the per-instance operator value `FAIL_CLOSED_ON_IN_DOUBT` (default false) while both are `null`. Both channels are written by the same tenant setting, so equal versions mean equal values; the publisher loop (every 1 s) keeps the cache fresh even when no document is relayed. A failed call keeps the cache. The instance never calls `getOutboxSettings`. The `holdWindowSeconds` read the same way is used by the local relay (M06) and not by this change.

### D6. Metrics (layer 8, central part)

`getOutboxSummary.openPairs` becomes the count of `open` and `follow_up_pending` pairs. A `registry_metrics` view (not an API) counts pairs detected and resolutions by option per store and tenant; the console shows the pairs list. Instance-side counts (in-doubt requests, unchecked signatures) are in instance audit chains (F-4).

### D7. Edits to M09 files (same lane, named)

1. `src/dispatch/release-guards.ts`: append `pairOpenGuard`.
2. `src/http/fetch-document.ts`: `registryState` becomes `pair_open` while a pair is open and the document returned is the active entry's, instead of the oldest document.
Both have a test in this change; M09 tests keep passing.

### D8. Fault matrix (R-2)

`services/outbox/tests/fault-matrix/` builds two engine instances in process with the E6 in-memory stores (a "primary" local with lease 1 to 10,000 and a "cloud" with lease 20,001 to 30,000, and a promoted "standby" with 10,001 to 20,000), a registry client over the real outbox service on PostgreSQL, a fake bridge, and a scripted terminal that applies the rules of doc 3 section 7.6.3 (query the primary within a bounded wait, then the standby, then the cloud with `inDoubt: true`). Fault injectors: drop the response after commit, delay a commit past the terminal's move, cut the registry link, lag a standby's keys.

| # | Scenario (doc 3 section 7.6.1 case) | Fault | Expected end state |
|---|---|---|---|
| S1 | a: request never reached the primary | drop the request | one document (cloud), no pair, no registry duplicate |
| S2 | b1: primary committed, response lost, publish had succeeded | drop response after commit | cloud answers `KEY_SIGNED_ELSEWHERE`, terminal fetches the primary's document, one document, no pair |
| S3 | b2: same, publish had not reached the registry | drop response and publish | cloud signs `unchecked`, both relay, pair detected, both `held`, AN-1 resolves: one active, one annulled, `NumberSkipped` event |
| S4 | c: primary crashed before commit | kill before commit | one document (cloud), no pair |
| S5 | d: primary slow, commits after the terminal resent | delay commit | pair as S3, same end state |
| S6 | e: promoted standby lagging, own sub-range | standby lacks the key | standby signs a new number from its own range, pair, AN-1, numbers of the two documents differ |
| S7 | fail-closed: registry down, `inDoubt: true`, option on | cut registry | `REGISTRY_UNREACHABLE`, no number consumed, nothing signed |
| S8 | AN-2: both submitted before the pair was found | hold window 0 and a late registry | pair resolved with AN-2, `follow_up_pending`, then closed with the credit-note note |

Invariants asserted after every scenario: exactly one non-annulled document per signing key (`outbox_document` where status not `annulled`) once pairs are resolved; every pair has a resolution or is `follow_up_pending`; no two documents share a fiscal number (unique constraint, plus the property over all scenarios); the bridge fake received no dispatch for an annulled document; for S3, S5, S6 the extra document was never dispatched. 8 scenarios, 5 invariants, each run with seeds 1 to 20 for the timing variants (S3, S5): 8 + 2 x 19 = 46 runs.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Publish lags the relay | pair found only at relay | detection at both points |
| Registry hard-down plus hard-down primary | window remains (doc 3) | `unchecked` mark, hold, pair, fail-closed option |
| Wrong AN-1 on a delivered document | customer holds a withdrawn document | AN-1 only for never-sent extra document and the administrator picks the kept one; legal form UNCONFIRMED |
| Fixed list of options | none | data of the profile |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M10-1 | Publish cadence | 1 s, best effort |
| OQ-M10-2 | Unknown delivery | both values, union |
| OQ-M10-3 | Close `follow_up_pending` | second resolve call |
| OQ-M10-4 | Registry retention | keep all |
| OQ-M10-5 | Standby checks the registry | yes |
| OQ-M10-6 | Fail-closed propagation | Resolved by A-19: `settings` in the publish and relay answers; operator value as fallback |
