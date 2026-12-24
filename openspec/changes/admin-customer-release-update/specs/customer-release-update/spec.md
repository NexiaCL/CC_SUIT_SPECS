## ADDED Requirements

### Requirement: The current release of a customer can be read
`GET /platform/tenants/{id}/release` SHALL return the release pinned for the customer (the value of `/ccsuite/<env>/tenants/<alias>/release/version`), the version of each release unit in it, the version named by the `latest` pointer of each unit (or `null` for an optional unit never published), and the id of the open release update or `null`. It SHALL require `tenant.provisioning.read` and SHALL change nothing.

#### Scenario: An active customer with a pinned manifest
- **WHEN** a support user reads the release of `dealer`, pinned to a manifest that names `tenant-admin-api`, `maestra`, `web` and `catalogue-web`
- **THEN** the answer is `200` with the manifest id, the four versions, the four `latest` versions and `open_update_id` `null`

#### Scenario: The release bucket cannot be read
- **WHEN** the bucket or the parameter cannot be read
- **THEN** the answer is `503 RELEASE_UNAVAILABLE` and names no bucket, key or account

### Requirement: The target of an update is chosen per unit
An update request SHALL accept an optional map `units` from a release unit (`tenant-admin-api`, `maestra`, `web`, `catalogue-web`) to `latest` or an explicit version. When `units` is absent every unit SHALL target its `latest` pointer. A unit not named in a present map SHALL keep its current version. An explicit version SHALL satisfy the version shape of the release layout. A unit outside the four SHALL be refused with `422 UNKNOWN_UNIT`. The target SHALL be a manifest whose id is `manifestIdOf` of the target versions, and the objects of every changed unit SHALL exist in the release bucket.

#### Scenario: Default, everything to latest
- **WHEN** the request has no `units` and only the `latest` pointer of `web` differs from the pin
- **THEN** the target keeps `tenant-admin-api`, `maestra` and `catalogue-web` and moves `web` to its `latest` version

#### Scenario: One unit to an explicit older version
- **WHEN** the request is `{ "units": { "web": "20261214T235000-1f8f34d" } }`
- **THEN** only `web` changes and the other units keep the versions of the pin

#### Scenario: A malformed version
- **WHEN** a unit is given `../x`, an empty string or a version with a slash
- **THEN** the answer is `422 RELEASE_INVALID` and nothing is stored

#### Scenario: An incomplete version
- **WHEN** an explicit version of `maestra` has no `layers.json` in the bucket
- **THEN** the answer is `422 RELEASE_INCOMPLETE` naming the missing object and not the bucket

#### Scenario: An optional unit never published
- **WHEN** the request targets `latest` for `catalogue-web` and no pointer of it exists
- **THEN** `catalogue-web` is kept and the preview carries the warning `unit_not_published`

### Requirement: A preview shows what an update would do and changes nothing
`POST /platform/tenants/{id}/release-updates/preview` SHALL return, for the same body as an update request, the current release and versions, the target release and versions, for each unit its current version, target version, choice and whether it changes, the ordered steps the update would execute, and warnings. It SHALL write nothing to the database, the bucket or SSM, and SHALL record no audit entry. It SHALL require `tenant.release.update`.

#### Scenario: Preview of a web update
- **WHEN** a support user previews the default request for `dealer` and only `web` changes
- **THEN** the answer is `200` with `web` marked changed, the steps `pin-release`, `tenant-admin-web` and `smoke-checks`, and no row, object or parameter changed

#### Scenario: Nothing to update
- **WHEN** every target version equals the current one
- **THEN** the preview answers `200` with no changed unit and no step

#### Scenario: The pin was changed outside ADMIN
- **WHEN** the pin differs from the target release of the last succeeded update of the customer
- **THEN** the preview carries the warning `pin_changed_outside_admin`

