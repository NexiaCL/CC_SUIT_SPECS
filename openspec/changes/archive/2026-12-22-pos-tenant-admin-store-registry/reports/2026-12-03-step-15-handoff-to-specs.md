# Step 15 Report - Hand-off to the specs workspace

- Date: 2026-12-03
- Change: pos-tenant-admin-store-registry
- Agent: cc-tenant-admin-agent (factory job 006-pos-tenant-admin-store-registry)
- Repository: `CC_SUIT_TENANT_ADMIN`, branch `factory/006-pos-tenant-admin-store-registry`

This change edited no file of the specs workspace except `tasks.md` (ticks) and this `reports/` folder.
The items below are for the owner of the specs (task 15.3).

## Open questions: what changed

| Id | Status after the build | Note |
|---|---|---|
| OQ-S1 | Still open, now evidenced | The names differ exactly as listed below. This unit reads K1 as published and never maps silently; tests carry OQ-S1 in their names (`src/k1/parse-k1-envelope.test.ts`, `src/k1/k1-contract.test.ts`) |
| OQ-S2 | Unchanged | Only `tenant_admin` is read from the token roles. Closing a store is always allowed here when the tenant is active; a suspended tenant cannot close (see D4 below) |
| OQ-S3 | Unchanged | `legalEntityRef` is always `null`, required by the schemas |
| OQ-S4 | Unchanged | The store takes the tenant country from `tenant_ref` |
| OQ-S5 | Refined | The code is accepted in any letter case, stored in **upper case**, unique per tenant case-insensitively (`lower(code)` index) and never reused after a close. Consumers see upper-case codes only, and the K3 schemas pin `^[A-Z0-9-]{1,20}$` |
| OQ-S6 | Unchanged | Closed stores do not count against `max_stores` |
| OQ-S7 | Unchanged | Suspended: create, change and close give 403 `TENANT_SUSPENDED`, reads give 200 |
| OQ-S8 | Unchanged | Not built. A tenant with no snapshot gets 409 `TENANT_NOT_PROVISIONED`. The K1 source is a port (`K1EventSource`) with a JSON-lines adapter and an in-memory fake; the real source would be the pull endpoint `GET /k1/tenants` of `CC_SUIT_ADMIN` |
| OQ-S9 | Unchanged | Local `node:http` server and JSON-lines publisher only |
| OQ-S10 | Unchanged | Static `X-Service-Key` (`K3_SERVICE_KEY`), compared in constant time and never logged |
| OQ-S11 | Unchanged | No attribute beyond code, name and country |

## Field-name differences with the master consumer copy and with K1 (OQ-S1)

Compared with `CC_SUIT_MAESTRA/contracts/consumed/` (job 007 worktree, commit `327f861`) and
`CC_SUIT_ADMIN/contracts/k1/` (commit `a9b2043`):

| Subject | K1 (`CC_SUIT_ADMIN`) | K3 (this unit) and the master copy |
|---|---|---|
| Envelope | `event_id`, `event_type`, `schema_version`, `tenant_id`, `occurred_at`, `version`, body under `payload` | `eventId`, `eventType`, `schemaVersion`, `tenantId`, `occurredAt`, `version`, body under `data` |
| Entitlement limit | `payload.entitlements.max_stores` (flat keys such as `max_terminals`, `module.pos`) | not carried |
| Country | `payload.country_code`, `country_profile_version` | `data.countryCode` |
| Store id | not carried | `data.storeId` (HTTP API: `store_id`) |
| Pull payloads | `GET /k1/tenants`: `id`, `last_event_version`, snake_case | `GET /k3/tenants/{id}/stores`: `tenant_id`, `last_event_seq`, snake_case store fields; `GET .../events`: `tenantSeq` and camelCase events inside a snake_case page |
| Strictness | closed objects (`additionalProperties: false`) | this unit: closed objects; master copy: tolerant reader. All three golden examples validate against the master copy |

Other differences seen: the master copy does not constrain `code` to upper case (this unit does); K1 has
`alias` and `entitlements_version` that K3 does not need. For the master (task 3.7 and group 10 of
`pos-master-tenant-store-registry`): `contracts/k3/` now exists with `examples/` and the replay kit
`test-support/k3/replay-kit.ts`, so the deferred item OQ-K3-1 of its `OPEN_ITEMS.md` can be closed.

## Where the build departs from the change text (no spec file was edited)

1. Design D4 says closing is allowed "when the tenant is suspended or not (see D5)"; D5 and the spec
   `tenant-entitlement-limit` say close is refused with 403 `TENANT_SUSPENDED`. The spec was followed. The
   sentence in D4 should be reworded.
2. Design D5 says `rejected_event` is "not readable by the API role" while the K1 consumer runs under the
   same role. Built as: `tadmin_app` has `INSERT` only on `rejected_event` (no `SELECT`, no `UPDATE`), one
   row per rejection, no upsert. The owner reads it for diagnosis. The raw envelope is kept as text.
3. The error body is `{ message, code }` and the success body `{ data, message }` as the change says. The
   admin unit uses `{ error: { code, message } }`; the two units differ.
4. Beyond the three event schemas, `contracts/k3/` also holds the schemas and examples of the two pull
   responses (`store-event-page`, `tenant-store-state`), so a consumer can validate them.
5. `PATCH /v1/stores/{id}` is the change route (the task said PUT or PATCH). `POST /v1/stores/{id}/close`
   accepts an optional `expected_version`.
6. A store name that looks like an email address is refused (422), because events and audit carry no
   personal data.
7. Changeset `0007-relay-policy` also grants `CONNECT` and schema `USAGE` to `tadmin_relay`, so `db:reset`
   (which recreates the database) restores them. The role itself comes from `docker/initdb/02-relay-role.sql`,
   which only runs on a new volume: an existing volume must be recreated once.
8. `test-support/db-jest/global-setup.ts` now applies the pending schema changesets once per `test:db` run.
9. A K1 event for an unknown tenant is recorded and retried (batch item failure), because its activation may
   arrive later. Poison records are recorded and acknowledged.

## New open questions

| Id | Question | Default used |
|---|---|---|
| OQ-S12 | Should the master copy of K3 (consumer side) require upper-case codes, or should this unit emit the code as typed? | Upper case, stored and published |
| OQ-S13 | Which permission or role names beyond `tenant_admin` may read stores (OQ-D4-23, OQ-R6 of the master)? | Any authenticated user of the tenant may read; only `tenant_admin` writes |
| OQ-S14 | Should a failing publisher block the other tenants of the same relay run? | Yes: the run stops at the first failure to keep per-tenant order; the next run resumes. A per-tenant stop would be a small change |
