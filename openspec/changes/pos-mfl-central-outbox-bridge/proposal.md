# MFL central outbox and bridge client (M09): relay intake, hold stage, envelope signed in the cloud, results, stable correlation id, SII_IN_DOUBT queue

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M09 of `architecture.md`. Roadmap increment 2S.8; acceptance criterion 6 of Phase 2S (outbox reaches the bridge once, duplicate-number answer recorded and alerted, oldest unsent age reported). The bridge contract K8 (`../DTE-SII-BRIDGE/docs/api-spec.yml`) is **unchanged**: this change is a consumer.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.8 (and the hold stage of 2S.7 layer 5, without pair detection).
- **Wave**: 4, lane L12, first change of the lane (order M09, M10). Database lane (`mfl_outbox`).
- **Depends on**: M05 (outbox rows and relay item shape), M03 (K1 logic, verifiers, service credentials with the two audiences `mfl-outbox` and `mfl-fiscal-config`, A-23), M02 (submission subpath of the Chile profile), E7b (`outbox.v1.yaml`), E7 (error codes, submission status values).
- **Depended on by**: M10 (same service, next in lane), M06 and M07 (their relays call it), M11, P20 (reporting reads submission status), P25.
- **Frozen inputs** (read only):
  - `../DTE-SII-BRIDGE/docs/api-spec.yml` (K8, frozen, v1): `SignEnvelopeRequest` and `SignEnvelopeResponse`, `DispatchEnvelopeRequest` (one `tipoDTE` and one `folio`; `correlationId` rule: "a retry carrying the same correlationId resumes a dispatch whose enqueue failed; a different one is answered DUPLICATE_FOLIO"; certificate must be the secret-reference form `CertificateSecretRef` because the operation enqueues) and `DispatchEnvelopeResponse` (`accepted`, `archiveRef`, `claim` `claimed|resumed`, `deduplicationId`), `GetEnvelopeStatusRequest`, `DispatchResultNotification` (`outcome` accepted, rejected, failed, in_doubt; at least once; repeats idempotent on `correlationId` and `trackId`), `ErrorCode` (10 codes), `x-contract-freeze`. Bridge code: `src/services/envelope.service.ts`, `dispatch.service.ts` (read only, behaviour cited, not copied).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/outbox/openapi/outbox.v1.yaml` (the 13 operations of this change), `design.md` D2, D6 (schemas `OutboxDocument`, `OutboxSummary`, `InDoubtItem`, `RelayBatch`, `OutboxSettings`, `FetchedDocument`, `InstanceRegistrySettings`), D9 (codes), D11 (limits: relay body 4,194,304 bytes, 100 items, `signedBase64` at most 36,000 characters, `checkInDoubtStatus` 6 per minute per item).
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): D4.7 (`submissionStatus` values and `lastError` codes), D7.2 (codes 23 to 27 of origin `submission`).
  - `openspec/changes/pos-mfl-country-plugin-chile/` (M02): D5 and D5b (`documentSubmitter`, `retry`, `hold`, subpath).
  - `openspec/changes/pos-mfl-scaffold/` (E6): `Submitter`, `RelayItem`, `RelayAck` (D3), D8 (`mfl_outbox` roles and ranges `core/` 0001 to 0099, `registry/` 0100 to 0199).
  - `docs/pos-platform/02-technical-architecture.md` sections 7.6.3 (layer 5), 7.7; `architecture.md` D9 (envelope signed in the cloud) and "Placement decisions".
- **Owned paths** (lane L12, restricted to this change): `services/outbox/**` except `openapi/**`. (M10 owns the rest of the lane's paths.)

## Why

The terminal-side and instance-side work ends when a signed document is stored. Everything the tax authority sees starts here: the central outbox holds the document for the hold window, has the bridge sign the envelope (the bridge holds the envelope-signing certificate, doc 3 section 7.7: "the branch server signs individual documents only"), dispatches with a stable correlation id, and turns the answers into statuses. The two properties that must never fail are "one document is submitted at most once" and "an unknown outcome is never resent".

## What Changes

- **Service `services/outbox`** (Serverless 3 Lambda, `mfl_outbox`, port 3403): functions `api`, `dispatcher` (scheduled), `notification` (queue consumer, `ReportBatchItemFailures`).
- **Relay intake** (`relayDocuments`): per-item acks `stored`, `duplicate`, `rejected` (`NUMBER_CONFLICT`, `INVALID_ITEM`, `SCOPE_VIOLATION`), idempotent on legal entity, type, series and number.
- **Hold stage**: `held` until `hold_until` (plug-in default 3,600 s, tenant override), release guards list for M10.
- **Dispatcher**: per document `signEnvelope` then `dispatchEnvelope` through a `BridgeClient` port (Lambda invoke adapter, fake), stable correlation id, no blind resend, retry per plug-in table.
- **Results**: result-notification consumer, idempotent; statuses `sent`, `accepted`, `rejected`, `retrying`, `in_doubt`; verbatim authority fields.
- **`SII_IN_DOUBT` queue**: items, `checkInDoubtStatus` (one `getEnvelopeStatus`, never a resend), `resolveInDoubt`.
- **Console API**: `listOutboxDocuments`, `getOutboxDocument`, `getOutboxSummary`, `retryOutboxDocument`, in-doubt operations, `getOutboxSettings`, `putOutboxSettings`; terminal-facing `getSubmissionStatuses` and `fetchDocumentBySigningKey`.
- **Metrics**: `oldestUnsentAgeSeconds`, counts per status.
- **Ledger and alert feed to fiscal-config** (S-1 amendment A-17): the outbox produces `LedgerEvent` values (`NumberAssigned`, `SubmissionChanged`, `AlertRaised`; `OrphanDetected` and `NumberSkipped` belong to M10) into a transactional queue and sends them in batches of at most 200 to the E7b operation `applyLedgerEvents` with a credential of audience `mfl-fiscal-config` and subject kind `outbox`. The `AlertSink` port (`outbox_oldest_unsent`, `duplicate_number_rejected`) has an in-memory fake as the testing seam and its real adapter writes `AlertRaised` events.
- **Settings in the relay answer** (A-19): the 200 answer of `relayDocuments` carries `settings`.
- **Database** (`mfl_outbox`, `core/`): `tenant_state`, `k1_event_seen` (copies), `outbox_document`, `attempt_history`, `in_doubt_item`, `outbox_settings`, `idempotency_record`, `outbox_audit`, `ledger_event_queue`; forced RLS, harness.

Not built: sale-key registry, lookup, pair detection, annulment (M10).

## Capabilities

### New Capabilities

- `outbox-relay-and-store`: intake, idempotency, hold, statuses, tables, metrics.
- `outbox-bridge-dispatch`: dispatcher, bridge client, correlation id, results, in-doubt rules.
- `outbox-console-api`: console and terminal-facing operations of `outbox.v1.yaml` owned here.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. `../DTE-SII-BRIDGE` is read only and no bridge file changes; a fake bridge built from `api-spec.yml` schemas stands in for it in every test.
- Accepted, no contract change: F-1 the bridge reads the envelope-signing certificate from its own S3 object and Secrets Manager ARN (`CertificateSecretRef`), while fiscal-config holds the certificate in MFL custody. A `BridgeCertificateDirectory` port per deployment (`legalEntityId`, `environment` to `{ bucket, key, secretArn }`) is platform configuration set by the operator; no certificate crosses to the bridge from the MFL, so the no-export rule holds (design D2). Fallback if the platform wants the reference in fiscal-config: an additive field in a later E7b amendment; nothing here changes except the adapter.
- Resolved by S-1 amendment A-18 (partly): the issuer data of the envelope (`rutEmisor`, `resolucion`) exists in E7b `LegalEntity` (`taxId`, `resolutionNumber`, `resolutionDate`). The former finding F-2 stays open only for the transport: `getLegalEntity` of `fiscal-config.v1.yaml` accepts `userToken` only, so the outbox cannot read it with its service credential. No operation is invented; the outbox reads the three values through the `LegalEntityIssuerDirectory` port, whose adapter is configuration until E7b lets `getLegalEntity` accept `instanceCredential` of audience `mfl-fiscal-config` and subject kind `outbox` (gap reported to the S-3 reviewer, design D2b).
- Resolved by S-1 amendment A-17: the former finding F-3 (no E7b operation carries `outbox_oldest_unsent` and `duplicate_number_rejected`) is closed; both travel as `AlertRaised` events of `applyLedgerEvents`.
- Tax and SII statements: none asserted. The hold window default (3,600 s) and retry numbers are labelled placeholders; the submission deadline for documents signed offline is UNCONFIRMED (doc 3 section 7.7), exposed as a metric and a configurable alert, never as a rule. `accepted` means "the SII received the envelope and returned a trackId" (bridge contract), not that every document was approved.

## Open questions (defaults taken, see `design.md`)

OQ-M09-1 bridge transport (direct invoke); OQ-M09-2 dispatcher tick and batch; OQ-M09-3 certificate reference source (F-1, accepted: platform configuration); OQ-M09-4 whether to poll status of accepted documents (default no); OQ-M09-5 result transport (SNS to SQS); OQ-M09-6 stored document bytes in the outbox database.
