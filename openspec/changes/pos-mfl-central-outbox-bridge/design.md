# Design: MFL central outbox and bridge client (M09)

## Context

Doc 3 section 7.7: the central outbox receives documents from local and cloud instances (at least once, idempotent on legal entity, type and number); the envelope is built and signed in the cloud (D9); the cloud calls the bridge's dispatch with a stable correlation id; the bridge answers before contacting the tax authority and the outcome arrives later as a notification; a rejection is never retried; `SII_IN_DOUBT` leads to a status query by track id and a manual decision, never a blind resend. The bridge (K8) is frozen and its code is read, not changed.

## Goals / Non-Goals

**Goals**: each document dispatched at most once; every outcome recorded verbatim; the in-doubt queue; metrics; the 13 operations of E7b assigned here.
**Non-Goals**: sale-key registry and pair handling (M10), the bridge itself, SII network code, any change to K8.

## Decisions

### D1. Tables (`mfl_outbox`, `core/`, tenant-table template, forced RLS, `mfl_outbox_app`)

| File | Table | Key columns and constraints |
|---|---|---|
| `core/0001`, `0002` | `tenant_state`, `k1_event_seen` | byte copies of the M03 changesets (K1 logic from `cloud-kit/src/k1`) |
| `core/0003` | `outbox_document` | `document_id pk`, `legal_entity_id`, `instance_id`, `instance_kind`, `store_id`, `terminal_id`, `signing_key`, `payload_hash`, `kind`, `type_code`, `series`, `number`, `issued_at`, `environment`, `document_hash`, `signed_bytes bytea`, `status`, `attempts`, `next_attempt_at`, `hold_until`, `correlation_id`, `track_id`, `authority jsonb`, `last_error jsonb`, `envelope_ref jsonb` (bridge `archiveRef` and claim), `received_at`, `updated_at`, `version`; **unique `(tenant_id, legal_entity_id, type_code, coalesce(series,''), number)`**; unique `(tenant_id, correlation_id)`; index `(tenant_id, status, next_attempt_at)`; index `(tenant_id, signing_key)` (not unique: M10) |
| `core/0004` | `attempt_history` | `(document_id, attempted_at)`, `outcome`, `error_code`, `http_status`; all attempts kept, API returns the last 50 |
| `core/0005` | `in_doubt_item` | `item_id pk`, `document_id unique`, `track_id`, `detected_at`, `status`, `last_checked_at`, `last_check jsonb`, `resolution jsonb` |
| `core/0006` | `outbox_settings` | one row per tenant: `hold_window_seconds` nullable, `fail_closed_on_in_doubt` bool default false, retry columns nullable, `version` |
| `core/0007` | `idempotency_record`, `outbox_audit` | as M04 (hash-chained audit via `@cc-suit/mfl-core` audit helpers) |
| `core/0008` | `ledger_event_queue` | `(tenant_id, event_id uuid)` primary key, `event jsonb` (one `LedgerEvent` of E7b A-17), `created_at`, `sent_at` nullable, `attempts`, `next_attempt_at`; written in the same transaction as the state change that causes the event (D7); no DELETE grant to the app role (a purge job removes rows sent more than 7 days ago) |

`signed_bytes` is stored in clear (OQ-M09-6): a signed document holds no key; it holds receiver personal data, protected by RLS and by never being logged. Statuses are the 8 of E7 D4.7 (`queued`, `held`, `sent`, `accepted`, `rejected`, `retrying`, `in_doubt`, `annulled`); `not_found` is an answer, not a stored status.

### D2. Bridge client and the certificate reference (F-1, accepted)

`BridgeClient` port with methods `signEnvelope(request)`, `dispatchEnvelope(request)`, `getEnvelopeStatus(request)`; the adapter `LambdaBridgeClient` uses the direct Lambda invoke path of the contract (an `operation` field at the top of the payload, IAM principal; OQ-M09-1) through an injected AWS Lambda client; `FakeBridge` is built from the schemas of `api-spec.yml` read at test time (the YAML is the source of truth; a schema excerpt is committed under `tests/fixtures/` with the bridge commit id, and a test compares it to the sibling file when present). Every request carries `environment` explicitly (no default, bridge rule) taken from the document, and a `correlationId`. The certificate argument is the `CertificateSecretRef` form for both operations (the bridge requires it for dispatch; using it for `signEnvelope` too keeps one form). `BridgeCertificateDirectory.refFor(legalEntityId, environment)` returns `{ bucket, key, secretArn }` from per-deployment configuration (parameter `BRIDGE_CERTIFICATE_REFS`, JSON, no secret value: names and ARNs only). No MFL operation sends certificate bytes to the bridge, so the no-export rule of doc 3 section 7.2 holds; whether the certificate also lives in MFL custody for document signing is the customer's supply (round 3) and OQ-6.

