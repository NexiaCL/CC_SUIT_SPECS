# Step 14 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-tenant-admin-fleet-dashboard
- Agent: cc-tenant-admin-agent (factory job 014-pos-tenant-admin-fleet-dashboard)
- Repository: `CC_SUIT_TENANT_ADMIN` worktree `.factory-worktrees/014-pos-tenant-admin-fleet-dashboard/CC_SUIT_TENANT_ADMIN`, branch `factory/014-pos-tenant-admin-fleet-dashboard`

The agent ran every command below against the real dev server (`npm run dev` equivalent: `node dist/scripts/dev-server.js` on port 3214 with the local adapters, the fake key set, the dev device credential verifier and the file-based fake master) and the Dockerized PostgreSQL 16 (project `job014-tadmin`, port 55434). The server and the simulator ran on the real clock, so the offline checks waited for real seconds (N is 30 s).

## How the K9 simulator was the client

`test-support/k9-http/http-driver.ts` (committed, compiled ad hoc with `tsc` to `/tmp`, never part of the build) builds a fleet with `buildFleet` of `test-support/k9/simulator.ts`: store 1 with a branch server and 6 terminals, store 2 with 2 terminals and no server. Each simulated node ticks once per real second, its heartbeat is retargeted to the ids of the registry (the same retargeting as `FleetDriver` in the tests), signed with a device credential from `DevDeviceCredentialSigner` and posted with `POST /k9/v1/heartbeats` through `fetch`. A control file, re-read every second, silences nodes (the node goes offline for the cloud and returns when it is removed from the list), changes the signing level and connectivity state, and delivers hints (the node applies a feed entry after a delay). Every check below is a `curl` call of the shell.

## Presentation

- Tokens and device credentials appear as `$TA_ADMIN`, `$TA_USER`, `$TB_ADMIN`, `$C05` (device credential of S01/T-05) and `$CB` (S01 branch server). `Bearer` values and `pin` and `device_credential` fields are masked by the run script.
- Tenants: `T-A` is `5b1f3c2e-8a44-4d7b-b2d1-0000000000a1` (`$TA`), `T-B` is `...0000000000b1`. Both were activated through the real K1 consumer from the golden `tenant-activated` example, `max_stores` 6 and `max_terminals` 30.
- Stores of T-A: `S01` (branch server + `T-01` to `T-06`), `S02` (`T-01`, `T-02`, no server), `S03` (no terminals). The branch server has no registry row: it exists once its first heartbeat is accepted. T-B has `S77`.
- The simulator store `S-01` is the registry store `S01` and so on. Response headers other than `cache-control` and `retry-after` are dropped; a body longer than 1,800 characters is cut.
- Test-only interventions: in 14.7 two rows per tenant were inserted as the `postgres` superuser (a transition and a pending sample 40 days old), because a real wait of 30 days is not possible. The application never runs as that role. The fake master head was moved by writing `.local/master-feed.json`.
- The system clock of the run reads December 2026, as in the earlier reports of this repository.

## Summary

