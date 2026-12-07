# POS cloud reporting (P20): daily sales by store and tender, fiscal number and submission status, sync report

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P20 of `architecture.md`. Roadmap increment 2.8 (minimal reporting and audit views), cloud half. S-2 group B. "Reporting views: POS `services/reporting` reads views owned by the sync database, in its own changelog folder" (placement decisions).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.8 (first acceptance test: "Daily sales equals the sum of stored sales for the same scope").
- **Wave**: 5, lane L17.
- **Depends on**: P12 `pos-sync-ingest-service` (tables `sync_item`, `sync_terminal`, `sync_gap`, `sync_alert`, `cloud-kit`), M09 `pos-mfl-central-outbox-bridge` (the service behind the outbox API; the contract is E7b, wave 0). It also reads what P13 `pos-sync-sale-events-k5` fixes in `contracts/k5/sale-body-expectation.json` and what P05 stores in `pos_directory_audit`; `architecture.md` lists neither as a dependency (finding F-1).
- **Depended on by**: P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-mfl-admin-api-contracts` (E7b): `services/outbox/openapi/outbox.v1.yaml` operations `listOutboxDocuments` (`GET /v1/outbox/documents`, permission `fiscal.outbox.read`, filters `status`, `legalEntityId`, `typeCode`, `instanceId`, `signingKey`, `issuedFrom`, `issuedTo`, newest first, cursor paging) and `getOutboxSummary` (`GET /v1/outbox/summary`, `counts` of the 8 statuses, `oldestUnsentAgeSeconds`, `openInDoubt`, `openPairs`, `asOf`); schemas `OutboxDocument` (it carries no document bytes), `OutboxSummary`, `SubmissionStatus`, `ErrorEnvelope`; security scheme `userToken`; the canonical examples used by the fake outbox of this change.
  - `openspec/changes/pos-sync-upload-contract` (E5): design D4 (key, kinds), D4a (amendment A-12: the `SALE` body root `kind` is `SALE` or `RETURN`; a return is a sale-aggregate document with the next terminal sequence), D8 (gaps, high-water mark), D9 (alert codes and severities).
  - `openspec/changes/pos-sync-ingest-service` (P12): tables of design D4 and `cloud-kit` (`withTenant`, user token verifier, `createApiHandler`).
  - `openspec/changes/pos-sync-sale-events-k5` (P13): `contracts/k5/sale-body-expectation.json` (the body paths `kind`, `completedAt`, `currency`, `total`, `tenders[].method`, `tenders[].amount`; P20 does not read the `RETURN`-only `reference` paths).
  - `openspec/changes/pos-cloud-operator-directory` (P05): table `pos_directory_audit`.
  - `openspec/changes/pos-terminal-scaffold` (E3): `services/reporting` stub, `GET` port `REPORTING_PORT` 3302, `services/sync/db/changelog/reporting/` range 0400 to 0499 (`ranges.json`), isolation harness.
  - `docs/pos-platform/04-roadmap.md` 6.1 row 2.8 and the minimal reporting list; `docs/pos-platform/02-technical-architecture.md` section 9.4 (sync signals, fiscal numbers, outbox signals).
- **Owned paths** (lane L17, `parallel-plan.md` section 6): `services/reporting/**`, `services/sync/db/changelog/reporting/**` (0400 to 0499).

## Why

A tenant administrator needs to see what the stores sold per day and per way of payment, whether sales arrive in the cloud (sync health and alerts), and whether the legal documents of those sales were submitted. The terminal shows its own till and variance reports (P19). Without a cloud report API nobody can check the system of record, and the first acceptance test of 2.8 (daily sales equal the sum of stored sales) has no subject.

## What Changes

- **Views in the sync database** (`services/sync/db/changelog/reporting/`): sale facts (with the body `kind`, `SALE` or `RETURN`) and tender facts read from `sync_item` bodies with guarded casts, `security_invoker` so row-level security applies to the caller, plus a daily lag view.
- **`services/reporting`**: a read-only API (6 `GET` routes) for the daily sales by store and tender (a `RETURN` reduces revenue and has its own returns columns, amendment A-12), the sync summary, the alert feed, the fiscal summary and document list (from the MFL outbox API, caller's token forwarded), and the directory audit. K2 user token, tenant from the token, read-only database session.
- **Serverless packaging and a local server** on port 3302.

No UI (nothing in the plan consumes these routes yet, finding F-6), no export, no write path, no new table, no change in `services/sync` code.

## Capabilities

### New Capabilities

- `sales-reports`: the daily sales report, arithmetic, scope, timezone and ranges.
- `sync-and-audit-reports`: sync summary, upload lag, alert feed, directory audit.
- `fiscal-reports`: summary and document list through the MFL outbox API, degraded behaviour, reconciliation counts.
- `reporting-service-and-views`: views, read-only session, authentication, packaging, local run, performance.

### Modified Capabilities

None.

## Impact

- `services/reporting/package.json` gains no runtime dependency beyond `pg` (already used) and Ajv for validating the outbox responses on the server side; the lockfile is the orchestrator's.
- The service forwards the caller's bearer token to one configured URL (the outbox) and nowhere else.
- Tax and SII statements: none. Submission status values are shown as the MFL reports them; the submission deadline of Phase 2G is not applied here.

## Open questions and findings (defaults in `design.md`)

OQ-P20-1 business day timezone; OQ-P20-2 roles that may read reports; OQ-P20-3 cash change and tender amounts; OQ-P20-4 documents per store filter; OQ-P20-5 token forwarding to the outbox. Findings F-1 to F-6: the undeclared dependencies, no read-only role, the sale body paths, the missing store filter of the outbox, store timezone not available, no consumer UI.