### D2b. Issuer data of the envelope (S-1 amendment A-18; finding F-2)

The envelope needs `rutEmisor` and `resolucion`. They are the E7b `LegalEntity` members `taxId`, `resolutionNumber` and `resolutionDate` of the document's `legalEntityId`. The port `LegalEntityIssuerDirectory.get(tenantId, legalEntityId): { taxId, resolutionNumber, resolutionDate }` is read once per dispatch tick per entity and cached for 300 s (placeholder). A missing `resolutionNumber` or `resolutionDate` (null) is a configuration error: the document goes to `retrying` with `last_error.code` `VALIDATION_ERROR`, `details.field` naming the E7b member, no bridge call, and an `AlertRaised` through the sink. The bind rule of E7b (A-18) makes this unreachable for a store-bound entity; the check stays for entities not yet bound.

Transport (decision): the outbox reads the legal entity from fiscal-config through the existing E7b read operation `getLegalEntity` (`GET /v1/legal-entities/{legalEntityId}`) with the service credential of audience `mfl-fiscal-config`. **That does not work today**: in `fiscal-config.v1.yaml` every operation is `userToken` (permission `fiscal.read`), and `instanceCredential` is accepted only by `getCloudProvisioningBundle`, `acknowledgeCloudProvisioning` and `applyLedgerEvents`. No operation is invented here. Fallback, in force until E7b is amended: the adapter `ConfiguredIssuerDirectory` reads the three values from per-deployment configuration (`LEGAL_ENTITY_ISSUER_REFS`, JSON keyed by legal entity id, no secret), the same class as `BRIDGE_CERTIFICATE_REFS` below, and the platform operator keeps it equal to the entity (a mismatch is detectable: the ledger events carry `legalEntityId`, and a later check can compare). The real adapter `FiscalConfigIssuerDirectory` (an HTTP client of `getLegalEntity`) is not built until E7b lets that operation accept `instanceCredential` of audience `mfl-fiscal-config` and subject kind `outbox`; the port and its fake are the testing seam in both cases.

### D3. Relay intake (`relayDocuments`)

Credentials: `deviceAccessToken` of `node_type` `branch_server` (instance id = `sub`) or `instanceCredential` of audience `mfl-outbox` (`outbox.relay` scope; a credential of audience `mfl-fiscal-config` is refused with 401 `UNAUTHENTICATED`, S-1 amendment A-23). Request closed, at most 4,194,304 bytes, 1 to 100 items; `signedBase64` at most 36,000 characters (27,000 decoded bytes: 36,000 x 3 / 4 = 27,000). Per item, in order, in one transaction per batch:
1. Shape and size (`INVALID_ITEM`); `legalEntityId` and `terminalId` belong to the token's tenant and store (`SCOPE_VIOLATION` as an item code); `environment` present.
2. `documentHash` equals the SHA-256 of the decoded bytes (`INVALID_ITEM` otherwise).
3. Insert; on conflict of the number key: equal `documentHash` gives `duplicate` (same `documentId`), another hash gives `rejected NUMBER_CONFLICT`, writes an audit event, queues an `AlertRaised` event (`data.alertType` `duplicate_number_rejected`, A-17) through the `AlertSink` and never overwrites the stored document.
4. New row: `status` `held` with `hold_until = received_at + holdWindow` when the window is above 0, else `queued`; `holdWindow` is the tenant setting or `documentSubmitter.holdWindowSeconds(kind)`.
The answer is 200 with `acks` in order and `settings` (S-1 amendment A-19): `{ failClosedOnInDoubt, holdWindowSeconds, version }` read from `outbox_settings` of the tenant in the same transaction (`holdWindowSeconds` null means the profile default; `version` is `outbox_settings.version + 1`, because E7b `InstanceRegistrySettings.version` is at least 1 while a tenant with no row has `OutboxSettings.version` 0, so the default reports 1 and every `putOutboxSettings` raises it). The `settings` member is present on every 200, also when all items are duplicates or rejected. A repeated batch gives `duplicate` for every item. The rate limit is 10 batches per minute per credential (placeholder, API Gateway usage plan).