### Requirement: Only the steps of changed units are executed and activation never is
An update SHALL execute `pin-release` first and `smoke-checks` last, and in between, in the order of the provisioning steps: `migrations` and `tenant-admin-api` when `tenant-admin-api` changes, `migrations` and `maestra-services` when `maestra` changes, `tenant-admin-web` when `web` changes, and `catalogue-web` when `catalogue-web` changes, each at most once. An update SHALL NOT contain or execute `reserve-names`, `dns-zone`, `certificates`, `kms-key`, `database` or `activate`, and the database SHALL refuse a step row with any of those keys. The `migrations` step of an update SHALL apply only changesets not yet applied and SHALL NOT rewrite the bootstrap event of the services.

#### Scenario: Only the web console changed
- **WHEN** an update changes only `web`
- **THEN** its steps are `pin-release`, `tenant-admin-web`, `smoke-checks`

#### Scenario: Both services changed
- **WHEN** an update changes `tenant-admin-api` and `maestra`
- **THEN** its steps are `pin-release`, `migrations`, `tenant-admin-api`, `maestra-services`, `smoke-checks`, with `migrations` once

#### Scenario: Activation is unreachable
- **WHEN** any combination of units changes
- **THEN** no step of the update is `activate`, an attempt to insert an update step `activate` fails in the database, and the provisioning run and its step `activate` are unchanged after the update

### Requirement: An update is requested only for an idle active customer and only once
`POST /platform/tenants/{id}/release-updates` with `{ units?, expected_target_release }` SHALL create one update `pending` with its planned steps, record its audit entry in the same transaction, wake the worker through the provisioning queue, and answer `202` with the update and `provisioning_queue` (`queued` or `failed`). It SHALL refuse with `409 TENANT_NOT_ACTIVE` when the tenant is not `active`, `409 RUN_NOT_SUCCEEDED` when its provisioning run is missing or not `succeeded`, `409 UPDATE_IN_PROGRESS` (with the open update id) when an update of the tenant is `pending` or `running`, `409 PREVIEW_STALE` when the composed target differs from `expected_target_release`, `422 NOTHING_TO_UPDATE` when no unit changes, and `404` for an unknown or malformed tenant id. A refused request SHALL change nothing. Concurrent requests for one tenant SHALL create at most one open update. A queue failure SHALL NOT undo the update.

#### Scenario: Update dealer's console to the latest web
- **WHEN** a support user confirms the preview of `dealer` with its `target.release`
- **THEN** the answer is `202`, one update is `pending` with `from_release` the old pin, `to_release` the target and `units` `["web"]`, and one message for the tenant is queued

#### Scenario: Two clicks
- **WHEN** the same request is sent twice at the same time
- **THEN** exactly one update is created and the other answer is `409 UPDATE_IN_PROGRESS` naming it

#### Scenario: Latest moved after the preview
- **WHEN** a pipeline publishes a new `web` between the preview and the confirmation
- **THEN** the answer is `409 PREVIEW_STALE` and nothing is created

#### Scenario: A customer still provisioning
- **WHEN** the tenant is `provisioning`
- **THEN** the answer is `409 TENANT_NOT_ACTIVE`

#### Scenario: The queue is down
- **WHEN** the queue refuses the message
- **THEN** the answer is `202` with `provisioning_queue` `failed` and the update stays `pending`

### Requirement: The worker pins the target release safely
The step `pin-release` SHALL refuse with `release_pin_moved` when the current pin is neither the update's `from_release` nor its `to_release`, SHALL check that `to_release` equals `manifestIdOf` of the target versions and that the target is complete, SHALL then write the manifest `release-manifests/<to_release>.json` and only after that overwrite the pin. A failure before the overwrite SHALL leave the previous pin. Running the step again after it succeeded SHALL leave the same manifest and pin. The `api` function SHALL NOT write to the release bucket or to SSM.

#### Scenario: Pin a new manifest
- **WHEN** `pin-release` runs for an update from `m-9025468e72561a24` to a new target
- **THEN** the manifest of the target exists and the pin names the target

#### Scenario: The target became incomplete
- **WHEN** an object of a changed unit was deleted after the request
- **THEN** the step fails with `release_incomplete` and the pin still names `from_release`

#### Scenario: Somebody repinned by hand meanwhile
- **WHEN** the pin names a third release when the step runs
- **THEN** the step fails with `release_pin_moved` and nothing is written