| Task | Check | Expected | Got |
|---|---|---|---|
| 14.1 | create 3 stores and 8 terminals through the registry API, enrol them with the PIN exchange | 201 each, enrolled | as expected, all 8 `enrolled` |
| 14.2 | valid heartbeat, then the same message id | 202, then 202 with the same receive time | 202, 202 identical `receivedAt` |
| 14.2 | batch of 3 with one invalid entry | 202 with three ordered results | `202, 422, 202` |
| 14.2 | body that names another tenant | 403 `CREDENTIAL_MISMATCH` | 403 |
| 14.2 | body above 2,048 bytes | 413 `TOO_LARGE` | 413 |
| 14.2 | unknown field | 422 `SCHEMA_INVALID` | 422 |
| 14.2 | schema version 3 | 426 with the supported versions | 426 `supportedVersions [1]` |
| 14.2 | no credential, a garbage credential | 401 | 401, 401 |
| 14.2 | two heartbeats of one node within a second | 202 then 429 with `Retry-After` | 202, 429 `retry-after: 1` |
| 14.2 | batch with a terminal credential, GET on the heartbeat path | 403, 405 | 403, 405 |
| 14.3 | all nodes sending | S01 and S02 green, S03 (no terminals) grey `NO_NODES` | as expected |
| 14.3 | S01 T-02 silent 34 s | S01 amber `NODE_OFFLINE`, T-02 offline with age 41 s | as expected |
| 14.3 | T-02 returns | amber 3 s after the first heartbeat, green after the second within N | amber, then green |
| 14.3 | S01 branch server silent, terminals sending | amber `NODE_OFFLINE` | amber |
| 14.3 | all 7 nodes of S01 silent | red `STORE_DARK` | red |
| 14.3 | all return | green | green |
| 14.4 | S02 T-01 reports `N1`, then `N2`, then `N0` | amber `SIGNING_N1`, red `SIGNING_N2`, green | as expected |
| 14.4 | master head 124 committed 10 s ago | not behind (inside the 30 s grace) | green |
| 14.4 | 37 s later, no node applied 124 | amber `PRICE_BEHIND`, `seq_behind` 1 on 6 terminals | as expected |
| 14.5 | history of T-02 (two offline periods, back online) | 4 transitions, no open period, flap count 2 | as expected |
| 14.5 | history of T-03 after 38 s of silence | an open offline period | `open_offline_since` set |
| 14.5 | window 9999d | 422 `VALIDATION_FAILED` | 422 |
| 14.5 | entry 125 committed now, applied 7 s after the hint by 6 terminals | 6 measured, p50 about 7 s, all within 20 s | 6 measured, p50 7,401 ms, max 7,401 ms, within target 6 |
| 14.5 | propagation of a store of T-B with a T-A token | 404 | 404 `STORE_NOT_FOUND` |
| 14.6 | GET settings as a plain user | 200 | 200 |
| 14.6 | PUT N 60 as `tenant_admin`; T-B reads its own settings | 200; T-B unchanged | 200; T-B `offline_after_seconds` still 30 |
| 14.6 | PUT N 15 | 422 | 422 `VALIDATION_FAILED` |
| 14.6 | PUT as a plain user, with `tenant_id` in the body, without a token | 403, 422 `UNKNOWN_FIELD`, 401 | as expected |
| 14.6 | staff token on a fleet read | 401 | 401 |
| 14.6 | store of T-B and an unknown store with a T-A token | identical 404 | identical 404 `STORE_NOT_FOUND` |
| 14.6 | `tenant_id` of T-B in the query | ignored | list holds only S01, S02, S03 |
| 14.7 | `fleet:resolve --tenant T-A` with one old pending sample | the sample becomes `unavailable`, T-B untouched | "resolved 0, made 1 unavailable"; T-B pending 1 |
| 14.7 | `fleet:cleanup --tenant T-A` | old transition and sample deleted, T-B untouched | "deleted 1 transition(s), 1 sample(s), 0 node state row(s)"; T-B 1 and 1 |
| 14.7 | `fleet:cleanup` without a tenant | exit 2 and usage | exit 2 |
| 14.8 | server log scan | no credential, no body | none found |
| 14.8 | stop, `db:reset`, compare with the baseline of 13.1 | identical | identical (`diff` empty) |

Every row matched its expectation. No server error and no unexpected status occurred.

## Transcript