### D4. Dispatcher

Scheduled function (every 1 minute, OQ-M09-2) plus a loop of ticks inside the invocation every 5 seconds for 55 seconds (placeholder), each tick:
1. Promotion: `held` rows with `hold_until <= now` and passing every release guard (`src/dispatch/release-guards.ts`; M09 has one guard, "hold elapsed"; M10 appends the pair guard) become `queued`.
2. Pick up to 20 rows with `status in ('queued','retrying') and next_attempt_at <= now` using `FOR UPDATE SKIP LOCKED` in a short transaction that moves them to a lease marker (`dispatching_until = now + 120 s`), so two dispatchers never take one row.
3. Per row, `signEnvelope` with `documents: [{ documentBase64 = signedBase64, tipoDTE = type code as integer, folio = number, documentId }]`, `rutEmisor` = legal entity tax id, `resolucion` (`numeroResolucion`, `fechaResolucion`) from the `LegalEntityIssuerDirectory` (D2b), `receiverCopy` false. Then `dispatchEnvelope` with `documentBase64 = envelopeBase64`, `tipoDTE`, `folio`, `fechaEmision` = the issue date (date part of `issued_at` in the profile zone), `correlationId = documentSubmitter.correlationId(ref)`, no `callbackUrl` (results come through the topic, OQ-M09-5). `signEnvelope` is side-effect free, so a crash before dispatch re-signs; a crash after the bridge accepted and before the database write retries `dispatchEnvelope` with the same correlation id, which the bridge answers with `claim: resumed` (K8 text), so no duplicate submission.
4. Answer handling through `documentSubmitter.interpret({ channel: 'bridge-error' | 'bridge-notification', ... })` and `retry(attempt, outcome, code)`: dispatch accepted: `sent` with `envelope_ref`; `SII_UNAVAILABLE` or a transport error: `retrying` with `next_attempt_at` from the plug-in table; `DUPLICATE_FOLIO` (409, another correlation id already claimed the folio): status `retrying` with `last_error.code` `DUPLICATE_FOLIO` and `next_attempt_at` null, so no tick picks it up (an operator case; E7 FP-U06 allows this combination), an `AlertRaised` event (`duplicate_number_rejected`) through the sink and no `SubmissionChanged` event; `SII_REJECTED`: `rejected`; `VALIDATION_ERROR`, `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`: `retrying` up to the plug-in limit then `rejected` with that code (a configuration problem; alerts through the sink); `SII_IN_DOUBT` or an unrecognised answer: `in_doubt` and an `in_doubt_item` (never resent).
5. Each attempt writes one `attempt_history` row and increments `attempts`. Any transport failure or timeout of `signEnvelope` or `dispatchEnvelope` is `retrying`: `signEnvelope` has no side effect and `dispatchEnvelope` with the same correlation id resumes (K8), so both are safe to repeat. A failure of `getEnvelopeStatus` only affects the status check that asked for it.

Never resend rule: a document in `in_doubt` is selected by no tick. Only `checkInDoubtStatus` (one `getEnvelopeStatus` by `trackId`) and `resolveInDoubt` move it.

### D5. Results (`notification` function)

An SQS queue subscribed to the bridge's result topic (queue and subscription are infrastructure, `serverless.yml` declares the queue consumer with `functionResponseType: ReportBatchItemFailures`, batch size 10, a dead-letter queue after 5 receives; placeholders). Each message is a `DispatchResultNotification`. Lookup by `correlationId`; unknown ids go to the DLQ after a log of the id only. Idempotent: applying the same `(correlationId, trackId, outcome)` twice changes nothing. `interpret` maps: `accepted` to status `accepted` with `authority { reference: trackId, state: estado, text: glosa }`; `rejected` to `rejected` (`SII_REJECTED`), never retried; `failed` to `retrying` (the bridge failed before the SII) per plug-in `retry`; `in_doubt` to `in_doubt` (`SII_IN_DOUBT`) and an item. A notification for a document already `accepted` or `rejected` with a different outcome is recorded in `attempt_history` and an audit event, and does not change the final status (the bridge: a terminal outcome is never overwritten). Every status change emits `SubmissionChanged` to the ledger feed (M04 port, fake here).

