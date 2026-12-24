# Step 16 Report - Documentation and handoff to the specs workspace

- Date: 2026-12-03
- Change: pos-tenant-admin-fleet-dashboard
- Agent: cc-tenant-admin-agent (factory job 014-pos-tenant-admin-fleet-dashboard)

This change does not edit files of other changes or of `docs/pos-platform/`. What follows is what the orchestrator or the owners of those artifacts need to apply (task 16.4).

## Documentation written in `CC_SUIT_TENANT_ADMIN` (16.1 to 16.3)

- `docs/api.md`: fleet and ingestion endpoints, reason codes, error codes, settings, examples from the curl run, new local commands. The sentence "no PUT route" now names the one exception.
- `docs/contracts.md`: "K9 received", the `MasterFeedHead` port, the dev device credential, links to the contract files.
- `CLAUDE.md`: the unit hosts the fleet read model, ingestion never calls the master, liveness uses receiver time only, no raw heartbeat is kept, no cross-tenant worker; commands `fleet:resolve` and `fleet:cleanup`; the "must not do" list names `PUT /v1/fleet/settings` as the only PUT.
- `docs/fleet-status-rule.md`: the colour rule, thresholds and defaults tagged [U], OQ-FD1.

`openspec validate pos-tenant-admin-fleet-dashboard --strict` answers "Change 'pos-tenant-admin-fleet-dashboard' is valid" (16.5).

## New HTTP routes

| Route | Caller |
|---|---|
| `GET /v1/fleet/stores` | any tenant user |
| `GET /v1/fleet/stores/{storeId}` | any tenant user |
| `GET /v1/fleet/stores/{storeId}/nodes/{nodeId}/history` | any tenant user |
| `GET /v1/fleet/propagation` | any tenant user |
| `GET /v1/fleet/settings` | any tenant user |
| `PUT /v1/fleet/settings` | `tenant_admin` |
| `POST /k9/v1/heartbeats` | node, device credential |
| `POST /k9/v1/heartbeats:batch` | branch server, device credential |

New commands: `npm run fleet:resolve -- --tenant <id>` and `npm run fleet:cleanup -- --tenant <id>`.

## Changes needed in other changes

1. `pos-master-terminal-feed`: the latest-seq answer must carry `committedAt`, and a commit-time lookup by `(tenantId, seq)` must exist. Today the master is the fake `FileMasterFeedHead` behind `MasterFeedHead`. Without these two reads, `PRICE_BEHIND` and the propagation report have no real source.
2. A real device credential verifier (K2 extension, OQ-K2) must replace `DevDeviceCredentialVerifier` and issue per-node credentials with the claims `tenantId`, `storeId`, `nodeId`, `nodeType`. The terminal enrolment issuer (`DevCredentialIssuer`) is still the development one, so its credential and the K9 device credential are two different dev formats today.
3. `pos-tenant-admin-console-web` (group 8): the fleet API is on this branch with the field names of D9. Fields the UI models should use: list item `store_id`, `code`, `name`, `closed`, `status`, `reasons[{code,text_key}]`, `notes`, `counts{expected,online,offline}`, `pending_terminals`, `worst_signing_level`, `max_seq_behind`, `last_seen_at`, `head_stale`; list envelope `next_cursor`, `as_of`, `head_stale`, `head_age_seconds`; settings `defaults`, `overrides`, `effective`, each with the six keys named in `docs/api.md`; history `transitions[{at,from,to}]`, `open_offline_since`, `flap_count`, `window_seconds`, `as_of`. No field the UI needs is missing. The simulator driver `test-support/k9-http/http-driver.ts` feeds a running dev server and can serve its E2E step.
4. Factory manifest (OQ-FD7): settled by round 6, the repo has a Jest backend and an Angular 21 console in `web/` (Vitest). The manifest stack should list both.

## Open questions

OQ-FD1 to OQ-FD9 of the design stay open with the defaults recorded there. New observations from the build:

| Id | Question | Default used |
|---|---|---|
| OQ-FD10 | The list API has no tenant-level totals (counts of green, amber, red, grey). The console must count from the page | None provided. Add `totals` only if the console needs them across pages |
| OQ-FD11 | Which user may call `fleet:resolve` and `fleet:cleanup` in an environment with many tenants (scheduler, OQ-FD6) | Operator runs one tenant at a time |
| OQ-FD12 | The 5 second head cache and the 30 second behind grace are per deployment, not per tenant for the cache | Only `behind_grace_seconds` is a tenant setting |