```text

## 14.1 Setup: stores and terminals through the registry API
$ curl -X POST $BASE/v1/stores -H 'Authorization: Bearer $TA_ADMIN' -d '{"code":"S01","name":"Centro"}'
HTTP 201
cache-control: no-store
{"data":{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T15:02:58.673Z","updated_at":"2026-12-03T15:02:58.673Z","closed_at":null},"message":"Store created"}
$ curl -X POST $BASE/v1/stores -H 'Authorization: Bearer $TA_ADMIN' -d '{"code":"S02","name":"Norte"}'
HTTP 201
cache-control: no-store
{"data":{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T15:02:58.802Z","updated_at":"2026-12-03T15:02:58.802Z","closed_at":null},"message":"Store created"}
$ curl -X POST $BASE/v1/stores -H 'Authorization: Bearer $TA_ADMIN' -d '{"code":"S03","name":"Sur"}'
HTTP 201
cache-control: no-store
{"data":{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T15:02:58.891Z","updated_at":"2026-12-03T15:02:58.891Z","closed_at":null},"message":"Store created"}
S01=5ed66e45-19f4-4d36-ab09-fc145a0c98c4 S02=f63d90b6-00eb-4290-b45d-918486dbc8bc S03=b52243e2-6c2d-4c80-a2e1-eace384b4ca8
creating and enrolling terminals (PINs and credentials are not printed)
S01 T-01 c7212d84-6dc0-4178-84b8-ceb72130d575
S01 T-02 a7115589-e0bd-444b-96e3-d635fd7835c0
S01 T-03 e0fe59e9-6c89-44af-83ab-8efb619be548
S01 T-04 beac28d1-368f-49fc-8a1a-56be252abe16
S01 T-05 cf9ae46f-2b2a-4988-8fb5-fdfb7931355d
S01 T-06 49f9a3cb-c1e7-4c93-866c-89bcb7a8468f
S02 T-01 adc6e20f-3108-42fc-9266-2fdcc3da9d20
S02 T-02 048e5550-379f-465f-bcde-9b1f27fd2106
$ curl $BASE/v1/stores/<S01>/terminals?status=enrolled -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"terminal_id":"c7212d84-6dc0-4178-84b8-ceb72130d575","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"T-01","name":"Lane T-01","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T15:02:59.163Z","retired_at":null,"created_at":"2026-12-03T15:02:59.091Z","updated_at":"2026-12-03T15:02:59.163Z"},{"terminal_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"T-02","name":"Lane T-02","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T15:02:59.355Z","retired_at":null,"created_at":"2026-12-03T15:02:59.288Z","updated_at":"2026-12-03T15:02:59.355Z"},{"terminal_id":"e0fe59e9-6c89-44af-83ab-8efb619be548","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"T-03","name":"Lane T-03","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T15:02:59.524Z","retired_at":null,"created_at":"2026-12-03T15:02:59.450Z","updated_at":"2026-12-03T15:02:59.524Z"},{"terminal_id":"beac28d1-368f-49fc-8a1a-56be252abe16","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"T-04","name":"Lane T-04","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T15:02:59.685Z","retired_at":null,"created_at":"2026-12-03T15:02:59.624Z","updated_at":"2026-12-03T15:02:59.685Z"},{"terminal_id":"cf9ae46f-2b2a-4988-8fb5-fdfb7931355d","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"T-05","name":"Lane T-05","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T15:02:59.873Z","retired_at":null,"created_at":"2026-12-03T15:02:59.781Z","updated_at":"2026-12-03T15:02:59.873Z"},{"terminal_id":"4
$ curl -X POST $BASE/v1/stores (tenant B) -d '{"code":"S77","name":"Other"}'
HTTP 201
cache-control: no-store
{"data":{"store_id":"62768be3-4896-4433-985a-ada2e841e865","code":"S77","name":"Other","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T15:03:00.730Z","updated_at":"2026-12-03T15:03:00.730Z","closed_at":null},"message":"Store created"}

## 14.2 Heartbeat ingestion over HTTP (credentials are device credentials, shown as $C05 etc.)
$ curl -X POST $BASE/k9/v1/heartbeats -H 'Authorization: Bearer $C05' -d <valid heartbeat of S01/T-05>
HTTP 202
cache-control: no-store
{"type":"heartbeat-ack","schemaVersion":1,"messageId":"e781c784-d895-4920-909a-78250fc10d0b","receivedAt":"2026-12-03T15:03:52.126Z"}
$ (same message id again: duplicate delivery)
HTTP 202
cache-control: no-store
{"type":"heartbeat-ack","schemaVersion":1,"messageId":"e781c784-d895-4920-909a-78250fc10d0b","receivedAt":"2026-12-03T15:03:52.126Z"}
$ curl ... -d <body names tenant ...b1, credential of tenant A>
HTTP 403
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"f871b948-0636-4e8d-836b-7bf54a983af6","code":"CREDENTIAL_MISMATCH"}
$ curl ... -d <body of 2,100+ bytes>
HTTP 413
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"TOO_LARGE"}
$ curl ... -d <heartbeat with unknown field "online":true>
HTTP 422
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"8960f239-54d4-4af1-a3fe-3e24703e0cd6","code":"SCHEMA_INVALID"}
$ curl ... -d <heartbeat with schemaVersion 3>
HTTP 426
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"e38b05ac-aaec-4b63-9200-1f2e7257daec","code":"UNSUPPORTED_SCHEMA_VERSION","supportedVersions":[1]}
$ curl ... (no Authorization header)
HTTP 401
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"UNAUTHENTICATED"}
$ curl ... -H 'Authorization: Bearer garbage'
HTTP 401
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"UNAUTHENTICATED"}
$ curl ... (a valid heartbeat, then at once a second one: too frequent)
HTTP 202
cache-control: no-store
{"type":"heartbeat-ack","schemaVersion":1,"messageId":"5672cd8c-9019-4b35-9261-79ed31c5aee3","receivedAt":"2026-12-03T15:03:54.146Z"}
$ curl ... (second, immediately)
HTTP 429
cache-control: no-store
Retry-After: 1
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"b420983a-b7eb-4675-930c-969b42d87045","code":"TOO_FREQUENT"}
$ curl -X POST $BASE/k9/v1/heartbeats:batch -H 'Authorization: Bearer $CB' -d <3 entries: T-06 valid, T-05 with unknown field, T-05 valid>
HTTP 202
cache-control: no-store
{"results":[{"status":202,"body":{"type":"heartbeat-ack","schemaVersion":1,"messageId":"86297c38-6ce2-402d-9e4b-b0fd9bf9cba5","receivedAt":"2026-12-03T15:03:55.709Z"}},{"status":422,"body":{"type":"heartbeat-rejected","schemaVersion":1,"messageId":"31e76726-bde9-43d8-8473-e99f13b59d5c","code":"SCHEMA_INVALID"}},{"status":202,"body":{"type":"heartbeat-ack","schemaVersion":1,"messageId":"4ca4b9cb-9165-4ed4-91a2-0d0c93b7dc30","receivedAt":"2026-12-03T15:03:55.731Z"}}]}
{"status":202}
{"status":422}
{"status":202}
$ curl ... (batch with a terminal credential instead of the branch server's)
HTTP 403
cache-control: no-store
{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"CREDENTIAL_MISMATCH"}
$ curl -X GET $BASE/k9/v1/heartbeats
HTTP 405
cache-control: no-store
{"message":"Method not allowed","code":"METHOD_NOT_ALLOWED"}

## 14.3 Store status over time (real clock, defaults: N=30 s, M=2)
version=3 control: {"version":3,"silent":[]}

### all nodes sending: S01 and S02 green, S03 (no terminals) grey
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:04:26.105Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:04:25.084Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:04:26.875Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"counts":null,"as_of":"2026-12-03T15:04:26.875Z","stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
version=4 control: {"version":4,"silent":["S-01/T-02"]}

### T-02 of S01 silent for ~34 s: amber with NODE_OFFLINE
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"NODE_OFFLINE","text_key":"fleet.reason.node_offline"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":6,"offline":1},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:02.904Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:01.853Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:05:03.532Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"counts":null,"as_of":"2026-12-03T15:05:03.532Z","stores":[{"code":"S01","status":"amber","reasons":["NODE_OFFLINE"]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
$ curl $BASE/v1/fleet/stores/<S01> (detail of the silent terminal)
HTTP 200
cache-control: no-store
{"data":{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"NODE_OFFLINE","text_key":"fleet.reason.node_offline"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":6,"offline":1},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:02.904Z","head_stale":false,"as_of":"2026-12-03T15:05:03.668Z","head_age_seconds":null,"branch_servers":[{"node_id":"1c50ce71-ff00-473d-be1f-87b9b3dd6f5e","node_type":"branch_server","terminal_id":null,"code":null,"name":null,"registry_status":"branch_server","liveness":"online","last_seen_at":"2026-12-03T15:05:02.867Z","last_seen_age_seconds":0,"connectivity_state":"S0","signing_level":"N0","feed_cursor_seq":123,"seq_behind":null,"behind":false,"queue_depth":0,"queue_oldest_age_seconds":0,"package_version":"1.4.2","clock_offset_ms":0,"flaps_last_hour":0}],"terminals":[{"node_id":"c7212d84-6dc0-4178-84b8-ceb72130d575","node_type":"terminal","terminal_id":"c7212d84-6dc0-4178-84b8-ceb72130d575","code":"T-01","name":"Lane T-01","registry_status":"enrolled","liveness":"online","last_seen_at":"2026-12-03T15:04:58.835Z","last_seen_age_seconds":4,"connectivity_state":"S0","signing_level":"N0","feed_cursor_seq":123,"seq_behind":null,"behind":false,"queue_depth":0,"queue_oldest_age_seconds":0,"package_version":"1.4.2","clock_offset_ms":0,"flaps_last_hour":0},{"node_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","node_type":"terminal","terminal_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","code":"T-02","name":"Lane T-02","registry_status":"enrolled","liveness":"offline","last_seen_at":"2026-12-03T15:04:22.018Z","last_seen_age_seconds":41,"connectivity_state":"S0","signing_level":
{"status":"amber","reasons":[{"code":"NODE_OFFLINE","text_key":"fleet.reason.node_offline"}],"branch_servers":[{"liveness":"online"}],"terminals":[{"code":"T-01","liveness":"online","last_seen_age_seconds":4},{"code":"T-02","liveness":"offline","last_seen_age_seconds":41},{"code":"T-03","liveness":"online","last_seen_age_seconds":9},{"code":"T-04","liveness":"online","last_seen_age_seconds":0},{"code":"T-05","liveness":"online","last_seen_age_seconds":6},{"code":"T-06","liveness":"online","last_seen_age_seconds":0}]}

### T-02 returns: amber until two heartbeats within N (M=2), then green
version=5 control: {"version":5,"silent":[]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"NODE_OFFLINE","text_key":"fleet.reason.node_offline"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":6,"offline":1},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:14.062Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:16.077Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:05:16.185Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"keys":["as_of","head_age_seconds","head_stale","items","next_cursor"],"stores":[{"code":"S01","status":"amber","reasons":["NODE_OFFLINE"]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:29.239Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:05:26.207Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:05:30.289Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"keys":["as_of","head_age_seconds","head_stale","items","next_cursor"],"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}

### Branch server B-01 of S01 offline (terminals keep sending): amber
version=6 control: {"version":6,"silent":["S-01/B-01"]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"NODE_OFFLINE","text_key":"fleet.reason.node_offline"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":6,"offline":1},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:06:04.695Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:06:02.636Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:06:06.618Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"keys":["as_of","head_age_seconds","head_stale","items","next_cursor"],"stores":[{"code":"S01","status":"amber","reasons":["NODE_OFFLINE"]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}

### Every node of S01 silent: red STORE_DARK
version=7 control: {"version":7,"silent":["S-01/B-01","S-01/T-01","S-01/T-02","S-01/T-03","S-01/T-04","S-01/T-05","S-01/T-06"]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"red","reasons":[{"code":"STORE_DARK","text_key":"fleet.reason.store_dark"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":0,"offline":7},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":"2026-12-03T15:06:04.695Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:06:42.888Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:06:42.954Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"keys":["as_of","head_age_seconds","head_stale","items","next_cursor"],"stores":[{"code":"S01","status":"red","reasons":["STORE_DARK"]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
$ curl $BASE/v1/fleet/stores?status=red
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"red","reasons":[{"code":"STORE_DARK","text_key":"fleet.reason.store_dark"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":0,"offline":7},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":"2026-12-03T15:06:04.695Z","head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:06:43.055Z","head_stale":false,"head_age_seconds":null},"message":"OK"}

### Everything returns
version=8 control: {"version":8,"silent":[]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:10.291Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:07.252Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:07:10.380Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"keys":["as_of","head_age_seconds","head_stale","items","next_cursor"],"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}

## 14.4 Signing level and feed head
version=9 control: {"version":9,"set":[{"label":"S-02/T-01","signing":"N1"}]}

### S02/T-01 reports N1: amber SIGNING_N1
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:25.525Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"amber","reasons":[{"code":"SIGNING_N1","text_key":"fleet.reason.signing_n1"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N1","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:23.457Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:07:26.172Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"amber","reasons":["SIGNING_N1"]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
version=10 control: {"version":10,"set":[{"label":"S-02/T-01","signing":"N2"}]}

### S02/T-01 reports N2: red SIGNING_N2
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:28.560Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"red","reasons":[{"code":"SIGNING_N2","text_key":"fleet.reason.signing_n2"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N2","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:26.543Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:07:30.522Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"red","reasons":["SIGNING_N2"]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
version=11 control: {"version":11,"set":[{"label":"S-02/T-01","signing":"N0"}]}

### back to N0: green
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:34.665Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:33.614Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:07:34.870Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}

### Fake master head for S01 moves to 124, committed 10 s ago (inside the 30 s grace): not behind
{"stores":{"5ed66e45-19f4-4d36-ab09-fc145a0c98c4":{"latestSeq":124,"committedAt":"2026-12-03T15:07:24.000Z"}},"commits":{"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/124":"2026-12-03T15:07:24.000Z"}}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":1,"last_seen_at":"2026-12-03T15:07:40.709Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:07:41.722Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:07:42.035Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}

### 35 more seconds: the head is older than the grace and no node of S01 reached 124: amber PRICE_BEHIND
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"PRICE_BEHIND","text_key":"fleet.reason.price_behind"}],"notes":[],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":1,"last_seen_at":"2026-12-03T15:08:11.140Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:08:12.156Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:08:12.161Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"amber","reasons":["PRICE_BEHIND"]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
$ curl $BASE/v1/fleet/stores/<S01>
HTTP 200
cache-control: no-store
{"data":{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"PRICE_BEHIND","text_key":"fleet.reason.price_behind"}],"notes":[],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":1,"last_seen_at":"2026-12-03T15:08:11.140Z","head_stale":false,"as_of":"2026-12-03T15:08:12.304Z","head_age_seconds":null,"branch_servers":[{"node_id":"1c50ce71-ff00-473d-be1f-87b9b3dd6f5e","node_type":"branch_server","terminal_id":null,"code":null,"name":null,"registry_status":"branch_server","liveness":"online","last_seen_at":"2026-12-03T15:08:05.038Z","last_seen_age_seconds":7,"connectivity_state":"S0","signing_level":"N0","feed_cursor_seq":123,"seq_behind":1,"behind":true,"queue_depth":0,"queue_oldest_age_seconds":0,"package_version":"1.4.2","clock_offset_ms":0,"flaps_last_hour":1}],"terminals":[{"node_id":"c7212d84-6dc0-4178-84b8-ceb72130d575","node_type":"terminal","terminal_id":"c7212d84-6dc0-4178-84b8-ceb72130d575","code":"T-01","name":"Lane T-01","registry_status":"enrolled","liveness":"online","last_seen_at":"2026-12-03T15:08:11.140Z","last_seen_age_seconds":1,"connectivity_state":"S0","signing_level":"N0","feed_cursor_seq":123,"seq_behind":1,"behind":true,"queue_depth":0,"queue_oldest_age_seconds":0,"package_version":"1.4.2","clock_offset_ms":0,"flaps_last_hour":1},{"node_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","node_type":"terminal","terminal_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","code":"T-02","name":"Lane T-02","registry_status":"enrolled","liveness":"online","last_seen_at":"2026-12-03T15:08:05.057Z","last_seen_age_seconds":7,"connectivity_state":"S0","signing_level":"N0","feed_cursor_seq":123,"seq_behind":1,"behind":true,"queue_depth":
{"status":"amber","reasons":["PRICE_BEHIND"],"terminals":[{"code":"T-01","seq_behind":1,"behind":true,"feed_cursor_seq":123},{"code":"T-02","seq_behind":1,"behind":true,"feed_cursor_seq":123},{"code":"T-03","seq_behind":1,"behind":true,"feed_cursor_seq":123},{"code":"T-04","seq_behind":1,"behind":true,"feed_cursor_seq":123},{"code":"T-05","seq_behind":1,"behind":true,"feed_cursor_seq":123},{"code":"T-06","seq_behind":1,"behind":true,"feed_cursor_seq":123}]}

## 14.5 History and propagation

### Master commits entry 125 now; every terminal of S01 applies it 7 s after the hint
version=12 control: {"version":12,"hints":[{"label":"S-01/T-01","seq":125,"delaySeconds":7},{"label":"S-01/T-02","seq":125,"delaySeconds":7},{"label":"S-01/T-03","seq":125,"delaySeconds":7},{"label":"S-01/T-04","seq":125,"delaySeconds":7},{"label":"S-01/T-05","seq":125,"delaySeconds":7},{"label":"S-01/T-06","seq":125,"delaySeconds":7}]}
$ curl $BASE/v1/fleet/stores -H 'Authorization: Bearer $TA_ADMIN'
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"green","reasons":[],"notes":[],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":2,"last_seen_at":"2026-12-03T15:08:35.611Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:08:34.598Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:08:41.997Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
{"stores":[{"code":"S01","status":"green","reasons":[]},{"code":"S02","status":"green","reasons":[]},{"code":"S03","status":"grey","reasons":["NO_NODES"]}]}
$ curl $BASE/v1/fleet/stores/<S01>/nodes/<S01 T-02>/history?window=1h
HTTP 200
cache-control: no-store
{"data":{"node_id":"a7115589-e0bd-444b-96e3-d635fd7835c0","window_seconds":3600,"transitions":[{"at":"2026-12-03T15:04:52.018Z","from":"online","to":"offline"},{"at":"2026-12-03T15:05:23.159Z","from":"offline","to":"online"},{"at":"2026-12-03T15:06:33.651Z","from":"online","to":"offline"},{"at":"2026-12-03T15:06:54.065Z","from":"offline","to":"online"}],"open_offline_since":null,"flap_count":2,"as_of":"2026-12-03T15:08:42.099Z"},"message":"OK"}
$ curl $BASE/v1/fleet/propagation?store_id=<S01>&window=1h
HTTP 200
cache-control: no-store
{"data":{"scope":"store","store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","window_seconds":3600,"target_seconds":20,"as_of":"2026-12-03T15:08:42.158Z","master_unavailable":false,"counts":{"pending":0,"measured":6,"excluded_offline":0,"excluded_clock":0,"excluded_not_enrolled":0,"unavailable":0},"measured":{"count":6,"within_target":6,"share_within_target":1,"p50_ms":7401,"p95_ms":7401,"max_ms":7401},"stores":[]},"message":"OK"}
$ curl $BASE/v1/fleet/propagation?window=1h (all stores of the tenant)
HTTP 200
cache-control: no-store
{"data":{"scope":"tenant","store_id":null,"window_seconds":3600,"target_seconds":20,"as_of":"2026-12-03T15:08:42.251Z","master_unavailable":false,"counts":{"pending":0,"measured":6,"excluded_offline":0,"excluded_clock":0,"excluded_not_enrolled":0,"unavailable":0},"measured":{"count":6,"within_target":6,"share_within_target":1,"p50_ms":7401,"p95_ms":7401,"max_ms":7401},"stores":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","counts":{"pending":0,"measured":6,"excluded_offline":0,"excluded_clock":0,"excluded_not_enrolled":0,"unavailable":0},"measured":{"count":6,"within_target":6,"share_within_target":1,"p50_ms":7401,"p95_ms":7401,"max_ms":7401}}]},"message":"OK"}
$ curl $BASE/v1/fleet/propagation?store_id=<tenant B store>
HTTP 404
cache-control: no-store
{"message":"The store was not found","code":"STORE_NOT_FOUND"}

### T-03 of S01 goes silent: history shows an open offline period
version=13 control: {"version":13,"silent":["S-01/T-03"]}
$ curl $BASE/v1/fleet/stores/<S01>/nodes/<T-03>/history?window=1h
HTTP 200
cache-control: no-store
{"data":{"node_id":"e0fe59e9-6c89-44af-83ab-8efb619be548","window_seconds":3600,"transitions":[{"at":"2026-12-03T15:06:34.695Z","from":"online","to":"offline"},{"at":"2026-12-03T15:06:55.109Z","from":"offline","to":"online"}],"open_offline_since":"2026-12-03T15:09:22.793Z","flap_count":2,"as_of":"2026-12-03T15:09:33.117Z"},"message":"OK"}
$ curl $BASE/v1/fleet/stores/<S01>/nodes/<T-03>/history?window=9999d
HTTP 422
cache-control: no-store
{"message":"Invalid value for: window (at most 30 days of history)","code":"VALIDATION_FAILED"}

## 14.6 Settings and authorization
$ curl $BASE/v1/fleet/settings (any tenant user)
HTTP 200
cache-control: no-store
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":null,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"OK"}
$ curl -X PUT $BASE/v1/fleet/settings -d '{"offline_after_seconds":60}' as tenant_admin
HTTP 200
cache-control: no-store
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":60,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":60,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"Settings saved"}
$ curl $BASE/v1/fleet/settings (tenant B, unchanged)
HTTP 200
cache-control: no-store
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":null,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"OK"}
$ curl -X PUT ... -d '{"offline_after_seconds":15}' (N 15 with interval 10)
HTTP 422
cache-control: no-store
{"message":"Invalid settings: offlineAfterSeconds must be at least 2 times heartbeatIntervalSeconds","code":"VALIDATION_FAILED"}
$ curl -X PUT ... as a plain user
HTTP 403
cache-control: no-store
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
$ curl -X PUT ... with tenant_id in the body
HTTP 422
cache-control: no-store
{"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
$ curl -X PUT ... without a token
HTTP 401
cache-control: no-store
{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
$ curl $BASE/v1/fleet/stores with a platform staff token
HTTP 401
cache-control: no-store
{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
$ curl $BASE/v1/fleet/stores/<tenant B store S77> with tenant A token
HTTP 404
cache-control: no-store
{"message":"The store was not found","code":"STORE_NOT_FOUND"}
$ curl $BASE/v1/fleet/stores/<random id> with tenant A token
HTTP 404
cache-control: no-store
{"message":"The store was not found","code":"STORE_NOT_FOUND"}
$ curl $BASE/v1/fleet/stores?tenant_id=<B> with tenant A token
HTTP 200
cache-control: no-store
{"data":{"items":[{"store_id":"5ed66e45-19f4-4d36-ab09-fc145a0c98c4","code":"S01","name":"Centro","closed":false,"status":"amber","reasons":[{"code":"PRICE_BEHIND","text_key":"fleet.reason.price_behind"}],"notes":[],"counts":{"expected":7,"online":7,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":2,"last_seen_at":"2026-12-03T15:09:33.348Z","head_stale":false},{"store_id":"f63d90b6-00eb-4290-b45d-918486dbc8bc","code":"S02","name":"Norte","closed":false,"status":"green","reasons":[],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":2,"online":2,"offline":0},"pending_terminals":0,"worst_signing_level":"N0","max_seq_behind":0,"last_seen_at":"2026-12-03T15:09:33.359Z","head_stale":false},{"store_id":"b52243e2-6c2d-4c80-a2e1-eace384b4ca8","code":"S03","name":"Sur","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T15:09:33.784Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
["S01","S02","S03"]
$ curl $BASE/v1/fleet/stores?status=red
HTTP 200
cache-control: no-store
{"data":{"items":[],"next_cursor":null,"as_of":"2026-12-03T15:09:33.862Z","head_stale":false,"head_age_seconds":null},"message":"OK"}

## 14.7 Commands, other tenants untouched

### Test-only intervention (superuser psql): one transition and one pending sample 40 days old for tenant A and for tenant B
before: A: transitions=17 samples=7 pending=1 | B: transitions=1 samples=1 pending=1
$ npm run fleet:resolve -- --tenant $TA
fleet:resolve: tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1: resolved 0, made 1 unavailable
exit 0
after resolve: A: transitions=17 samples=7 pending=0 | B: transitions=1 samples=1 pending=1
$ npm run fleet:cleanup -- --tenant $TA
fleet:cleanup: tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1: deleted 1 transition(s), 1 sample(s), 0 node state row(s)
after cleanup: A: transitions=16 samples=6 pending=0 | B: transitions=1 samples=1 pending=1
$ npm run fleet:cleanup -- (no tenant)
Expected exactly --tenant <uuid>
Usage: npm run fleet:cleanup -- --tenant <tenant-uuid>
exit 2
tenant B outcome of its old sample: pending

## 14.8 Restore
server log lines:       10; credential in log: 0; 'Bearer' in log: 0; heartbeat body marker 'feedCursor' in log: 0
server and driver stopped
baseline identical
```

## Step 15 (Playwright)

15.1 is N/A: this change builds no user interface. The Angular dashboard and its Playwright run are in `pos-tenant-admin-console-web` (group 8 and tasks 9.3, 9.4), which feeds this backend with the simulator. The driver `test-support/k9-http/http-driver.ts` is a tool that change can reuse.