### D5b. Ledger events to fiscal-config (S-1 amendment A-17)

Producer side of `applyLedgerEvents`. In the transaction that stores a document the outbox inserts a `NumberAssigned` event (`data`: `environment`, `instanceId`, `signingKey`, `documentId`); in the transaction that changes a status to `sent`, `accepted` or `rejected` it inserts a `SubmissionChanged` event (`data`: `environment`, `status` `submitted`, `accepted` or `rejected`, `trackId` when known); the alert sink inserts an `AlertRaised` event (`data`: `alertType` `outbox_oldest_unsent` or `duplicate_number_rejected`, `severity`, `subject`). `eventId` is a UUIDv5 of the tenant, the event type and the natural key (`documentId` and status, or alert type and subject key) so a repeat produces the same id. A sender (scheduled function every 30 s, placeholder) takes at most 200 unsent rows in `created_at` order and posts them to `applyLedgerEvents` with the credential of audience `mfl-fiscal-config`, subject kind `outbox`, scope `fiscal.ledger.write` (M03; one credential per tenant, `LedgerCredentialProvider` port with a fake). `applied` and `duplicate` results mark the row sent; `rejected` with `INVALID_ITEM` or `SCOPE_VIOLATION` marks it sent with an audit event (a definitive answer); a transport failure or 5xx retries with backoff 5 s doubling to 300 s. The operation is idempotent per `eventId`, so at-least-once is safe. `OrphanDetected` and `NumberSkipped` are produced by M10 (pair path and orphan rule) into the same queue through the same port. The `LedgerFeed` and `AlertSink` ports stay with in-memory fakes for intake and dispatcher tests; the real adapters write the queue and call the operation.

### D6. Settings, metrics, console rules

`OutboxSettings` as E7b: `holdWindowSeconds` 0 to 172,800 or null (profile default), `failClosedOnInDoubt` default false (availability, doc 3 section 7.6.3 layer 4), `retry` fields null or in range; `If-Match` on put. `getOutboxSummary`: `counts` for the 8 statuses, `oldestUnsentAgeSeconds` = `now - issued_at` of the oldest row in `queued`, `held` or `retrying` (null if none), `openInDoubt`, `openPairs` (0 until M10), `asOf`. The alert sink receives `outbox_oldest_unsent` when the age exceeds the tenant threshold (it becomes an `AlertRaised` event, D5b). `retryOutboxDocument`: from `queued` or `retrying` sets `next_attempt_at = now` (202); `in_doubt` gives `IN_DOUBT_NO_BLIND_RESEND`, `rejected` gives `REJECTION_NOT_RETRYABLE`, others `DOCUMENT_STATE_CONFLICT` with `details.status` and, for `held`, `holdUntil`. `fetchDocumentBySigningKey` returns the oldest document of the key with `registryState: "active"` (M10 refines it). `getSubmissionStatuses` returns the E7 D4.7 item per key, `not_found` for another tenant's or store's key. `checkInDoubtStatus` is limited to 6 per minute per item.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Two dispatchers take one row | double dispatch | `SKIP LOCKED` plus lease marker, and the bridge dedup by correlation id |
| Bridge outage | backlog | retry table, `oldestUnsentAgeSeconds`, alert |
| Certificate reference missing | nothing dispatches | `CERTIFICATE_ERROR` path, alert, visible in the document `last_error` |
| `getLegalEntity` is `userToken` only | the outbox cannot read the issuer data with its service credential | `ConfiguredIssuerDirectory` fallback (D2b), gap reported to the S-3 reviewer |
| fiscal-config unreachable | ledger events wait | transactional queue, backoff, `applyLedgerEvents` idempotent per `eventId` |
| Stored bytes hold receiver data | privacy | RLS, no logging, retention is a later decision |
| Notification before the dispatch answer is stored | unknown correlation id | message returns to the queue (visibility timeout) until the row shows `sent` or the DLQ takes it after 5 receives |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M09-1 | Bridge transport | direct Lambda invoke through a port |
| OQ-M09-2 | Dispatcher cadence | 1 minute schedule, 5 s ticks, batch 20 |
| OQ-M09-3 | Certificate reference source | per-deployment directory (F-1 accepted, platform configuration) |
| OQ-M09-4 | Poll accepted documents | no |
| OQ-M09-5 | Result transport | topic to queue |
| OQ-M09-6 | Document bytes at rest | in clear under RLS |