### Requirement: The update is executed by the worker and closed by the engine
The worker SHALL execute one step of the open update of a tenant per message when the tenant's provisioning run is `succeeded`, with the timeout, lease and sanitized errors of the provisioning run. The update SHALL be `succeeded`, with its finish time, when no step is left that is not `succeeded`, and `failed` when a step fails. The provisioning run of the tenant SHALL remain `succeeded` with its original `finished_at` throughout.

#### Scenario: A successful update
- **WHEN** every step of the update succeeds
- **THEN** the update is `succeeded` with `finished_at` set, and the provisioning run still has its original status and `finished_at`

#### Scenario: A stack rolls back
- **WHEN** `tenant-admin-web` fails with `stack_rolled_back`
- **THEN** the update is `failed`, the step shows the sanitized code and message, `smoke-checks` stays `pending`, and the update keeps `from_release` and `from_versions`

### Requirement: A failed update can be retried or rolled back
`POST /platform/tenants/{id}/release-updates/{updateId}/retry` SHALL take a `failed` update back to `pending`, keep its succeeded steps, give the failed step its next attempt, audit it and wake the worker. It SHALL refuse with `409 UPDATE_NOT_FAILED` when the update is not `failed`, `409 UPDATE_SUPERSEDED` when a newer update of the tenant exists, and `409 UPDATE_IN_PROGRESS` when another update is open. A `failed` update SHALL NOT block a new update, so that a rollback to its `from_versions` can be requested.

#### Scenario: Retry from the failed step
- **WHEN** an update failed at `tenant-admin-web` and a support user retries it
- **THEN** `pin-release` stays `succeeded`, `tenant-admin-web` gets attempt 2 when it runs, and the update is `pending`

#### Scenario: Roll back after a failure
- **WHEN** an update failed and a support user requests a new update with the explicit `from_versions` of the failed one
- **THEN** the new update is created and its target is the previous release

#### Scenario: Retry an old update
- **WHEN** a newer update exists for the tenant
- **THEN** retrying the older one answers `409 UPDATE_SUPERSEDED`

### Requirement: Lost and stranded updates are woken without manual work
The requeue sweep SHALL also wake updates that are `pending` older than its cutoff and updates whose current step is `running` with a start older than the step lease. The engine SHALL reclaim such a step and run it again.

#### Scenario: The message was lost
- **WHEN** an update has been `pending` longer than the cutoff
- **THEN** the sweep queues one message for its tenant

#### Scenario: The database was down when a step ended
- **WHEN** a step of an update is `running` past its lease because its message went to the dead-letter queue
- **THEN** the sweep queues a message, the engine reclaims the step with the next attempt, and the update continues

### Requirement: Only vendor staff with the permission can update a customer
Preview, update request and retry SHALL require the staff permission `tenant.release.update`, granted to `support` and `security`. The reads SHALL require `tenant.provisioning.read`. A token issued to a tenant user, including a tenant administrator, SHALL be refused on every route of this capability.

#### Scenario: A sales user
- **WHEN** a sales user requests an update
- **THEN** the answer is `403` and nothing changed

#### Scenario: A tenant administrator
- **WHEN** a tenant administrator of `dealer` calls the update route with a tenant token
- **THEN** the request is refused and nothing changed

### Requirement: Every update is audited
The platform audit SHALL record, append-only and in the same transaction as the change: `release_update.requested` and `release_update.retried` with the staff actor, the tenant, the update id, the from and to release, the from and to versions and the changed units; `release_update.step_started`, `release_update.step_succeeded` and `release_update.step_failed` with the step, the attempt and only the error code; and `release_update.completed` or `release_update.failed`. No entry SHALL hold a secret, a bucket name or an account id. A preview SHALL record nothing.

#### Scenario: The audit of a request
- **WHEN** an update is accepted
- **THEN** one `release_update.requested` entry names the actor, `dealer`, the old and new manifest ids, both version sets and the units

#### Scenario: The audit of a failure
- **WHEN** a step fails
- **THEN** `release_update.step_failed` holds the step, the attempt and the error code, and `release_update.failed` holds the from and to release
